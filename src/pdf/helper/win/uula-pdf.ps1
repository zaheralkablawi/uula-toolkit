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

# ---------- no link: the UULA PDF window (add files, write the English slides of each, then "convert": one file after another) ----------
# a plain path (Send to, a file dropped on the shortcut; several are joined with |) opens the window with those files listed
if (-not $Arg -or $Arg -notmatch '^uulapdf:') {
  $Prefs = Join-Path $Base 'prefs.json'
  $ppi = 200; $enMap = @{}
  try { $pj = Get-Content $Prefs -Raw | ConvertFrom-Json; $ppi = [int]$pj.ppi; if ($pj.enMap) { foreach ($pr in $pj.enMap.PSObject.Properties) { $enMap[$pr.Name] = [string]$pr.Value } } } catch {}
  if (-not $ppi) { $ppi = 200 }
  $f = New-Object Windows.Forms.Form
  $f.Text = 'UULA PDF'; $f.ClientSize = New-Object Drawing.Size(560, 560); $f.StartPosition = 'CenterScreen'
  $f.FormBorderStyle = 'FixedSingle'; $f.MaximizeBox = $false; $f.RightToLeft = 'Yes'; $f.RightToLeftLayout = $true
  $f.Font = New-Object Drawing.Font('Segoe UI', 10); $f.BackColor = [Drawing.Color]::White; $f.AllowDrop = $true
  try { $f.Icon = New-Object Drawing.Icon (Join-Path $Base 'icon.ico') } catch {}
  $blue = [Drawing.Color]::FromArgb(31, 113, 222)
  $zone = New-Object Windows.Forms.Panel; $zone.Location = New-Object Drawing.Point(20, 16); $zone.Size = New-Object Drawing.Size(520, 118)
  $zone.BackColor = [Drawing.Color]::FromArgb(231, 239, 252); $zone.AllowDrop = $true
  $zone.Add_Paint({ param($s, $e) $pen = New-Object Drawing.Pen($blue, 2); $pen.DashStyle = 'Dash'; $e.Graphics.DrawRectangle($pen, 1, 1, $s.Width - 3, $s.Height - 3); $pen.Dispose() })
  $l1 = New-Object Windows.Forms.Label; $l1.Text = [string][char]0x2B07; $l1.Font = New-Object Drawing.Font('Segoe UI Symbol', 18); $l1.ForeColor = $blue
  $l1.TextAlign = 'MiddleCenter'; $l1.Location = New-Object Drawing.Point(0, 4); $l1.Size = New-Object Drawing.Size(520, 34)
  $l2 = New-Object Windows.Forms.Label; $l2.Text = $M.wDrop; $l2.Font = New-Object Drawing.Font('Segoe UI', 12, [Drawing.FontStyle]::Bold)
  $l2.TextAlign = 'MiddleCenter'; $l2.Location = New-Object Drawing.Point(0, 38); $l2.Size = New-Object Drawing.Size(520, 30)
  $bc = New-Object Windows.Forms.Button; $bc.Text = $M.wChoose; $bc.Location = New-Object Drawing.Point(190, 74); $bc.Size = New-Object Drawing.Size(140, 32)
  $zone.Controls.AddRange(@($l1, $l2, $bc))
  # the files
  $g = New-Object Windows.Forms.DataGridView; $g.Location = New-Object Drawing.Point(20, 146); $g.Size = New-Object Drawing.Size(520, 196)
  $g.AllowUserToAddRows = $false; $g.AllowUserToDeleteRows = $false; $g.AllowUserToResizeRows = $false; $g.RowHeadersVisible = $false
  $g.SelectionMode = 'CellSelect'; $g.MultiSelect = $false; $g.BackgroundColor = [Drawing.Color]::White; $g.BorderStyle = 'FixedSingle'
  $g.ColumnHeadersHeightSizeMode = 'DisableResizing'; $g.ColumnHeadersHeight = 28; $g.RowTemplate.Height = 30; $g.AllowDrop = $true
  $c0 = New-Object Windows.Forms.DataGridViewTextBoxColumn; $c0.HeaderText = ''; $c0.Width = 30; $c0.ReadOnly = $true
  $c1 = New-Object Windows.Forms.DataGridViewTextBoxColumn; $c1.HeaderText = $M.wFile; $c1.AutoSizeMode = 'Fill'; $c1.ReadOnly = $true
  $c2 = New-Object Windows.Forms.DataGridViewTextBoxColumn; $c2.HeaderText = $M.wEnCol; $c2.Width = 170
  $c3 = New-Object Windows.Forms.DataGridViewButtonColumn; $c3.HeaderText = ''; $c3.Width = 70
  [void]$g.Columns.AddRange(@($c0, $c1, $c2, $c3))
  foreach ($c in $g.Columns) { $c.SortMode = 'NotSortable' }
  $c2.DefaultCellStyle.Alignment = 'MiddleCenter'; $c0.DefaultCellStyle.Alignment = 'MiddleCenter'
  $empty = New-Object Windows.Forms.Label; $empty.Text = $M.wEmpty; $empty.ForeColor = [Drawing.Color]::Gray; $empty.TextAlign = 'MiddleCenter'; $empty.BackColor = [Drawing.Color]::White
  $empty.Location = New-Object Drawing.Point(40, 214); $empty.Size = New-Object Drawing.Size(480, 60)
  # where the PDFs go: next to each .pptx (the default, every time the window opens) or a folder chosen for this session
  $lo = New-Object Windows.Forms.Label; $lo.Text = $M.wOut; $lo.Font = New-Object Drawing.Font('Segoe UI', 9, [Drawing.FontStyle]::Bold)
  $lo.Location = New-Object Drawing.Point(20, 352); $lo.Size = New-Object Drawing.Size(110, 30); $lo.TextAlign = 'MiddleLeft'
  $lop = New-Object Windows.Forms.Label; $lop.Text = $M.wOutSame; $lop.ForeColor = [Drawing.Color]::Gray; $lop.AutoEllipsis = $true
  $lop.Location = New-Object Drawing.Point(134, 352); $lop.Size = New-Object Drawing.Size(230, 30); $lop.TextAlign = 'MiddleLeft'
  $boc = New-Object Windows.Forms.Button; $boc.Text = $M.wOutChange; $boc.Location = New-Object Drawing.Point(368, 352); $boc.Size = New-Object Drawing.Size(86, 30)
  $bor = New-Object Windows.Forms.Button; $bor.Text = $M.wOutReset; $bor.Location = New-Object Drawing.Point(458, 352); $bor.Size = New-Object Drawing.Size(82, 30); $bor.Visible = $false
  # the quality, the convert button, the progress
  $lq = New-Object Windows.Forms.Label; $lq.Text = $M.wQuality; $lq.Font = New-Object Drawing.Font('Segoe UI', 9, [Drawing.FontStyle]::Bold)
  $lq.Location = New-Object Drawing.Point(20, 390); $lq.Size = New-Object Drawing.Size(110, 30); $lq.TextAlign = 'MiddleLeft'
  $q = @(); $i = 0
  foreach ($v in 150, 200, 300) {
    $r = New-Object Windows.Forms.RadioButton; $r.Appearance = 'Button'; $r.TextAlign = 'MiddleCenter'; $r.Tag = $v
    $r.Text = @($M.qS, $M.qM, $M.qH)[$i] + ' ' + $v; $r.Size = New-Object Drawing.Size(134, 30); $r.Location = New-Object Drawing.Point((134 + $i * 135), 390)
    $r.Checked = ($v -eq $ppi); $q += $r; $i++
  }
  $bgo = New-Object Windows.Forms.Button; $bgo.Text = $M.wConvert; $bgo.Location = New-Object Drawing.Point(190, 432); $bgo.Size = New-Object Drawing.Size(180, 38)
  $bgo.BackColor = $blue; $bgo.ForeColor = [Drawing.Color]::White; $bgo.FlatStyle = 'Flat'; $bgo.Font = New-Object Drawing.Font('Segoe UI', 11, [Drawing.FontStyle]::Bold); $bgo.Enabled = $false
  $bar = New-Object Windows.Forms.ProgressBar; $bar.Location = New-Object Drawing.Point(20, 480); $bar.Size = New-Object Drawing.Size(520, 12); $bar.Visible = $false
  $st = New-Object Windows.Forms.Label; $st.Text = $M.wHint; $st.ForeColor = [Drawing.Color]::Gray; $st.TextAlign = 'MiddleCenter'
  $st.Location = New-Object Drawing.Point(20, 498); $st.Size = New-Object Drawing.Size(520, 50)
  $f.Controls.AddRange(@($zone, $empty, $g, $lo, $lop, $boc, $bor, $lq) + $q + @($bgo, $bar, $st))
  $empty.BringToFront()

  $S = @{ out = ''; busy = $false; rows = New-Object System.Collections.ArrayList; cur = $null; id = ''; todo = @(); k = 0; ok = 0; bad = @(); extra = @(); ppi = 200 }
  $refresh = {
    $empty.Visible = ($g.Rows.Count -eq 0)
    $bgo.Enabled = (-not $S.busy) -and (@($S.rows | Where-Object { $_.state -ne 'ok' }).Count -gt 0)
    $g.Columns[2].ReadOnly = $S.busy; $bc.Enabled = -not $S.busy; $boc.Enabled = -not $S.busy; $bor.Enabled = -not $S.busy
    foreach ($x in $q) { $x.Enabled = -not $S.busy }
  }
  $setRow = {
    param($row)
    $gr = $g.Rows[$S.rows.IndexOf($row)]
    $gr.Cells[0].Value = @{ '' = [string][char]0x2022; 'run' = [string][char]0x23F3; 'ok' = [string][char]0x2713; 'err' = [string][char]0x2717 }[$row.state]
    $gr.Cells[0].Style.ForeColor = @{ '' = [Drawing.Color]::Gray; 'run' = $blue; 'ok' = [Drawing.Color]::SeaGreen; 'err' = [Drawing.Color]::Firebrick }[$row.state]
    $gr.Cells[3].Value = $(if ($row.state -eq 'ok') { $M.open } else { $M.wRemove })
    $gr.Cells[1].ToolTipText = $(if ($row.msg) { $row.msg } else { $row.file })
  }
  $add = {
    param($list)
    foreach ($p in @($list)) {
      if (-not $p -or $p -notmatch '\.pptx$') { continue }
      if (@($S.rows | Where-Object { $_.file -ieq $p }).Count) { continue }
      $row = @{ file = $p; state = ''; dest = ''; msg = '' }
      [void]$S.rows.Add($row)
      $en = ''; if ($enMap.ContainsKey($p)) { $en = $enMap[$p] }
      [void]$g.Rows.Add(@('', [IO.Path]::GetFileName($p), $en, $M.wRemove))
      & $setRow $row
    }
    & $refresh
  }
  $next = {
    if ($S.k -ge $S.todo.Count) {
      $S.busy = $false; $S.cur = $null; $bar.Visible = $false; & $refresh
      $st.ForeColor = $(if ($S.bad.Count) { [Drawing.Color]::Firebrick } else { [Drawing.Color]::SeaGreen })
      $st.Text = ($M.wDoneN -replace '%1', $S.ok -replace '%2', $S.todo.Count)
      if ($S.bad.Count) { $st.Text += "`n" + ($M.wFailN -replace '%1', ($S.bad -join ([string][char]0x060C + ' '))) }
      if ($S.todo.Count -eq 1) { $st.Text = $S.todo[0].msg }
      if ($S.extra.Count) { Box ($S.extra -join "`n`n") @($M.ok) $true | Out-Null }
      return
    }
    $row = $S.todo[$S.k]; $S.cur = $row; $row.state = 'run'; & $setRow $row
    $en = [string]$g.Rows[$S.rows.IndexOf($row)].Cells[2].Value
    $S.id = [string][DateTimeOffset]::Now.ToUnixTimeMilliseconds()
    $link = 'uulapdf://export?file=' + [Uri]::EscapeDataString($row.file) + '&ppi=' + $S.ppi + '&en=' + [Uri]::EscapeDataString($en) + '&q=1&out=' + [Uri]::EscapeDataString($S.out) + '&t=' + $S.id
    Start-Process -FilePath 'wscript.exe' -ArgumentList @('"' + (Join-Path $Base 'launch.vbs') + '"', '"' + $link + '"')
    $S.head = $(if ($S.todo.Count -gt 1) { $M.wNext + ' ' + ($S.k + 1) + '/' + $S.todo.Count + ' ' + [char]0xB7 + ' ' } else { '' }) + [IO.Path]::GetFileName($row.file)
    $st.ForeColor = [Drawing.Color]::Black; $st.Text = $S.head + "`n" + $M.p1
  }
  $bgo.Add_Click({
    [void]$g.EndEdit()
    $sel = ($q | Where-Object { $_.Checked } | Select-Object -First 1); $S.ppi = 200; if ($sel) { $S.ppi = [int]$sel.Tag }
    for ($j = 0; $j -lt $S.rows.Count; $j++) { $enMap[$S.rows[$j].file] = [string]$g.Rows[$j].Cells[2].Value }
    try { [IO.File]::WriteAllText($Prefs, (@{ ppi = $S.ppi; enMap = $enMap } | ConvertTo-Json -Compress)) } catch {}
    $S.todo = @($S.rows | Where-Object { $_.state -ne 'ok' }); $S.k = 0; $S.ok = 0; $S.bad = @(); $S.extra = @()
    foreach ($row in $S.todo) { $row.state = ''; $row.msg = ''; & $setRow $row }
    $S.busy = $true; $bar.Value = 0; $bar.Visible = $true; & $refresh
    & $next
  })
  $showOut = { if ($S.out) { $lop.Text = $S.out; $lop.ForeColor = [Drawing.Color]::Black; $bor.Visible = $true } else { $lop.Text = $M.wOutSame; $lop.ForeColor = [Drawing.Color]::Gray; $bor.Visible = $false } }
  $boc.Add_Click({ $d = New-Object Windows.Forms.FolderBrowserDialog; if ($S.out) { $d.SelectedPath = $S.out }; if ($d.ShowDialog() -eq 'OK') { $S.out = $d.SelectedPath; & $showOut } })
  $bor.Add_Click({ $S.out = ''; & $showOut })
  $g.Add_CellContentClick({
    param($s, $e)
    if ($e.ColumnIndex -ne 3 -or $e.RowIndex -lt 0) { return }
    $row = $S.rows[$e.RowIndex]
    if ($row.state -eq 'ok' -and $row.dest) { Start-Process -FilePath $row.dest; return }
    if ($S.busy) { return }
    $S.rows.RemoveAt($e.RowIndex); $g.Rows.RemoveAt($e.RowIndex); & $refresh
  })
  $drop = { param($s, $e) & $add @($e.Data.GetData([Windows.Forms.DataFormats]::FileDrop)) }
  $enter = { param($s, $e) if ($e.Data.GetDataPresent([Windows.Forms.DataFormats]::FileDrop)) { $e.Effect = 'Copy' } }
  foreach ($c in @($f, $zone, $l1, $l2, $g, $empty)) { $c.AllowDrop = $true; $c.Add_DragEnter($enter); $c.Add_DragDrop($drop) }
  $bc.Add_Click({ $d = New-Object Windows.Forms.OpenFileDialog; $d.Filter = 'PowerPoint (*.pptx)|*.pptx'; $d.Multiselect = $true; if ($d.ShowDialog() -eq 'OK') { & $add $d.FileNames } })
  # the progress of the current file, read from progress.json (written by the export process)
  $pct = @{ 1 = 5; 2 = 18; 3 = 35; 4 = 55; 5 = 92 }
  $tm = New-Object Windows.Forms.Timer; $tm.Interval = 500
  $tm.Add_Tick({
    if (-not $S.cur) { return }
    try { $j = Get-Content (Join-Path $Base 'progress.json') -Raw | ConvertFrom-Json } catch { return }
    if ([string]$j.id -ne $S.id) { return }
    $row = $S.cur; $n = [math]::Max(1, $S.todo.Count)
    if ($j.error) { $row.state = 'err'; $row.msg = $M.failed + ' ' + $j.error; $S.bad += [IO.Path]::GetFileName($row.file) }
    elseif ($j.done) {
      $row.state = 'ok'; $row.dest = [string]$j.dest; $row.msg = $M.done + '  ' + $j.name + '  ' + (SizeText ([long]$j.size)); $S.ok++
      if ($j.extra) { $S.extra += ([IO.Path]::GetFileName($row.file) + ":`n" + $j.extra) }
    }
    elseif ($pct.ContainsKey([int]$j.step)) {
      $bar.Value = [int](($S.k + $pct[[int]$j.step] / 100) / $n * 100); $st.Text = $S.head + "`n" + ([string]$j.step) + '/5 ' + [char]0xB7 + ' ' + $M.('p' + $j.step); return
    } else { return }
    & $setRow $row; $S.cur = $null; $S.k++; $bar.Value = [int]($S.k / $n * 100); & $next
  })
  $tm.Start()
  $f.Add_Shown({ if ($Arg) { & $add ($Arg -split '\|') } else { & $refresh } })
  [void]$f.ShowDialog()
  exit
}

