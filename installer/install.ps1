# ============================================================
#  RodriPort installer (Windows 10/11, PowerShell 5.1+)
#  1. Rainmeter               (winget, else official GitHub release)
#  2. LibreHardwareMonitor    (latest GitHub release)
#  3. .NET Desktop Runtime    (only if that release needs it)
#  4. LHM settings: web server on 0.0.0.0:8085, start minimized to tray,
#     start at logon with admin rights (scheduled task "LibreHardwareMonitor")
#  5. RodriPort skin, loaded in Rainmeter; Rainmeter sample skins unloaded
#  Safe to run again: it skips what is already installed.
# ============================================================
#Requires -Version 5.1
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$Here       = Split-Path -Parent $MyInvocation.MyCommand.Path
$SkinSource = Join-Path $Here 'skin\RodriPort'
if (-not (Test-Path $SkinSource)) { $SkinSource = Join-Path $Here '..\skin\RodriPort' }   # running from a clone of the repo
$LhmDir     = Join-Path $env:ProgramFiles 'RodriPort\LibreHardwareMonitor'
$LhmPort    = 8085
$TaskName   = 'LibreHardwareMonitor'   # same name LHM's own "Run On Windows Startup" uses
$RmExe      = Join-Path $env:ProgramFiles 'Rainmeter\Rainmeter.exe'
$AppDir     = Join-Path $env:ProgramFiles 'RodriPort'
$GhHeaders  = @{ 'User-Agent' = 'RodriPort-Installer' }

Start-Transcript -Path (Join-Path $env:TEMP 'RodriPort-install.log') -Force | Out-Null

function Step($t) { Write-Host ''; Write-Host "==> $t" -ForegroundColor Cyan }
function Ok($t)   { Write-Host "    OK  $t" -ForegroundColor Green }
function Info($t) { Write-Host "    $t" }
function Warn($t) { Write-Host "    !!  $t" -ForegroundColor Yellow }

function Test-Admin {
  $id = [Security.Principal.WindowsIdentity]::GetCurrent()
  (New-Object Security.Principal.WindowsPrincipal $id).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}
if (-not (Test-Admin)) { Write-Host 'Ejecuta Instalar-RodriPort.cmd (pide permisos de administrador).' -ForegroundColor Red; exit 1 }
if (-not (Test-Path $SkinSource)) { Write-Host "No encuentro la carpeta del skin: $SkinSource" -ForegroundColor Red; exit 1 }

$HasWinget = [bool](Get-Command winget -ErrorAction SilentlyContinue)

function Install-WithWinget($id) {
  if (-not $HasWinget) { return $false }
  Info "winget install $id"
  & winget install --id $id --exact --silent --accept-package-agreements --accept-source-agreements --disable-interactivity | Out-Host
  # 0 = installed, -1978335189 = already installed / no newer version
  return ($LASTEXITCODE -eq 0 -or $LASTEXITCODE -eq -1978335189)
}

function Get-LatestRelease($repo) {
  Invoke-RestMethod -Uri "https://api.github.com/repos/$repo/releases/latest" -Headers $GhHeaders
}

function Download($url, $dest) {
  Info "Descargando $url"
  Invoke-WebRequest -Uri $url -OutFile $dest -UseBasicParsing -Headers $GhHeaders
}

# The interactive (desktop) user, even if this window was elevated with other credentials.
$DesktopUser = (Get-CimInstance Win32_ComputerSystem).UserName
if (-not $DesktopUser) { $DesktopUser = "$env:USERDOMAIN\$env:USERNAME" }

# ------------------------------------------------------------ 1. Rainmeter
Step 'Rainmeter'
if (Test-Path $RmExe) {
  Ok 'Ya instalado'
} else {
  $done = Install-WithWinget 'Rainmeter.Rainmeter'
  if (-not (Test-Path $RmExe)) {
    $rel = Get-LatestRelease 'rainmeter/rainmeter'
    $asset = $rel.assets | Where-Object { $_.name -match '^Rainmeter-.*\.exe$' } | Select-Object -First 1
    if (-not $asset) { throw 'No encontre el instalador de Rainmeter en GitHub.' }
    $tmp = Join-Path $env:TEMP $asset.name
    Download $asset.browser_download_url $tmp
    Start-Process -FilePath $tmp -ArgumentList '/S' -Wait
  }
  if (-not (Test-Path $RmExe)) { throw 'Rainmeter no quedo instalado.' }
  Ok 'Instalado'
}

