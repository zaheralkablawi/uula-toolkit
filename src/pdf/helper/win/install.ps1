# UULA PDF - install the Windows helper (no admin rights needed). Run by Install-UULA-PDF.cmd.
$ErrorActionPreference = 'Stop'
$src = Split-Path -Parent $MyInvocation.MyCommand.Path
$D = Join-Path $env:LOCALAPPDATA 'UULA PDF'
New-Item -ItemType Directory -Force -Path $D | Out-Null
foreach ($f in 'uula-pdf.ps1', 'launch.vbs', 'core.js', 'icon.ico') { Copy-Item -Force (Join-Path $src $f) (Join-Path $D $f) }
Get-ChildItem $D | Unblock-File
# the uulapdf:// link opens the helper
$k = 'HKCU:\Software\Classes\uulapdf'
New-Item -Force -Path "$k\shell\open\command" | Out-Null
Set-ItemProperty -Path $k -Name '(default)' -Value 'URL:UULA PDF'
Set-ItemProperty -Path $k -Name 'URL Protocol' -Value ''
Set-ItemProperty -Path "$k\shell\open\command" -Name '(default)' -Value ('wscript.exe "' + (Join-Path $D 'launch.vbs') + '" "%1"')
# right-click a .pptx: "UULA PDF" (Send to)
$sendTo = [Environment]::GetFolderPath('SendTo')
$ws = New-Object -ComObject WScript.Shell
$lnk = $ws.CreateShortcut((Join-Path $sendTo 'UULA PDF.lnk'))
$lnk.TargetPath = 'wscript.exe'; $lnk.Arguments = '"' + (Join-Path $D 'launch.vbs') + '"'; $lnk.Save()
# the UULA PDF window: a shortcut on the Desktop and in the Start menu (drop a .pptx on it, or open it)
foreach ($dir in [Environment]::GetFolderPath('Desktop'), [Environment]::GetFolderPath('Programs')) {
  $k2 = $ws.CreateShortcut((Join-Path $dir 'UULA PDF.lnk'))
  $k2.TargetPath = 'wscript.exe'; $k2.Arguments = '"' + (Join-Path $D 'launch.vbs') + '"'; $k2.IconLocation = (Join-Path $D 'icon.ico') + ',0'; $k2.Save()
}
Write-Host ''
Write-Host 'UULA PDF is installed.' -ForegroundColor Green
