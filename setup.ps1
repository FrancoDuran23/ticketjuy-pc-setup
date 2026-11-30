# TicketJuy demo setup on Windows (Docker Desktop + Cloudflare quick tunnel). No secrets in this file.
$ErrorActionPreference = 'Stop'
$env:Path = [Environment]::GetEnvironmentVariable('Path','Machine') + ';' + [Environment]::GetEnvironmentVariable('Path','User')
function Rand([int]$n){ $b = New-Object byte[] $n; [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($b); return $b }
function UrlB64([byte[]]$b){ ([Convert]::ToBase64String($b)).Replace('+','-').Replace('/','_') }
function Hex([byte[]]$b){ ($b | ForEach-Object { $_.ToString('x2') }) -join '' }
$root = 'C:\ticketjuy'
New-Item -ItemType Directory -Force $root | Out-Null
Set-Location $root
if (-not (Test-Path "$root\ticketera-core")) { git clone https://github.com/ignaMartin22/ticketera-core.git }
Set-Location "$root\ticketera-core"
docker version --format '{{.Server.Version}}'
$envFile = "$root\ticketera-core\deploy\.env"
if (-not (Test-Path $envFile)) {
  $secret = (UrlB64 (Rand 48)).TrimEnd('=')
  $pg = Hex (Rand 24)
  $fernet = UrlB64 (Rand 32)
  $front = (UrlB64 (Rand 32)).TrimEnd('=')
@"
DJANGO_SECRET_KEY=$secret
DJANGO_DEBUG=0
DJANGO_ALLOWED_HOSTS=.trycloudflare.com,localhost,127.0.0.1
DJANGO_CSRF_TRUSTED_ORIGINS=https://*.trycloudflare.com
DJANGO_BEHIND_PROXY=1
DJANGO_SSL_REDIRECT=0
DJANGO_HSTS_SECONDS=0
DJANGO_HSTS_PRELOAD=0
POSTGRES_DB=ticketjuy
POSTGRES_USER=ticketjuy
POSTGRES_PASSWORD=$pg
PUBLIC_API_URL=http://localhost:8001
FRONT_BASE_URL=http://localhost:3000
DJANGO_EMAIL_PORT=587
DJANGO_EMAIL_USE_TLS=1
DJANGO_DEFAULT_FROM_EMAIL=TicketJuy Demo <demo@localhost>
MP_TOKEN_ENCRYPTION_KEY=$fernet
TICKET_QR_ACCEPT_LEGACY=1
MP_TEST_TOKENS=1
PAYMENTS_ALLOW_TEST_MODE=1
FRONT_API_KEY=$front
WEB_PORT=8001
"@ | Set-Content -Encoding ascii $envFile
}
docker compose -f deploy/docker-compose.yml up -d --build
Start-Sleep 15
docker compose -f deploy/docker-compose.yml ps
$log = "$root\tunnel-api.log"
if (Test-Path $log) { Remove-Item $log }
Start-Process -WindowStyle Minimized cloudflared -ArgumentList 'tunnel','--no-autoupdate','--url','http://localhost:8001','--logfile',$log
$url = $null
for ($i=0; $i -lt 30 -and -not $url; $i++) { Start-Sleep 2; if (Test-Path $log) { $m = Select-String -Path $log -Pattern 'https://[a-z0-9-]+\.trycloudflare\.com' | Select-Object -First 1; if ($m) { $url = $m.Matches[0].Value } } }
if ($url) {
  (Get-Content $envFile) -replace '^PUBLIC_API_URL=.*', "PUBLIC_API_URL=$url" | Set-Content -Encoding ascii $envFile
  docker compose -f deploy/docker-compose.yml up -d
  Start-Sleep 10
  Set-Content "$root\API_URL.txt" $url
  Write-Host "API_URL=$url"
  try { (Invoke-WebRequest "$url/admin/login/" -UseBasicParsing -TimeoutSec 20).StatusCode } catch { Write-Host "check failed: $_" }
} else { Write-Host 'Tunnel URL not found; see' $log }
