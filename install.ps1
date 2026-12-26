# Installs Img2Txt for the current user. No administrator rights needed.
#
#   install.ps1              add Img2Txt and switch to the simpler right-click menu
#   install.ps1 -KeepMenu    add Img2Txt only, leave the rest of the menu as it is
#   install.ps1 -Uninstall   remove Img2Txt and restore the original menu
#
# Restart File Explorer afterwards (Install.cmd and Uninstall.cmd offer to do it).
param([switch]$Uninstall, [switch]$KeepMenu)
$ErrorActionPreference = 'Stop'

$dir  = Join-Path $env:LOCALAPPDATA 'Programs\Img2Txt'
$exe  = Join-Path $dir 'Img2Txt.exe'
$exts = '.png', '.jpg', '.jpeg', '.jfif', '.bmp', '.gif', '.tif', '.tiff', '.webp', '.heic', '.avif'

if (-not $Uninstall) {
    # Copy first, so a failure here leaves the menu untouched.
    if (-not (Test-Path "$PSScriptRoot\Img2Txt.exe")) { & "$PSScriptRoot\build.ps1" }
    New-Item -ItemType Directory -Force $dir | Out-Null
    Copy-Item "$PSScriptRoot\Img2Txt.exe" $exe -Force
}

foreach ($ext in $exts) {
    $key = "HKCU:\Software\Classes\SystemFileAssociations\$ext\shell\Img2Txt"
    if (Test-Path $key) { Remove-Item $key -Recurse -Force }
    if (-not $Uninstall) {
        New-Item "$key\command" -Force | Out-Null
        Set-ItemProperty $key -Name 'MUIVerb' -Value 'Img2Txt - Copy All Text'
        Set-ItemProperty $key -Name 'Icon' -Value "`"$exe`",0"
        # One image at a time: several at once would overwrite each other's clipboard text.
        Set-ItemProperty $key -Name 'MultiSelectModel' -Value 'Single'
        Set-ItemProperty "$key\command" -Name '(default)' -Value "`"$exe`" `"%1`""
    }
}

if ($Uninstall) {
    & "$PSScriptRoot\simplify-menu.ps1" -Undo
    if (Test-Path $exe) { Remove-Item $exe -Force }
    if ((Test-Path $dir) -and -not (Get-ChildItem $dir -Force)) { Remove-Item $dir }
    Write-Host 'Img2Txt removed.'
} else {
    if (-not $KeepMenu) { & "$PSScriptRoot\simplify-menu.ps1" }
    Write-Host "Img2Txt installed to $exe"
}

# Tell Explorer that file associations changed.
Add-Type -Namespace Win32 -Name Shell -MemberDefinition '[DllImport("shell32.dll")] public static extern void SHChangeNotify(int e, uint f, IntPtr a, IntPtr b);'
[Win32.Shell]::SHChangeNotify(0x08000000, 0, [IntPtr]::Zero, [IntPtr]::Zero)
