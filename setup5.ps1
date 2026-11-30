# TicketJuy demo, part 5: take Mercado Pago out of test mode so the venue owner can link his own
# Mercado Pago from the panel (https://infinityproducciones.app/admin/cobros) and sell for real.
# No secrets in this file. The platform MP app credentials come from params, a local file or a secret gist.
#
# Values needed (Mercado Pago developers panel, app created for this PC, NOT the production app):
#   MP_APP_ID          Client ID / App ID of the app (production credentials)
#   MP_CLIENT_SECRET   Client Secret of the app (production credentials)
#   MP_WEBHOOK_SECRET  Webhooks > production mode > secret signature key
# File / gist format (one per line):  MP_APP_ID=...  MP_CLIENT_SECRET=...  MP_WEBHOOK_SECRET=...
#
# Usage:
#   powershell -ExecutionPolicy Bypass -File C:\ticketjuy\setup5.ps1 -Gist <gist-id>
#   powershell -ExecutionPolicy Bypass -File C:\ticketjuy\setup5.ps1 -MpFile C:\ticketjuy\mp.txt
#   powershell -ExecutionPolicy Bypass -File C:\ticketjuy\setup5.ps1 -AppId 123 -ClientSecret abc -WebhookSecret def
#   add -Prueba to keep Mercado Pago in test mode (test seller accounts, no real money)
param(
  [string]$AppId,
  [string]$ClientSecret,
  [string]$WebhookSecret,
  [string]$MpFile,
  [string]$Gist,
  [switch]$Prueba
)
$ErrorActionPreference = 'Continue'
$env:Path = [Environment]::GetEnvironmentVariable('Path','Machine') + ';' + [Environment]::GetEnvironmentVariable('Path','User')
$root = 'C:\ticketjuy'
$core = "$root\ticketera-core"
$envFile = "$core\deploy\.env"
$compose = 'deploy/docker-compose.yml'
$raw = 'https://raw.githubusercontent.com/FrancoDuran23/ticketjuy-pc-setup/main'
$frontUrl = 'https://infinityproducciones.app'
$apiUrl = 'https://api.infinityproducciones.app'
$redirect = "$apiUrl/api/v1/mercadopago/oauth/callback/"
$credPath = "$root\CREDENCIALES.md"

function EnvVal($k) {
  $line = Get-Content $envFile | Where-Object { $_ -like "$k=*" } | Select-Object -First 1
  if ($line) { return ($line -split '=', 2)[1] }
  return $null
}
function Set-Env($key, $value) {
  $out = New-Object System.Collections.Generic.List[string]
  $found = $false
  foreach ($line in @(Get-Content $envFile)) {
    if ($line -match ("^" + [regex]::Escape($key) + "=")) { $out.Add("$key=$value"); $found = $true } else { $out.Add($line) }
  }
  if (-not $found) { $out.Add("$key=$value") }
  $out | Set-Content -Encoding ascii $envFile
}
function Read-KV([string]$text) {
  $h = @{}
  foreach ($l in ($text -split "`r?`n")) {
    $t = $l.Trim()
    if ($t -match '^(MP_APP_ID|MP_CLIENT_SECRET|MP_WEBHOOK_SECRET)\s*=\s*(.+)$') { $h[$Matches[1]] = $Matches[2].Trim().Trim('"') }
  }
  return $h
}

if (-not (Test-Path $envFile)) { throw "missing $envFile" }

# --- platform Mercado Pago app credentials ---
$kv = @{}
if ($MpFile) {
  if (-not (Test-Path $MpFile)) { throw "MpFile not found: $MpFile" }
  $kv = Read-KV (Get-Content $MpFile -Raw)
} elseif ($Gist) {
  $kv = Read-KV ((Invoke-WebRequest -UseBasicParsing "https://gist.githubusercontent.com/FrancoDuran23/$Gist/raw" -TimeoutSec 60).Content)
}
if (-not $AppId) { $AppId = $kv['MP_APP_ID'] }
if (-not $ClientSecret) { $ClientSecret = $kv['MP_CLIENT_SECRET'] }
if (-not $WebhookSecret) { $WebhookSecret = $kv['MP_WEBHOOK_SECRET'] }
if (-not $AppId) { $AppId = EnvVal 'MP_APP_ID' }
if (-not $ClientSecret) { $ClientSecret = EnvVal 'MP_CLIENT_SECRET' }
if (-not $WebhookSecret) { $WebhookSecret = EnvVal 'MP_WEBHOOK_SECRET' }
$bad = @()
if (-not $AppId -or $AppId -notmatch '^\d{6,20}$') { $bad += 'MP_APP_ID (solo numeros)' }
if (-not $ClientSecret -or $ClientSecret.Length -lt 16 -or $ClientSecret -match '\s') { $bad += 'MP_CLIENT_SECRET' }
if (-not $WebhookSecret -or $WebhookSecret.Length -lt 16 -or $WebhookSecret -match '\s') { $bad += 'MP_WEBHOOK_SECRET' }
if ($bad.Count -gt 0) { throw ("Faltan o no son validos: " + ($bad -join ', ') + ". Pasalos con -Gist, -MpFile o -AppId/-ClientSecret/-WebhookSecret. No se cambio nada.") }

