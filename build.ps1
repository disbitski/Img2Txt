# Builds Img2Txt.exe with the C# compiler that ships with Windows.
# Needs the Windows 10/11 SDK for Windows.winmd (only to build, not to run).
$ErrorActionPreference = 'Stop'
$fw = "$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319"
$winmd = Get-ChildItem "${env:ProgramFiles(x86)}\Windows Kits\10\UnionMetadata\10.*\Windows.winmd" -ErrorAction SilentlyContinue |
    Sort-Object { [version]$_.Directory.Name } | Select-Object -Last 1
if (-not $winmd) { throw 'Windows SDK not found (no UnionMetadata\10.*\Windows.winmd).' }

& "$fw\csc.exe" /nologo /target:winexe /platform:x64 /optimize+ `
    "/out:$PSScriptRoot\Img2Txt.exe" `
    "/win32icon:$PSScriptRoot\Img2Txt.ico" `
    "/r:$fw\System.Runtime.dll" `
    "/r:$fw\System.Runtime.InteropServices.WindowsRuntime.dll" `
    "/r:$fw\System.Runtime.WindowsRuntime.dll" `
    "/r:$($winmd.FullName)" `
    "$PSScriptRoot\Img2Txt.cs" "$PSScriptRoot\Reflow.cs"
if ($LASTEXITCODE -ne 0) { throw 'Build failed' }
Write-Host "Built $PSScriptRoot\Img2Txt.exe"
