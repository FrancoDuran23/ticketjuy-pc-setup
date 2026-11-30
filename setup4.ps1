# TicketJuy demo, part 4: named Cloudflare tunnel on a fixed domain, update backend/front URLs, rewrite CREDENCIALES.md.
# No secrets in this file. Pass the tunnel token and (optionally) passwords as params, or read them at runtime.
param(
  [string]$Token,
  [string]$TokenFile,
  [string]$TokenUrl,
  [string]$Gist,
  [string]$PA,
  [string]$PV,
  [string]$PD
)
$ErrorActionPreference = 'Continue'
$env:Path = [Environment]::GetEnvironmentVariable('Path','Machine') + ';' + [Environment]::GetEnvironmentVariable('Path','User')
$root = 'C:\ticketjuy'
$core = "$root\ticketera-core"
$envFile = "$core\deploy\.env"
$raw = 'https://raw.githubusercontent.com/FrancoDuran23/ticketjuy-pc-setup/main'
$frontUrl = 'https://infinityproducciones.app'
$apiUrl = 'https://api.infinityproducciones.app'
$credPath = "$root\CREDENCIALES.md"

function Require-Admin {
  $id = [Security.Principal.WindowsIdentity]::GetCurrent()
  $p = New-Object Security.Principal.WindowsPrincipal($id)
  return $p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}
function EnvVal($k) {
  if (-not (Test-Path $envFile)) { return $null }
  $line = Get-Content $envFile | Where-Object { $_ -like "$k=*" } | Select-Object -First 1
  if ($line) { return ($line -split '=', 2)[1] }
  return $null
}
function Set-Env($key, $value) {
  $lines = @()
  if (Test-Path $envFile) { $lines = @(Get-Content $envFile) }
  $found = $false
  $out = New-Object System.Collections.Generic.List[string]
  foreach ($line in $lines) {
    if ($line -match ("^" + [regex]::Escape($key) + "=")) {
      $out.Add("$key=$value")
      $found = $true
    } else {
      $out.Add($line)
    }
  }
  if (-not $found) { $out.Add("$key=$value") }
  $out | Set-Content -Encoding ascii $envFile
}
function Get-PwFromMd($path, $user) {
  if (-not (Test-Path $path)) { return $null }
  $line = Get-Content $path | Where-Object { $_ -match ("^\|\s*" + [regex]::Escape($user) + "\s*\|") } | Select-Object -First 1
  if ($line) {
    $cols = @($line.Split('|') | ForEach-Object { $_.Trim() } | Where-Object { $_ -ne '' })
    if ($cols.Count -ge 2) { return $cols[1] }
  }
  return $null
}
function Get-RemoteText($url) {
  return (Invoke-WebRequest -UseBasicParsing $url -TimeoutSec 60).Content
}

# --- token ---
if (-not $Token -and $TokenFile) {
  if (-not (Test-Path $TokenFile)) { throw "TokenFile not found: $TokenFile" }
  $Token = (Get-Content $TokenFile -Raw).Trim()
}
if (-not $Token -and $TokenUrl) { $Token = (Get-RemoteText $TokenUrl).Trim() }
if (-not $Token -and $Gist) {
  $Token = (Get-RemoteText "https://gist.githubusercontent.com/FrancoDuran23/$Gist/raw").Trim()
}
if (-not $Token) { throw 'Pass -Token, -TokenFile, -TokenUrl or -Gist' }

# --- passwords (never stored in the repo; read from existing md if params omitted) ---
if (-not $PA) { $PA = Get-PwFromMd $credPath 'admin' }
if (-not $PV) { $PV = Get-PwFromMd $credPath 'infinity-admin' }
if (-not $PD) { $PD = Get-PwFromMd $credPath 'infinity-puerta' }
if (-not $PA -or -not $PV -or -not $PD) {
  Write-Host 'WARN: no pude leer las 3 contrasenas (pasa -PA -PV -PD o deja C:\ticketjuy\CREDENCIALES.md)'
}

