# RodriPort process list helper.
# Every 3 seconds writes the 5 busiest programs (CPU %, RAM %) to %ProgramData%\RodriPort\top.txt,
# which the widget reads. Started (hidden, with admin rights so it can see every program) by
# start-lhm.vbs from the "LibreHardwareMonitor" scheduled task. Only one copy runs at a time.
#
# File format (Windows-1252 text):
#   T|<unix time>
#   P|<name>|<cpu %>|<ram %>     x5, busiest first
#   S|<cpu %>|<ram %>            sum of the five
$ErrorActionPreference = 'SilentlyContinue'
$mutex = New-Object System.Threading.Mutex($false, 'Global\RodriPortTop')
if (-not $mutex.WaitOne(0)) { exit }

$dir = Join-Path $env:ProgramData 'RodriPort'
New-Item -ItemType Directory -Force -Path $dir | Out-Null
$out = Join-Path $dir 'top.txt'
$tmp = "$out.tmp"
$inv = [Globalization.CultureInfo]::InvariantCulture
$enc = [Text.Encoding]::GetEncoding(1252)
$cores = [Environment]::ProcessorCount
$totalRam = [double](Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory
$skip = @('Idle', 'System', 'Registry', 'Memory Compression', 'Secure System')
$label = @{}     # process name -> friendly name (file description), cached
$trademarks = '\(R\)|\(TM\)|[' + [char]0x00AE + [char]0x2122 + ']'
$prev = @{}
$prevT = [DateTime]::UtcNow

function Friendly($p) {
  $n = $p.ProcessName
  if ($label.ContainsKey($n)) { return $label[$n] }
  $d = $null
  try { $d = $p.MainModule.FileVersionInfo.FileDescription } catch { }
  if ($d) { $d = (($d -replace $trademarks, '') -replace '\s+', ' ').Trim() }
  if (-not $d -or $d.Length -gt 26) { $d = $n }
  $label[$n] = $d
  return $d
}

while ($true) {
  Start-Sleep -Seconds 3
  $now = [DateTime]::UtcNow
  $dt = ($now - $prevT).TotalSeconds
  $prevT = $now
  $cur = @{}
  $agg = @{}
  foreach ($p in [System.Diagnostics.Process]::GetProcesses()) {
    if ($p.Id -le 4 -or $skip -contains $p.ProcessName) { $p.Dispose(); continue }
    $key = $p.ProcessName
    $cpu = 0.0
    try {
      $t = $p.TotalProcessorTime.TotalSeconds
      $cur[$p.Id] = $t
      if ($prev.ContainsKey($p.Id)) { $cpu = [Math]::Max(0, $t - $prev[$p.Id]) }
    } catch { }
    $ws = 0.0
    try { $ws = [double]$p.WorkingSet64 } catch { }
    if (-not $agg.ContainsKey($key)) { $agg[$key] = @{ cpu = 0.0; ram = 0.0; proc = $p } } else { $p.Dispose() }
    $agg[$key].cpu += $cpu
    $agg[$key].ram += $ws
  }
  $prev = $cur

  $rows = foreach ($k in $agg.Keys) {
    [pscustomobject]@{
      proc = $agg[$k].proc
      cpu  = 100.0 * $agg[$k].cpu / ($dt * $cores)
      ram  = 100.0 * $agg[$k].ram / $totalRam
    }
  }
  $top = $rows | Sort-Object -Property @{ Expression = { [Math]::Round($_.cpu, 1) } }, ram -Descending | Select-Object -First 5

  $lines = New-Object System.Collections.Generic.List[string]
  $lines.Add('T|' + [DateTimeOffset]::UtcNow.ToUnixTimeSeconds())
  $sc = 0.0; $sr = 0.0
  foreach ($r in $top) {
    $name = (Friendly $r.proc) -replace '\|', '/'
    $lines.Add('P|' + $name + '|' + $r.cpu.ToString('0.0', $inv) + '|' + $r.ram.ToString('0.0', $inv))
    $sc += $r.cpu; $sr += $r.ram
  }
  $lines.Add('S|' + $sc.ToString('0.0', $inv) + '|' + $sr.ToString('0.0', $inv))
  foreach ($v in $agg.Values) { $v.proc.Dispose() }

  [IO.File]::WriteAllLines($tmp, $lines, $enc)
  Move-Item -LiteralPath $tmp -Destination $out -Force
}
