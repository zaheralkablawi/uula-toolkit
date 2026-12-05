# UULA PDF - the Windows helper of the PDF tool (UULA Toolkit). ASCII only: the texts come from core.js ("msgs").
# Opened by launch.vbs with the link  uulapdf://export?file=<path>&ppi=<n>  (or a .pptx path).
# The work on the XML is in core.js (run by cscript with the Chakra engine); the newest core.js is downloaded at every export.
param([string]$Arg)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms, System.Drawing, System.IO.Compression, System.IO.Compression.FileSystem
[System.Windows.Forms.Application]::EnableVisualStyles()
$Base = Join-Path $env:LOCALAPPDATA 'UULA PDF'
$Core = Join-Path $Base 'core.js'
$Site = 'https://zaheralkablawi.github.io/uula-toolkit/pdf/helper/core.js'
$Stamp = Get-Date -Format 'yyyyMMddHHmmss'
$Work = Join-Path $env:TEMP ('UULA-PDF\' + $Stamp)
New-Item -ItemType Directory -Force -Path $Work | Out-Null

# ---------- core.js: newest copy from the site (else the installed one) ----------
try {
  [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
  $new = "$Core.new"
  Invoke-WebRequest -UseBasicParsing -TimeoutSec 6 -Uri ($Site + '?t=' + $Stamp) -OutFile $new
  if ((Get-Content $new -Raw) -match 'UULA_PDF_CORE') { Move-Item -Force $new $Core } else { Remove-Item -Force $new }
} catch {}

function Core([string[]]$A) {
  $out = Join-Path $Work ('core-' + [guid]::NewGuid().ToString('N') + '.txt')
  & cscript.exe //nologo '//E:{16d51579-a30b-4c8b-a276-0ff4dc41e755}' $Core @A $out | Out-Null
  if (-not (Test-Path $out)) { throw 'core.js' }
  return [IO.File]::ReadAllText($out, [Text.Encoding]::UTF8)
}
$M = Core @('msgs') | ConvertFrom-Json

function Box([string]$text, [string[]]$buttons, [bool]$warn = $false) {
  $f = New-Object Windows.Forms.Form
  $f.Text = 'UULA PDF'; $f.RightToLeft = 'Yes'; $f.RightToLeftLayout = $true; $f.TopMost = $true
  $f.StartPosition = 'CenterScreen'; $f.FormBorderStyle = 'FixedDialog'; $f.MaximizeBox = $false; $f.MinimizeBox = $false
  $f.Font = New-Object Drawing.Font('Segoe UI', 10); $f.AutoSize = $true; $f.AutoSizeMode = 'GrowAndShrink'; $f.Padding = 12
  $p = New-Object Windows.Forms.FlowLayoutPanel; $p.FlowDirection = 'TopDown'; $p.AutoSize = $true; $p.Dock = 'Fill'
  $l = New-Object Windows.Forms.Label; $l.Text = $text; $l.AutoSize = $true; $l.MaximumSize = New-Object Drawing.Size(420, 0)
  if ($warn) { $l.ForeColor = [Drawing.Color]::FromArgb(180, 84, 26) }
  $p.Controls.Add($l)
  $bp = New-Object Windows.Forms.FlowLayoutPanel; $bp.AutoSize = $true; $bp.Margin = New-Object Windows.Forms.Padding(0, 12, 0, 0)
  $state = @{ c = $null }
  foreach ($b in $buttons) {
    $x = New-Object Windows.Forms.Button; $x.Text = $b; $x.AutoSize = $true; $x.Padding = New-Object Windows.Forms.Padding(8, 2, 8, 2)
    $x.Add_Click({ $state.c = $this.Text; $f.Close() }.GetNewClosure())
    $bp.Controls.Add($x)
  }
  $p.Controls.Add($bp); $f.Controls.Add($p)
  [void]$f.ShowDialog()
  return $state.c
}
function SizeText([long]$b) { if ($b -gt 1048576) { '{0:N1} {1}' -f ($b / 1048576), $M.mb } else { '{0} {1}' -f [math]::Round($b / 1024), $M.kb } }

# ---------- the file ----------
$parts = (Core @('parse', $Arg)) -split "`n"
$File = $parts[0].Trim(); $Ppi = [int]$parts[1]; $Id = ''; if ($parts.Count -gt 2) { $Id = $parts[2].Trim() }

# ---------- progress for the PDF tool: a tiny local server on 127.0.0.1:47615, only during the export ----------
# steps: 1 save, 2 digits, 3 pictures, 4 PDF, 5 save, 6 done, -1 error (ASCII JSON)
$ProgFile = Join-Path $Base 'progress.json'
$OnFile = Join-Path $Base 'serve.on'
function Prog([int]$step, [string]$a = '', [string]$b = '') {
  $o = [ordered]@{ id = $Id; step = $step }
  if ($step -eq 6) { $o.done = $true; $o.size = [long]$a; $o.name = $b }
  if ($step -eq -1) { $o.error = $a }
  $j = $o | ConvertTo-Json -Compress
  $j = [regex]::Replace($j, '[^\x00-\x7F]', { param($m) '\u{0:x4}' -f [int][char]$m.Value })
  [IO.File]::WriteAllText($ProgFile, $j)
}
Prog 1
Set-Content -Path $OnFile -Value '1'
$Srv = [PowerShell]::Create().AddScript({
  param($P, $On)
  $l = New-Object Net.Sockets.TcpListener([Net.IPAddress]::Loopback, 47615)
  try { $l.Start() } catch { return }
  $quit = $null
  while ($true) {
    if (-not (Test-Path $On)) { if (-not $quit) { $quit = (Get-Date).AddSeconds(6) } elseif ((Get-Date) -gt $quit) { break } }
    if ($l.Pending()) {
      $c = $l.AcceptTcpClient()
      try {
        $s = $c.GetStream(); $s.ReadTimeout = 1000
        $buf = New-Object byte[] 8192; Start-Sleep -Milliseconds 20; if ($s.DataAvailable) { [void]$s.Read($buf, 0, $buf.Length) }
        $body = '{}'; try { $body = [IO.File]::ReadAllText($P) } catch {}
        $bb = [Text.Encoding]::ASCII.GetBytes($body)
        $hd = [Text.Encoding]::ASCII.GetBytes("HTTP/1.1 200 OK`r`nContent-Type: application/json`r`nAccess-Control-Allow-Origin: *`r`nAccess-Control-Allow-Private-Network: true`r`nCache-Control: no-store`r`nContent-Length: $($bb.Length)`r`nConnection: close`r`n`r`n")
        $s.Write($hd, 0, $hd.Length); $s.Write($bb, 0, $bb.Length); $s.Flush()
      } catch {} finally { $c.Close() }
    } else { Start-Sleep -Milliseconds 50 }
  }
  $l.Stop()
}).AddArgument($ProgFile).AddArgument($OnFile)
$SrvRun = $Srv.BeginInvoke()
function StopServer { Remove-Item -Force $OnFile -ErrorAction SilentlyContinue }
if (-not $File) { Box $M.notSaved @($M.ok) $true | Out-Null; exit }
if ($File -match '^https?:') { Box $M.cloud @($M.ok) $true | Out-Null; exit }
$File = $File -replace '/', '\'
if ($File -notmatch '\.pptx$' -or -not (Test-Path -LiteralPath $File)) { Box ($M.notPptx + "`n" + $File) @($M.ok) $true | Out-Null; exit }

$pres = $null; $app = $null; $started = $false
try {
  # 1) the open presentation is saved first (the export reads the file on disk)
  try {
    $run = [Runtime.InteropServices.Marshal]::GetActiveObject('PowerPoint.Application')
    foreach ($p in $run.Presentations) { if ($p.FullName -ieq $File -and -not $p.Saved) { $p.Save() } }
  } catch {}
  Prog 2
  # 2) a copy: Hindi digits, smaller pictures
  $src = Join-Path $Work 'src.pptx'; Copy-Item -LiteralPath $File -Destination $src
  $X = Join-Path $Work 'x'
  [IO.Compression.ZipFile]::ExtractToDirectory($src, $X)
  $info = Core @('prepare', $X, "$Ppi") | ConvertFrom-Json
  Prog 3
  $jpg = [Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | Where-Object { $_.MimeType -eq 'image/jpeg' }
  foreach ($prop in $info.need.PSObject.Properties) {
    $path = Join-Path $X ($prop.Name -replace '/', '\')
    if (-not (Test-Path -LiteralPath $path)) { continue }
    try {
      $bytes = [IO.File]::ReadAllBytes($path)
      $ms = New-Object IO.MemoryStream(, $bytes); $img = [Drawing.Image]::FromStream($ms)
      $s = [math]::Max($prop.Value.w / $img.Width, $prop.Value.h / $img.Height)
      if ($s -lt 0.8) {
        $w = [math]::Max(1, [int][math]::Ceiling($img.Width * $s)); $h = [math]::Max(1, [int][math]::Ceiling($img.Height * $s))
        $bmp = New-Object Drawing.Bitmap($w, $h, [Drawing.Imaging.PixelFormat]::Format32bppArgb)
        $bmp.SetResolution($img.HorizontalResolution, $img.VerticalResolution)
        $g = [Drawing.Graphics]::FromImage($bmp)
        $g.InterpolationMode = 'HighQualityBicubic'; $g.SmoothingMode = 'HighQuality'; $g.PixelOffsetMode = 'HighQuality'; $g.CompositingQuality = 'HighQuality'
        $g.DrawImage($img, 0, 0, $w, $h); $g.Dispose()
        $tmp = "$path.new"
        if ($path -match '\.jpe?g$') {
          $ep = New-Object Drawing.Imaging.EncoderParameters(1)
          $ep.Param[0] = New-Object Drawing.Imaging.EncoderParameter([Drawing.Imaging.Encoder]::Quality, [long]85)
          $bmp.Save($tmp, $jpg, $ep)
        } else { $bmp.Save($tmp, [Drawing.Imaging.ImageFormat]::Png) }
        $bmp.Dispose()
        if ((Get-Item $tmp).Length -lt $bytes.Length) { $img.Dispose(); Move-Item -Force $tmp $path } else { Remove-Item -Force $tmp }
      }
      $img.Dispose(); $ms.Dispose()
    } catch {}
  }
  # zip the copy ([Content_Types].xml first, "/" in the names)
  $conv = Join-Path $Work ('UULA-PDF-' + $Stamp + '.pptx')
  $zs = [IO.File]::Open($conv, 'Create'); $zip = New-Object IO.Compression.ZipArchive($zs, [IO.Compression.ZipArchiveMode]::Create)
  $all = Get-ChildItem -LiteralPath $X -Recurse -File | Sort-Object { if ($_.Name -eq '[Content_Types].xml') { 0 } else { 1 } }
  foreach ($f in $all) {
    $name = $f.FullName.Substring($X.Length + 1) -replace '\\', '/'
    [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $f.FullName, $name, [IO.Compression.CompressionLevel]::Optimal)
  }
  $zip.Dispose(); $zs.Dispose()
  Prog 4
  # 3) PowerPoint makes the PDF from the copy (hidden window; Windows PowerPoint keeps the links)
  try { $app = [Runtime.InteropServices.Marshal]::GetActiveObject('PowerPoint.Application') } catch { $app = New-Object -ComObject PowerPoint.Application; $started = $true }
  $pres = $app.Presentations.Open($conv, -1, 0, 0)     # ReadOnly, not Untitled, no window
  $pdf = Join-Path $Work ('UULA-PDF-' + $Stamp + '.pdf')
  $pres.SaveAs($pdf, 32)                               # ppSaveAsPDF
  $pres.Close(); $pres = $null
  if ($started -and $app.Presentations.Count -eq 0) { $app.Quit() }
  Prog 5
  # 4) next to the .pptx: same name; an older PDF made by UULA PDF is replaced, any other PDF is kept (" - UULA.pdf")
  $baseName = [IO.Path]::Combine([IO.Path]::GetDirectoryName($File), [IO.Path]::GetFileNameWithoutExtension($File))
  $dest = $baseName + '.pdf'
  if (Test-Path -LiteralPath $dest) {
    $txt = [Text.Encoding]::GetEncoding(28591).GetString([IO.File]::ReadAllBytes($dest))
    if ($txt -notmatch 'UULA PDF|\x00U\x00U\x00L\x00A\x00 \x00P\x00D\x00F|FEFF00550055004C0041') { $dest = $baseName + ' - UULA.pdf' }
  }
  Copy-Item -Force -LiteralPath $pdf -Destination $dest
  Prog 6 ([string](Get-Item -LiteralPath $dest).Length) ([IO.Path]::GetFileName($dest))
  StopServer
  $msg = $M.done + "`n`n" + [IO.Path]::GetFileName($dest) + "`n" + (SizeText (Get-Item -LiteralPath $dest).Length)
  if ($info.covers.Count) { $msg += "`n`n" + $M.covers + ' ' + ($info.covers -join [string][char]0x060C + ' ') }
  if ($info.warn.Count) { $msg += "`n`n" + $M.warnMath + ' ' + ($info.warn -join [string][char]0x060C + ' ') }
  $b = Box $msg @($M.open, $M.showWin, $M.ok)
  if ($b -eq $M.open) { Start-Process -FilePath $dest }
  if ($b -eq $M.showWin) { Start-Process explorer.exe -ArgumentList ('/select,"' + $dest + '"') }
} catch {
  try { if ($pres) { $pres.Close() } } catch {}
  try { Prog -1 $_.Exception.Message; StopServer } catch {}
  Box ($M.failed + "`n" + $_.Exception.Message) @($M.ok) $true | Out-Null
} finally {
  try { Remove-Item -Recurse -Force $Work } catch {}
  StopServer
  # let the server answer the last request (it stops ~6 s after serve.on is gone)
  $t = (Get-Date).AddSeconds(8); while (-not $SrvRun.IsCompleted -and (Get-Date) -lt $t) { Start-Sleep -Milliseconds 200 }
}