# --- cloudflared Windows service ---
$serviceOk = $false
if (-not (Get-Command cloudflared -ErrorAction SilentlyContinue)) {
  Write-Host 'ERROR: cloudflared no esta en PATH'
} elseif (-not (Require-Admin)) {
  Write-Host 'ERROR: cloudflared service install necesita PowerShell como Administrador. Reejecuta el script elevado para dejar el tunel fijo.'
} else {
  $ErrorActionPreference = 'SilentlyContinue'
  cloudflared service uninstall | Out-Host
  $ErrorActionPreference = 'Continue'
  cloudflared service install $Token | Out-Host
  if ($LASTEXITCODE -eq 0) {
    Start-Sleep 2
    try { Start-Service -Name 'Cloudflared' -ErrorAction Stop; $serviceOk = $true } catch {
      try { Start-Service -Name 'cloudflared' -ErrorAction Stop; $serviceOk = $true } catch {
        Write-Host "WARN: servicio instalado pero no arranco: $_"
      }
    }
  } else {
    Write-Host "ERROR: cloudflared service install fallo (exit $LASTEXITCODE)"
  }
}
if ($serviceOk) { Write-Host 'cloudflared service: OK' }

# Kill leftover quick tunnels, but not the service process
Get-CimInstance Win32_Process -Filter "Name='cloudflared.exe'" | Where-Object {
  $_.CommandLine -and (($_.CommandLine -like '*--url*') -or ($_.CommandLine -like '*trycloudflare*'))
} | ForEach-Object {
  Write-Host "stopping quick-tunnel pid $($_.ProcessId)"
  Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue
}

# --- Docker Desktop starts at login ---
$dockerExe = @("$env:ProgramFiles\Docker\Docker\Docker Desktop.exe", "${env:ProgramFiles(x86)}\Docker\Docker\Docker Desktop.exe") | Where-Object { $_ -and (Test-Path $_) } | Select-Object -First 1
$loginOk = $false
if ($dockerExe) {
  try {
    Set-ItemProperty -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run' -Name 'Docker Desktop' -Value "`"$dockerExe`"" -Force
    $loginOk = $true
    Write-Host "Docker Desktop Run key set: $dockerExe"
  } catch { Write-Host "WARN: no pude escribir la clave Run de Docker Desktop: $_" }
}
foreach ($sp in @("$env:APPDATA\Docker\settings-store.json", "$env:APPDATA\Docker\settings.json")) {
  if (-not (Test-Path $sp)) { continue }
  try {
    $j = Get-Content $sp -Raw | ConvertFrom-Json
    $changed = $false
    foreach ($k in @('AutoStart','openAtLogin','startOnLogin','autoStart')) {
      if ($j.PSObject.Properties.Name -contains $k) {
        if ($j.$k -ne $true) { $j.$k = $true; $changed = $true }
      }
    }
    if ($changed) {
      $j | ConvertTo-Json -Depth 30 | Set-Content -Encoding utf8 $sp
      Write-Host "updated $sp for start at login"
    } else {
      Write-Host "Docker settings file present ($sp); if AutoStart is missing, use the Run key or the checkbox in Docker Desktop > Settings > General."
    }
  } catch { Write-Host "WARN: no pude editar $sp : $_" }
}
if (-not $loginOk) { Write-Host 'NOTE: no se pudo dejar Docker Desktop para que arranque al iniciar sesion; activalo a mano en Docker Desktop > Settings > General > Start Docker Desktop when you sign in.' }

