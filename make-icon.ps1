# Draws Img2Txt.ico: a letter T inside scanner brackets.
# Each size is drawn separately so the small ones used in menus stay crisp.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

function New-IconBitmap([int]$size) {
    $bmp = New-Object Drawing.Bitmap $size, $size, ([Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = 'AntiAlias'
    $g.PixelOffsetMode = 'HighQuality'   # whole coordinates fall on pixel edges

    # Rounded tile, blue to violet to pink
    $d = [single]($size * 0.46)
    $tile = New-Object Drawing.Drawing2D.GraphicsPath
    $tile.AddArc(0, 0, $d, $d, 180, 90)
    $tile.AddArc($size - $d, 0, $d, $d, 270, 90)
    $tile.AddArc($size - $d, $size - $d, $d, $d, 0, 90)
    $tile.AddArc(0, $size - $d, $d, $d, 90, 90)
    $tile.CloseFigure()
    $box = New-Object Drawing.RectangleF -1, -1, ($size + 2), ($size + 2)
    $fill = New-Object Drawing.Drawing2D.LinearGradientBrush $box, ([Drawing.Color]::Blue), ([Drawing.Color]::Red), ([single]45)
    $blend = New-Object Drawing.Drawing2D.ColorBlend 3
    $blend.Colors = [Drawing.Color]::FromArgb(0, 168, 255), [Drawing.Color]::FromArgb(110, 76, 245), [Drawing.Color]::FromArgb(236, 60, 170)
    $blend.Positions = [single[]](0, 0.55, 1)
    $fill.InterpolationColors = $blend
    $g.FillPath($fill, $tile)

    $white = [Drawing.Brushes]::White
    $even = $size % 2 -eq 0

    # Scanner brackets; too fine to read below 24 pixels
    $brackets = $size -ge 24
    if ($brackets) {
        $m = [math]::Round($size * 0.17); $len = [math]::Round($size * 0.17); $t = [math]::Max(2, [math]::Round($size * 0.06))
        $far = $size - $m
        foreach ($x in 0, 1) {
            foreach ($y in 0, 1) {
                $left = if ($x) { $far - $len } else { $m }
                $top  = if ($y) { $far - $t }   else { $m }
                $g.FillRectangle($white, $left, $top, $len, $t)
                $left = if ($x) { $far - $t }   else { $m }
                $top  = if ($y) { $far - $len } else { $m }
                $g.FillRectangle($white, $left, $top, $t, $len)
            }
        }
    }

    # Letter T, snapped to whole pixels and centred
    $w = [math]::Round($size * $(if ($brackets) { 0.40 } else { 0.62 }))
    $h = [math]::Round($size * $(if ($brackets) { 0.40 } else { 0.62 }))
    $stroke = [math]::Max(2, [math]::Round($size * $(if ($brackets) { 0.11 } else { 0.15 })))
    if (($w % 2 -eq 0) -ne $even) { $w++ }
    if (($h % 2 -eq 0) -ne $even) { $h++ }
    if (($stroke % 2 -eq 0) -ne $even) { $stroke++ }
    $left = ($size - $w) / 2; $top = ($size - $h) / 2
    $g.FillRectangle($white, $left, $top, $w, $stroke)
    $g.FillRectangle($white, ($size - $stroke) / 2, $top, $stroke, $h)

    $g.Dispose()
    return $bmp
}

# Uncompressed icon image: header, pixels bottom row first, then an empty mask (alpha is used instead).
function Get-DibBytes($bmp) {
    $size = $bmp.Width
    $rect = New-Object Drawing.Rectangle 0, 0, $size, $size
    $data = $bmp.LockBits($rect, 'ReadOnly', 'Format32bppArgb')
    $pixels = New-Object byte[] ($size * $size * 4)
    [Runtime.InteropServices.Marshal]::Copy($data.Scan0, $pixels, 0, $pixels.Length)
    $bmp.UnlockBits($data)
    $mask = New-Object byte[] ([math]::Ceiling($size / 32) * 4 * $size)

    $out = New-Object IO.MemoryStream
    $w = New-Object IO.BinaryWriter $out
    $w.Write([uint32]40); $w.Write([int32]$size); $w.Write([int32]($size * 2))
    $w.Write([uint16]1); $w.Write([uint16]32); $w.Write([uint32]0)
    $w.Write([uint32]($pixels.Length + $mask.Length))
    $w.Write((New-Object byte[] 16))
    for ($y = $size - 1; $y -ge 0; $y--) { $w.Write($pixels, $y * $size * 4, $size * 4) }
    $w.Write($mask)
    return , $out.ToArray()
}

$sizes = 16, 20, 24, 28, 32, 40, 48, 64, 256
$images = foreach ($size in $sizes) {
    $bmp = New-IconBitmap $size
    if ($size -lt 256) {
        $bytes = Get-DibBytes $bmp
    } else {
        $png = New-Object IO.MemoryStream
        $bmp.Save($png, [Drawing.Imaging.ImageFormat]::Png)
        $bytes = $png.ToArray()
    }
    $bmp.Dispose()
    , $bytes
}

# .ico container: header, one directory entry per size, then the images
$out = New-Object IO.MemoryStream
$w = New-Object IO.BinaryWriter $out
$w.Write([uint16]0); $w.Write([uint16]1); $w.Write([uint16]$sizes.Count)
$offset = 6 + 16 * $sizes.Count
for ($i = 0; $i -lt $sizes.Count; $i++) {
    $dim = [byte]($sizes[$i] % 256)      # 0 means 256
    $w.Write($dim); $w.Write($dim); $w.Write([byte]0); $w.Write([byte]0)
    $w.Write([uint16]1); $w.Write([uint16]32)
    $w.Write([uint32]$images[$i].Length); $w.Write([uint32]$offset)
    $offset += $images[$i].Length
}
foreach ($image in $images) { $w.Write([byte[]]$image) }
[IO.File]::WriteAllBytes("$PSScriptRoot\Img2Txt.ico", $out.ToArray())
Write-Host "Wrote $PSScriptRoot\Img2Txt.ico"
