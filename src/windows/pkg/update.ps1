# UULA Toolkit - auto-update of the install file (used only by Install-UULA-Toolkit.cmd, when the exe is blocked).
# Downloads the latest UULA-Toolkit.xml and replaces the local one only if it is valid and changed.
$ErrorActionPreference = 'Stop'
try {
  $p = Join-Path $env:LOCALAPPDATA 'UULA Toolkit\UULA-Toolkit.xml'
  $t = "$p.tmp"
  Invoke-WebRequest -UseBasicParsing -TimeoutSec 60 -OutFile $t ("https://zaheralkablawi.github.io/uula-toolkit/UULA-Toolkit.xml?t=" + [DateTimeOffset]::Now.ToUnixTimeSeconds())
  $s = [IO.File]::ReadAllText($t)
  [xml]$null = $s
  if ($s.Contains('<Id>36f5f959-c945-487a-b5d3-c33d6c76f199</Id>') -and $s.Contains('</OfficeApp>')) {
    if (-not (Test-Path $p) -or ([IO.File]::ReadAllText($p) -ne $s)) { Move-Item -Force $t $p }
  }
} catch {} finally { Remove-Item -Force -ErrorAction SilentlyContinue "$p.tmp" }