# --- backend .env ---
if (-not (Test-Path $envFile)) { throw "missing $envFile" }
Set-Env 'DJANGO_ALLOWED_HOSTS' 'api.infinityproducciones.app,localhost,127.0.0.1'
Set-Env 'DJANGO_CSRF_TRUSTED_ORIGINS' 'https://api.infinityproducciones.app,https://infinityproducciones.app,https://www.infinityproducciones.app'
Set-Env 'PUBLIC_API_URL' $apiUrl
Set-Env 'FRONT_BASE_URL' $frontUrl
Set-Content -Encoding ascii "$root\API_URL.txt" $apiUrl
Set-Content -Encoding ascii "$root\FRONT_URL.txt" $frontUrl
Set-Location $core
docker compose -f deploy/docker-compose.yml up -d
Start-Sleep 8

# --- rebuild frontend with the fixed API URL; same FRONT_API_KEY as before ---
$key = EnvVal 'FRONT_API_KEY'
if (-not $key) { throw 'FRONT_API_KEY missing in deploy\.env' }
if (-not (Test-Path "$root\TicketJuy")) { git clone https://github.com/ignaMartin22/TicketJuy.git }
if (-not (Test-Path "$root\TicketJuy\Dockerfile.demo")) {
  Invoke-WebRequest -UseBasicParsing "$raw/front.Dockerfile" -OutFile "$root\TicketJuy\Dockerfile.demo"
}
docker build -f "$root\TicketJuy\Dockerfile.demo" -t ticketjuy-front --build-arg TICKETERA_API_URL=$apiUrl --build-arg TICKETERA_FRONT_KEY=$key "$root\TicketJuy"
docker rm -f ticketjuy-front 2>$null
docker run -d --name ticketjuy-front --restart unless-stopped -p 127.0.0.1:3000:3000 -e TICKETERA_API_URL=$apiUrl -e TICKETERA_FRONT_KEY=$key ticketjuy-front
Start-Sleep 10

# --- CREDENCIALES.md (passwords only from params or the existing file) ---
if ($PA -and $PV -and $PD) {
  $when = Get-Date -Format 'yyyy-MM-dd HH:mm'
  $md = @"
# TicketJuy demo (PC SERVIDOR): credenciales

Es una copia de prueba, separada de produccion. Los pagos de Mercado Pago estan en modo test.
Las direcciones son fijas en infinityproducciones.app y deberian seguir funcionando si se reinicia la PC (servicio de Cloudflare Tunnel + Docker).

## Direcciones
- Sitio publico: $frontUrl
- Panel del boliche (login del staff): $frontUrl/ingresar
- Admin de Django: $apiUrl/admin/
- Backoffice de la plataforma: $apiUrl/plataforma/

## Usuarios
| Usuario | Contrasena | Para que sirve |
|---|---|---|
| admin | $PA | Superusuario: admin de Django y backoffice de la plataforma |
| infinity-admin | $PV | Administracion del boliche demo Infinity, entra por /ingresar |
| infinity-puerta | $PD | Puerta del boliche Infinity (escaneo de QR), entra por /ingresar |

Recomendacion: cada admin cambie su contrasena despues de entrar por primera vez.
Hay una copia de este archivo en la PC, en C:\ticketjuy\CREDENCIALES.md.

Generado: $when
"@
  Set-Content -Encoding utf8 $credPath $md
  Write-Host "rewrote $credPath"
} else {
  Write-Host "WARN: no reescribi CREDENCIALES.md porque faltan contrasenas"
}

# --- health checks ---
foreach ($u in @('http://127.0.0.1:3000/', 'http://127.0.0.1:8001/admin/login/', "$frontUrl/", "$frontUrl/ingresar", "$apiUrl/admin/login/")) {
  try { Write-Host "$u -> $((Invoke-WebRequest -UseBasicParsing $u -TimeoutSec 30).StatusCode)" } catch { Write-Host "$u -> ERROR $_" }
}
docker ps --format '{{.Names}} {{.Status}}'
Get-Service -Name 'Cloudflared','cloudflared' -ErrorAction SilentlyContinue | Format-Table Name, Status, StartType -AutoSize | Out-String | Write-Host
Write-Host "DONE FRONT_URL=$frontUrl API_URL=$apiUrl serviceOk=$serviceOk dockerLogin=$loginOk"