# ---------- the file ----------
$parts = (Core @('parse', $Arg)) -split "`n"
$File = $parts[0].Trim(); $Ppi = [int]$parts[1]; $Id = ''; if ($parts.Count -gt 2) { $Id = $parts[2].Trim() }
$Quiet = $Arg -match '[?&]q=1(&|$)'
$Out = ''; if ($Arg -match '[?&]out=([^&]*)') { $Out = [Uri]::UnescapeDataString($Matches[1]) }
$En = $null; if ($parts.Count -gt 3 -and $parts[3].Trim()) { $En = $parts[3].Trim() }
if ($null -eq $En) { try { $En = [string](Get-Content (Join-Path $Base 'prefs.json') -Raw | ConvertFrom-Json).en } catch { $En = '' } }

# ---------- progress for the PDF tool: a tiny local server on 127.0.0.1:47615, only during the export ----------
# steps: 1 save, 2 digits, 3 pictures, 4 PDF, 5 save, 6 done, -1 error (ASCII JSON)
$ProgFile = Join-Path $Base 'progress.json'
$OnFile = Join-Path $Base 'serve.on'
function Prog([int]$step, [string]$a = '', [string]$b = '') {
  $o = [ordered]@{ id = $Id; step = $step }
  if ($step -eq 6) { $o.done = $true; $o.size = [long]$a; $o.name = $b; $o.dest = $script:DestPath; $o.extra = $script:Extra }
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
if ($File -notmatch '\.pptx$' -or -not (Test-Path -LiteralPath $File)) { if ($Quiet) { Prog -1 ($M.notPptx + ' ' + $File) } else { Box ($M.notPptx + "`n" + $File) @($M.ok) $true | Out-Null }; exit }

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
  $info = Core @('prepare', $X, "$Ppi", "$En") | ConvertFrom-Json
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
  $outDir = [IO.Path]::GetDirectoryName($File); if ($Out -and (Test-Path -LiteralPath $Out)) { $outDir = $Out }
  $baseName = [IO.Path]::Combine($outDir, [IO.Path]::GetFileNameWithoutExtension($File))
  $dest = $baseName + '.pdf'
  if (Test-Path -LiteralPath $dest) {
    $txt = [Text.Encoding]::GetEncoding(28591).GetString([IO.File]::ReadAllBytes($dest))
    if ($txt -notmatch 'UULA PDF|\x00U\x00U\x00L\x00A\x00 \x00P\x00D\x00F|FEFF00550055004C0041') { $dest = $baseName + ' - UULA.pdf' }
  }
  Copy-Item -Force -LiteralPath $pdf -Destination $dest
  $msg = $M.done + "`n`n" + [IO.Path]::GetFileName($dest) + "`n" + (SizeText (Get-Item -LiteralPath $dest).Length)
  $Extra = ''
  if ($info.covers.Count) { $Extra += $M.covers + ' ' + ($info.covers -join [string][char]0x060C + ' ') }
  if ($info.warn.Count) { if ($Extra) { $Extra += "`n" }; $Extra += $M.warnMath + ' ' + ($info.warn -join [string][char]0x060C + ' ') }
  if ($Extra) { $msg += "`n`n" + $Extra }
  $DestPath = $dest
  if (-not $info.warn.Count) { $Extra = '' }   # the window shows only the math warning after the batch
  Prog 6 ([string](Get-Item -LiteralPath $dest).Length) ([IO.Path]::GetFileName($dest))
  StopServer
  if ($Quiet) { return }
  $b = Box $msg @($M.open, $M.showWin, $M.ok)
  if ($b -eq $M.open) { Start-Process -FilePath $dest }
  if ($b -eq $M.showWin) { Start-Process explorer.exe -ArgumentList ('/select,"' + $dest + '"') }
} catch {
  try { if ($pres) { $pres.Close() } } catch {}
  try { Prog -1 $_.Exception.Message; StopServer } catch {}
  if (-not $Quiet) { Box ($M.failed + "`n" + $_.Exception.Message) @($M.ok) $true | Out-Null }
} finally {
  try { Remove-Item -Recurse -Force $Work } catch {}
  StopServer
  # let the server answer the last request (it stops ~6 s after serve.on is gone)
  $t = (Get-Date).AddSeconds(8); while (-not $SrvRun.IsCompleted -and (Get-Date) -lt $t) { Start-Sleep -Milliseconds 200 }
}
