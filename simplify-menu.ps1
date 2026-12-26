# Always opens the full right-click menu (no "Show more options") and hides the clutter in it,
# for the current user. Undo with -Undo.
# Only adds overrides under HKCU; nothing is uninstalled and no system setting is changed.
# Restart Explorer afterwards.
param([switch]$Undo)
$ErrorActionPreference = 'Stop'

$classes = 'Software\Classes'
$blocked = 'Software\Microsoft\Windows\CurrentVersion\Shell Extensions\Blocked'
$marker  = 'HiddenBySimplifyMenu'   # so -Undo removes only what this script made
$hkcu    = [Microsoft.Win32.Registry]::CurrentUser
$exts    = '.png', '.jpg', '.jpeg', '.jfif', '.bmp', '.gif', '.tif', '.tiff', '.webp', '.heic', '.avif'

# Plain commands: overridden with LegacyDisable.
$verbs = @(
    '*\shell\pintohomefile'                         # Add to Favorites
    'SystemFileAssociations\image\shell\print'      # Print
    'SystemFileAssociations\.heic\shell\print'
    'SystemFileAssociations\.avif\shell\print'
)

# Menu handlers: overridden with a handler id that doesn't exist.
$handlers = @(
    '*\shellex\ContextMenuHandlers\EPP'                                  # Scan with Microsoft Defender (menu entry only)
    '*\shellex\ContextMenuHandlers\IXnView'                              # XnShell
    '*\shellex\ContextMenuHandlers\Sharing'                              # Give access to (files only)
    'AllFilesystemObjects\shellex\ContextMenuHandlers\CopyAsPathMenu'   # Copy as path
    'AllFilesystemObjects\shellex\ContextMenuHandlers\ModernSharing'     # Share
    'AllFilesystemObjects\shellex\ContextMenuHandlers\SendTo'            # Send to
    'SystemFileAssociations\image\shellex\ContextMenuHandlers\PlayTo'    # Cast to Device
)
$handlers += $exts | ForEach-Object { "SystemFileAssociations\$_\shellex\ContextMenuHandlers\ShellImagePreview" }  # Rotate

# Entries that can only be hidden by blocking the extension itself.
# Side effect: with Notepad blocked, Windows also drops "Open in Terminal" and other app entries
# from the folder menu. To get those back, run -Undo, delete the Notepad line below, and run this again.
$blockIds = @{
    '{2430F218-B743-4FD6-97BF-5C76541B4AE9}' = 'Edit with Paint'
    '{CA6CC9F1-867A-481E-951E-A28C5E4F01EA}' = 'Edit in Notepad'
    '{596AB062-B4D2-4215-9F74-E9109B0A8153}' = 'Restore previous versions'   # may also hide that tab in Properties
}

# Windows 11's short menu. An empty InprocServer32 makes Explorer fall back to the full menu.
$shortMenuIds = @(
    '{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}'    # original Windows 11 menu
    '{51668040-5e31-4023-bbe3-149163bd80f1}'    # redesigned menu, November 2026 update
)

function Set-Override($path, $valueName, $value = '') {
    $key = $hkcu.OpenSubKey("$classes\$path")
    if ($key) {
        $ours = $key.GetValueNames() -contains $marker
        $key.Close()
        if (-not $ours) { Write-Warning "Skipped, already customised: $path"; return }
    }
    $key = $hkcu.CreateSubKey("$classes\$path")
    $key.SetValue($valueName, $value)
    $key.SetValue($marker, '')
    $key.Close()
}

if ($Undo) {
    foreach ($id in $shortMenuIds) {
        $key = $hkcu.OpenSubKey("$classes\CLSID\$id")
        if (-not $key) { continue }
        $ours = $key.GetValueNames() -contains $marker
        $key.Close()
        if ($ours) { $hkcu.DeleteSubKeyTree("$classes\CLSID\$id") }
    }
    foreach ($path in $verbs + $handlers) {
        $key = $hkcu.OpenSubKey("$classes\$path")
        if (-not $key) { continue }
        $ours = $key.GetValueNames() -contains $marker
        $key.Close()
        if ($ours) { $hkcu.DeleteSubKeyTree("$classes\$path") }
    }
    $key = $hkcu.OpenSubKey($blocked, $true)
    if ($key) {
        foreach ($id in $blockIds.Keys) {
            if ($key.GetValue($id) -eq "$marker $($blockIds[$id])") { $key.DeleteValue($id) }
        }
        $key.Close()
    }
    Write-Host 'Menu entries restored. Restart Explorer to see them.'
} else {
    foreach ($id in $shortMenuIds) {
        $key = $hkcu.OpenSubKey("$classes\CLSID\$id")
        if ($key) { $key.Close(); continue }    # already set, by us or by the user
        $key = $hkcu.CreateSubKey("$classes\CLSID\$id")
        $key.SetValue($marker, '')
        $sub = $key.CreateSubKey('InprocServer32')
        $sub.SetValue('', '')
        $sub.Close()
        $key.Close()
    }
    foreach ($path in $verbs)    { Set-Override $path 'LegacyDisable' }
    foreach ($path in $handlers) { Set-Override $path '' '-' }
    $key = $hkcu.CreateSubKey($blocked)
    foreach ($id in $blockIds.Keys) {
        if ($null -eq $key.GetValue($id)) { $key.SetValue($id, "$marker $($blockIds[$id])") }
    }
    $key.Close()
    Write-Host 'Menu simplified. Restart Explorer to see it.'
}