# ------------------------------------------------------------ 2. LibreHardwareMonitor
Step 'LibreHardwareMonitor'
$running = Get-Process -Name 'LibreHardwareMonitor' -ErrorAction SilentlyContinue | Select-Object -First 1
$LhmExe = $null
if ($running -and $running.Path) {
  $LhmExe = $running.Path
  $LhmDir = Split-Path -Parent $LhmExe
  Ok "Ya instalado en $LhmDir"
} elseif (Test-Path (Join-Path $LhmDir 'LibreHardwareMonitor.exe')) {
  $LhmExe = Join-Path $LhmDir 'LibreHardwareMonitor.exe'
  Ok "Ya instalado en $LhmDir"
}

$NeedDotnet = $null
if (-not $LhmExe) {
  $rel = Get-LatestRelease 'LibreHardwareMonitor/LibreHardwareMonitor'
  $zips = @($rel.assets | Where-Object { $_.name -match '\.zip$' -and $_.name -notmatch 'source|Lib[^r]' })
  # Prefer the .NET Framework 4.7.2 build (built into Windows), else the newest .NET build.
  $asset = $zips | Where-Object { $_.name -match 'net4\d\d' } | Select-Object -First 1
  if (-not $asset) { $asset = $zips | Select-Object -First 1 }
  if (-not $asset) { throw 'No encontre el zip de LibreHardwareMonitor en GitHub.' }
  Info "Version $($rel.tag_name): $($asset.name)"
  if ($asset.name -notmatch 'net4\d\d' -and $asset.name -match 'NET[.\-_ ]?(\d{1,2})(?!\d)') { $NeedDotnet = [int]$Matches[1] }
  $zip = Join-Path $env:TEMP $asset.name
  Download $asset.browser_download_url $zip
  New-Item -ItemType Directory -Force -Path $LhmDir | Out-Null
  Expand-Archive -Path $zip -DestinationPath $LhmDir -Force
  $found = Get-ChildItem -Path $LhmDir -Recurse -Filter 'LibreHardwareMonitor.exe' | Select-Object -First 1
  if (-not $found) { throw 'El zip no trae LibreHardwareMonitor.exe' }
  $LhmExe = $found.FullName
  $LhmDir = $found.DirectoryName
  Get-ChildItem -Recurse -LiteralPath $LhmDir | Unblock-File -ErrorAction SilentlyContinue
  Ok "Instalado en $LhmDir"
}

# If we didn't download it, read the needed runtime from the app's runtimeconfig.
if (-not $NeedDotnet) {
  $rc = Join-Path $LhmDir 'LibreHardwareMonitor.runtimeconfig.json'
  if (Test-Path $rc) {
    $txt = Get-Content $rc -Raw
    if ($txt -match '"version"\s*:\s*"(\d+)\.') { $NeedDotnet = [int]$Matches[1] }
  }
}

# ------------------------------------------------------------ 3. .NET Desktop Runtime
Step '.NET Desktop Runtime'
if (-not $NeedDotnet) {
  Ok 'No hace falta (usa .NET Framework, incluido en Windows)'
} else {
  $rtDir = Join-Path $env:ProgramFiles 'dotnet\shared\Microsoft.WindowsDesktop.App'
  $have = (Test-Path $rtDir) -and (Get-ChildItem $rtDir -Directory | Where-Object { $_.Name -like "$NeedDotnet.*" })
  if ($have) {
    Ok ".NET $NeedDotnet ya instalado"
  } else {
    $null = Install-WithWinget "Microsoft.DotNet.DesktopRuntime.$NeedDotnet"
    $have = (Test-Path $rtDir) -and (Get-ChildItem $rtDir -Directory | Where-Object { $_.Name -like "$NeedDotnet.*" })
    if (-not $have) {
      $script = Join-Path $env:TEMP 'dotnet-install.ps1'
      Download 'https://dot.net/v1/dotnet-install.ps1' $script
      & $script -Runtime windowsdesktop -Channel "$NeedDotnet.0" -Architecture x64 -InstallDir (Join-Path $env:ProgramFiles 'dotnet') | Out-Host
    }
    Ok ".NET $NeedDotnet listo"
  }
}