# --- backup and edit .env ---
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
Copy-Item $envFile "$envFile.bak-$stamp"
Write-Host "backup: $envFile.bak-$stamp"
if (-not (EnvVal 'MP_TOKEN_ENCRYPTION_KEY')) { throw 'MP_TOKEN_ENCRYPTION_KEY missing in deploy\.env (no la generes de nuevo si ya hubo cuentas vinculadas)' }
Set-Env 'MP_APP_ID' $AppId
Set-Env 'MP_CLIENT_SECRET' $ClientSecret
Set-Env 'MP_WEBHOOK_SECRET' $WebhookSecret
Set-Env 'MP_REDIRECT_URI' $redirect
Set-Env 'PUBLIC_API_URL' $apiUrl
Set-Env 'FRONT_BASE_URL' $frontUrl
Set-Env 'MP_CONNECT_RETURN_URL' "$frontUrl/admin/cobros"
if ($Prueba) { $t = '1' } else { $t = '0' }
Set-Env 'MP_TEST_TOKENS' $t
Set-Env 'PAYMENTS_ALLOW_TEST_MODE' $t
Write-Host "MP_TEST_TOKENS=$t PAYMENTS_ALLOW_TEST_MODE=$t MP_REDIRECT_URI=$redirect"

# --- recreate backend with the new env ---
Set-Location $core
docker compose -f $compose up -d --force-recreate web
Start-Sleep 20
docker compose -f $compose ps

# --- check (prints no secrets) ---
$py = @'
from django.conf import settings as s
from catalog import mp_connect
from catalog.models import MercadoPagoAccount
print("mp_configured", mp_connect.is_configured(), "test_tokens", s.MP_TEST_TOKENS, "allow_test", s.PAYMENTS_ALLOW_TEST_MODE, "webhook_secret", bool(s.MP_WEBHOOK_SECRET))
for a in MercadoPagoAccount.objects.select_related("venue"):
    print("mp_account", a.venue.slug, "live" if a.live_mode else "TEST", "direct" if a.direct else "oauth")
'@
$py | docker compose -f $compose exec -T web python manage.py shell
Write-Host 'Si arriba aparece una mp_account TEST, el duenio tiene que tocar Desvincular y volver a vincular en /admin/cobros.'

# --- daily token refresh (Windows scheduled task, like the cron of the VPS) ---
try {
  $cmd = "docker compose -f `"$core\deploy\docker-compose.yml`" exec -T web python manage.py refresh_mp_tokens >> `"$root\refresh_mp.log`" 2>&1"
  $action = New-ScheduledTaskAction -Execute 'cmd.exe' -Argument "/c $cmd"
  $trigger = New-ScheduledTaskTrigger -Daily -At 4am
  Register-ScheduledTask -TaskName 'TicketJuy refresh_mp_tokens' -Action $action -Trigger $trigger -Force -ErrorAction Stop | Out-Null
  Write-Host 'scheduled task: TicketJuy refresh_mp_tokens 04:00'
} catch { Write-Host "WARN: no pude crear la tarea programada: $_" }

# --- front: must not be in demo mode ---
$fenv = docker inspect ticketjuy-front --format '{{range .Config.Env}}{{println .}}{{end}}' 2>$null
if ($fenv -match 'DEMO_MODE=1') {
  Write-Host 'front tiene DEMO_MODE=1: lo reconstruyo sin demo'
  $key = EnvVal 'FRONT_API_KEY'
  if (-not (Test-Path "$root\TicketJuy\Dockerfile.demo")) { Invoke-WebRequest -UseBasicParsing "$raw/front.Dockerfile" -OutFile "$root\TicketJuy\Dockerfile.demo" }
  docker build -f "$root\TicketJuy\Dockerfile.demo" -t ticketjuy-front --build-arg TICKETERA_API_URL=$apiUrl --build-arg TICKETERA_FRONT_KEY=$key "$root\TicketJuy"
  docker rm -f ticketjuy-front 2>$null
  docker run -d --name ticketjuy-front --restart unless-stopped -p 127.0.0.1:3000:3000 -e TICKETERA_API_URL=$apiUrl -e TICKETERA_FRONT_KEY=$key ticketjuy-front
  Start-Sleep 10
} else { Write-Host 'front: sin DEMO_MODE, no hace falta reconstruir' }

# --- CREDENCIALES.md: drop the "modo test" line ---
if (Test-Path $credPath) {
  $mode = if ($Prueba) { 'Los pagos de Mercado Pago estan en modo prueba (cuentas de prueba, sin plata real).' } else { 'Mercado Pago en modo real: cada boliche vincula su propia cuenta en /admin/cobros y los cobros son de verdad.' }
  (Get-Content $credPath) | ForEach-Object { if ($_ -match 'modo test|modo prueba|modo real') { ($_ -replace '(Los pagos de Mercado Pago (estan|están) en modo test\.|Mercado Pago en modo real.*$|Los pagos de Mercado Pago estan en modo prueba.*$)', $mode) } else { $_ } } | Set-Content -Encoding utf8 $credPath
  Write-Host "updated $credPath"
}

# --- health ---
foreach ($u in @("$apiUrl/admin/login/", "$frontUrl/", "$frontUrl/ingresar")) {
  try { Write-Host "$u -> $((Invoke-WebRequest -UseBasicParsing $u -TimeoutSec 30).StatusCode)" } catch { Write-Host "$u -> ERROR $_" }
}
try { Invoke-WebRequest -UseBasicParsing -Method Post "$apiUrl/api/v1/mercadopago/webhook/" -Body '{}' -ContentType 'application/json' -TimeoutSec 30 | Out-Null } catch { Write-Host "webhook sin firma -> $($_.Exception.Response.StatusCode.value__) (esperado 401 o 400; 503 = falta MP_WEBHOOK_SECRET)" }
Write-Host "DONE modo=$(if ($Prueba) {'prueba'} else {'real'}) panel=$frontUrl/admin/cobros"
