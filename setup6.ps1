# TicketJuy demo, part 6: mail config (Resend main + Brevo fallback) in deploy\.env, recreate web, send a test mail.
# No secrets in this file. Values come from a secret gist (KEY=VALUE lines) or a local file.
# Usage (admin PowerShell):
#   powershell -ExecutionPolicy Bypass -File C:\ticketjuy\setup6.ps1 -Gist <gist-id>
#   powershell -ExecutionPolicy Bypass -File C:\ticketjuy\setup6.ps1 -File C:\ticketjuy\mail.txt
#   powershell -ExecutionPolicy Bypass -File C:\ticketjuy\setup6.ps1 -ResendKey re_xxx   (solo cambia la clave de Resend, resto del .env igual)
param(
  [string]$Gist,
  [string]$File,
  [string]$ResendKey,
  [string]$To = 'francoduran232@gmail.com'
)
$ErrorActionPreference = 'Continue'
$env:Path = [Environment]::GetEnvironmentVariable('Path','Machine') + ';' + [Environment]::GetEnvironmentVariable('Path','User')
$root = 'C:\ticketjuy'
$core = "$root\ticketera-core"
$envFile = "$core\deploy\.env"
$compose = 'deploy/docker-compose.yml'

function Set-Env($key, $value) {
  $out = New-Object System.Collections.Generic.List[string]
  $found = $false
  foreach ($line in @(Get-Content $envFile)) {
    if ($line -match ("^" + [regex]::Escape($key) + "=")) {
      if (-not $found) { $out.Add("$key=$value") }
      $found = $true
    } else { $out.Add($line) }
  }
  if (-not $found) { $out.Add("$key=$value") }
  $out | Set-Content -Encoding ascii $envFile
}

if (-not (Test-Path $envFile)) { throw "missing $envFile" }
if ($Gist) {
  $text = (Invoke-WebRequest -UseBasicParsing "https://gist.githubusercontent.com/FrancoDuran23/$Gist/raw" -TimeoutSec 60).Content
} elseif ($File) {
  if (-not (Test-Path $File)) { throw "File not found: $File" }
  $text = Get-Content $File -Raw
} elseif ($ResendKey) {
  $text = (Get-Content $envFile -Raw) + "`nDJANGO_EMAIL_HOST_PASSWORD=$($ResendKey.Trim())`n"
} else { throw 'Pass -Gist <id>, -File <path> or -ResendKey <key>' }

$allowed = '^(DJANGO_EMAIL_(HOST|PORT|HOST_USER|HOST_PASSWORD|USE_TLS)|DJANGO_EMAIL_FALLBACK_(HOST|PORT|HOST_USER|HOST_PASSWORD|USE_TLS)|DJANGO_DEFAULT_FROM_EMAIL|DJANGO_TICKETS_REPLY_TO)$'
$kv = [ordered]@{}
foreach ($l in ($text -split "`r?`n")) {
  $t = $l.Trim()
  if ($t -eq '' -or $t.StartsWith('#')) { continue }
  $i = $t.IndexOf('=')
  if ($i -lt 1) { continue }
  $k = $t.Substring(0, $i).Trim()
  $v = $t.Substring($i + 1).Trim()
  if ($k -match $allowed) { $kv[$k] = $v } else { Write-Host "ignoro clave desconocida: $k" }
}
foreach ($need in @('DJANGO_EMAIL_HOST','DJANGO_EMAIL_HOST_USER','DJANGO_EMAIL_HOST_PASSWORD','DJANGO_DEFAULT_FROM_EMAIL')) {
  if (-not $kv[$need]) { throw "Falta $need en el gist/archivo. No se cambio nada." }
}

$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
Copy-Item $envFile "$envFile.bak-$stamp"
Write-Host "backup: $envFile.bak-$stamp"
foreach ($k in $kv.Keys) {
  # env_file de compose: valor sin comillas; espacios y <> se toman literal
  Set-Env $k $kv[$k]
  if ($k -like '*PASSWORD') { Write-Host "$k=(oculto)" } else { Write-Host "$k=$($kv[$k])" }
}

Set-Location $core
docker compose -f $compose up -d --force-recreate web
$svc = docker compose -f $compose config --services
if ($svc -contains 'worker') { docker compose -f $compose up -d --force-recreate worker }
Write-Host 'esperando que web arranque...'
for ($i = 0; $i -lt 30; $i++) {
  Start-Sleep 3
  $st = docker inspect --format '{{.State.Health.Status}}' ticketjuy-web-1 2>$null
  if ($st -eq 'healthy' -or (docker compose -f $compose exec -T web python -c "print(1)" 2>$null) -eq '1') { break }
}
docker compose -f $compose ps

$py = @'
from django.conf import settings as s
print("backend", s.EMAIL_BACKEND, "host", s.EMAIL_HOST, "fallback", s.EMAIL_FALLBACK_HOST or "-", "from", s.DEFAULT_FROM_EMAIL)
'@
$py | docker compose -f $compose exec -T web python manage.py shell

docker compose -f $compose exec -T web python manage.py sendtestemail $To
if ($LASTEXITCODE -eq 0) { Write-Host "MAIL OK: mail de prueba enviado a $To (revisar bandeja y spam)" }
else {
  Write-Host "MAIL ERROR (exit $LASTEXITCODE). Ultimas lineas de web:"
  docker compose -f $compose logs --tail 30 web
}
# reintenta los mails de entradas pendientes
docker compose -f $compose exec -T web python manage.py send_ticket_emails
Write-Host 'DONE setup6'