# ------------------------------------------------------------ 4. LHM settings + autostart
Step 'Configurando LibreHardwareMonitor (servidor web, bandeja, inicio con Windows)'
Get-Process -Name 'LibreHardwareMonitor' -ErrorAction SilentlyContinue | ForEach-Object {
  # Close it so it doesn't overwrite the settings when it exits
  $_.CloseMainWindow() | Out-Null; Start-Sleep -Seconds 2
  if (-not $_.HasExited) { $_.Kill() }
}
Start-Sleep -Seconds 1

$cfgPath = [IO.Path]::ChangeExtension($LhmExe, '.config')
[xml]$cfg = if (Test-Path $cfgPath) { Get-Content $cfgPath -Raw } else { '<?xml version="1.0" encoding="utf-8"?><configuration><appSettings /></configuration>' }
$app = $cfg.DocumentElement.SelectSingleNode('appSettings')
if (-not $app) { $app = $cfg.DocumentElement.AppendChild($cfg.CreateElement('appSettings')) }
$wanted = [ordered]@{
  runWebServerMenuItem = 'true'
  listenerIp           = '0.0.0.0'
  listenerPort         = "$LhmPort"
  authenticationEnabled = 'false'
  startMinMenuItem     = 'true'
  minTrayMenuItem      = 'true'
  minCloseMenuItem     = 'true'
}
foreach ($k in $wanted.Keys) {
  $node = $app.SelectSingleNode("add[@key='$k']")
  if (-not $node) { $node = $app.AppendChild($cfg.CreateElement('add')); $node.SetAttribute('key', $k) }
  $node.SetAttribute('value', $wanted[$k])
}
$cfg.Save($cfgPath)
Ok "Ajustes guardados en $cfgPath"

# The task runs a tiny launcher at logon and every 2 minutes. It starts LHM and the process-list
# helper (top.ps1) only if they aren't running, so they come back after a slow logon, a crash,
# or someone closing them.
New-Item -ItemType Directory -Force -Path $AppDir | Out-Null
foreach ($f in 'start-lhm.vbs', 'top.ps1', 'open-rodriport.vbs') { Copy-Item (Join-Path $Here $f) (Join-Path $AppDir $f) -Force }
$launcher = Join-Path $AppDir 'start-lhm.vbs'
$topScript = Join-Path $AppDir 'top.ps1'
# Restart the process-list helper so an updated top.ps1 takes effect
Get-CimInstance Win32_Process -Filter "Name = 'powershell.exe'" | Where-Object { $_.CommandLine -like '*RodriPort\top.ps1*' } |
  ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
$action    = New-ScheduledTaskAction -Execute "$env:SystemRoot\System32\wscript.exe" -Argument "`"$launcher`" `"$LhmExe`" `"$topScript`"" -WorkingDirectory $LhmDir
$trigger   = New-ScheduledTaskTrigger -AtLogOn -User $DesktopUser
$trigger.Delay = 'PT15S'
$trigger.Repetition = (New-ScheduledTaskTrigger -Once -At (Get-Date) -RepetitionInterval (New-TimeSpan -Minutes 2)).Repetition
$principal = New-ScheduledTaskPrincipal -UserId $DesktopUser -LogonType Interactive -RunLevel Highest
$settings  = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable `
  -MultipleInstances IgnoreNew -ExecutionTimeLimit (New-TimeSpan -Minutes 1)
Register-ScheduledTask -TaskName $TaskName -Action $action -Trigger $trigger -Principal $principal -Settings $settings `
  -Description 'Starts LibreHardwareMonitor on Windows startup.' -Force | Out-Null
Ok "Arranca con Windows y se revisa cada 2 minutos (tarea programada '$TaskName', usuario $DesktopUser)"

Start-ScheduledTask -TaskName $TaskName
$web = $false
for ($i = 0; $i -lt 30 -and -not $web; $i++) {
  Start-Sleep -Seconds 1
  try {
    $r = Invoke-WebRequest -Uri "http://127.0.0.1:$LhmPort/data.json" -UseBasicParsing -TimeoutSec 2
    $web = $r.StatusCode -eq 200
  } catch { }
}
if ($web) { Ok "Servidor de sensores respondiendo en http://127.0.0.1:$LhmPort" }
else { Warn "El servidor de sensores no respondio. Abre LibreHardwareMonitor > Options > Remote Web Server y marca Run." }

# ------------------------------------------------------------ 5. RodriPort skin
Step 'Skin RodriPort'
$rmIni = Join-Path $env:APPDATA 'Rainmeter\Rainmeter.ini'
if (-not (Get-Process -Name 'Rainmeter' -ErrorAction SilentlyContinue)) {
  # explorer.exe starts it as the normal (non-admin) user
  Start-Process -FilePath 'explorer.exe' -ArgumentList "`"$RmExe`""
  for ($i = 0; $i -lt 20 -and -not (Test-Path $rmIni); $i++) { Start-Sleep -Seconds 1 }
  Start-Sleep -Seconds 3
}

$skinsPath = $null
if (Test-Path $rmIni) {
  $line = Select-String -Path $rmIni -Pattern '^\s*SkinPath\s*=\s*(.+)$' | Select-Object -First 1
  if ($line) { $skinsPath = $line.Matches[0].Groups[1].Value.Trim() }
}
if (-not $skinsPath) { $skinsPath = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'Rainmeter\Skins' }
$dest = Join-Path $skinsPath 'RodriPort'

$userVars = Join-Path $dest '@Resources\Variables.inc'
if (Test-Path $userVars) {
  Copy-Item $userVars "$userVars.bak" -Force
  Info "Tus ajustes anteriores quedaron en Variables.inc.bak"
}
New-Item -ItemType Directory -Force -Path $dest | Out-Null
Copy-Item -Path (Join-Path $SkinSource '*') -Destination $dest -Recurse -Force
Ok "Copiado a $dest"

& $RmExe '!RefreshApp'
Start-Sleep -Seconds 3
foreach ($c in 'illustro\Welcome', 'illustro\Clock', 'illustro\System', 'illustro\Disk', 'illustro\Network', 'illustro\Google', 'illustro\Recycle Bin') {
  & $RmExe '!DeactivateConfig' $c
}
& $RmExe '!ActivateConfig' 'RodriPort' 'RodriPort.ini'
Ok 'RodriPort cargado en el escritorio'

# ------------------------------------------------------------ 6. Icon, shortcuts, start with Windows
Step 'Icono, accesos directos y arranque con Windows'
$icon = Join-Path $AppDir 'RodriPort.ico'
Copy-Item (Join-Path $SkinSource '@Resources\RodriPort.ico') $icon -Force
$opener = Join-Path $AppDir 'open-rodriport.vbs'
$wscript = "$env:SystemRoot\System32\wscript.exe"
$shell = New-Object -ComObject WScript.Shell
foreach ($p in @(@{ Dir = [Environment]::GetFolderPath('Programs'); Note = 'menu Inicio' },
                 @{ Dir = [Environment]::GetFolderPath('Desktop');  Note = 'escritorio' })) {
  $lnk = $shell.CreateShortcut((Join-Path $p.Dir 'RodriPort.lnk'))
  $lnk.TargetPath = $wscript
  $lnk.Arguments = "`"$opener`" `"$RmExe`""
  $lnk.WorkingDirectory = $AppDir
  $lnk.IconLocation = "$icon,0"
  $lnk.Description = 'RodriPort: hora, clima, temperaturas y luz del dia'
  $lnk.Save()
  Ok "Acceso directo en $($p.Note)"
}
# Start with Windows: one entry in the user's Run key, which the widget's menu can turn on and off.
# Rainmeter's own startup shortcut is removed so that turning it off really works.
$oldLnk = Join-Path ([Environment]::GetFolderPath('Startup')) 'RodriPort.lnk'
if (Test-Path $oldLnk) { Remove-Item $oldLnk -Force }
$rmStartup = Join-Path ([Environment]::GetFolderPath('Startup')) 'Rainmeter.lnk'
if (Test-Path $rmStartup) { Remove-Item $rmStartup -Force }
Set-ItemProperty -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run' -Name 'RodriPort' -Value "`"$wscript`" `"$opener`" `"$RmExe`""
Ok 'Arranca con Windows (se puede apagar con clic derecho en el widget)'

Write-Host ''
Write-Host 'Listo. Arrastra el widget a donde quieras; clic derecho para mas opciones.' -ForegroundColor Green
Write-Host "Registro de la instalacion: $env:TEMP\RodriPort-install.log"
Stop-Transcript | Out-Null
