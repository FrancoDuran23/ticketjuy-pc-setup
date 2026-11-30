# TicketJuy demo, part 2: seed data, users, frontend (Docker) and its Cloudflare quick tunnel. No secrets in this file.
$ErrorActionPreference = 'Continue'
$env:Path = [Environment]::GetEnvironmentVariable('Path','Machine') + ';' + [Environment]::GetEnvironmentVariable('Path','User')
$root = 'C:\ticketjuy'; $core = "$root\ticketera-core"; $envFile = "$core\deploy\.env"
$raw = 'https://raw.githubusercontent.com/FrancoDuran23/ticketjuy-pc-setup/main'
function Pw { $c = 'abcdefghijkmnpqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ23456789'; $b = New-Object byte[] 16; [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($b); -join ($b | ForEach-Object { $c[$_ % $c.Length] }) }
function EnvVal($k){ ((Get-Content $envFile | Where-Object { $_ -like "$k=*" } | Select-Object -First 1) -split '=',2)[1] }
function Tunnel($port, $log){
  Get-CimInstance Win32_Process -Filter "Name='cloudflared.exe'" | Where-Object { $_.CommandLine -like "*localhost:$port*" } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force }
  if (Test-Path $log) { Remove-Item $log }
  Start-Process -WindowStyle Minimized cloudflared -ArgumentList 'tunnel','--no-autoupdate','--url',"http://localhost:$port",'--logfile',$log
  for ($i=0; $i -lt 40; $i++) { Start-Sleep 2; if (Test-Path $log) { $m = Select-String -Path $log -Pattern 'https://[a-z0-9-]+\.trycloudflare\.com' | Select-Object -First 1; if ($m) { return $m.Matches[0].Value } } }
  return $null
}
Set-Location $core
$api = (Get-Content "$root\API_URL.txt" -ErrorAction SilentlyContinue | Select-Object -First 1)
$apiOk = $false; if ($api) { try { $apiOk = ((Invoke-WebRequest "$api/admin/login/" -UseBasicParsing -TimeoutSec 20).StatusCode -eq 200) } catch {} }
if (-not $apiOk) {
  Write-Host 'API tunnel down, starting a new one'
  $api = Tunnel 8001 "$root\tunnel-api.log"
  (Get-Content $envFile) -replace '^PUBLIC_API_URL=.*', "PUBLIC_API_URL=$api" | Set-Content -Encoding ascii $envFile
  Set-Content "$root\API_URL.txt" $api
}
Write-Host "API_URL=$api"
docker compose -f deploy/docker-compose.yml up -d
Start-Sleep 8
# seed + users
docker compose -f deploy/docker-compose.yml exec -T web python manage.py seed_infinity
$pa = Pw; $pv = Pw; $pd = Pw
Invoke-WebRequest "$raw/users.py" -UseBasicParsing -OutFile "$root\users.py"
Get-Content "$root\users.py" -Raw | docker compose -f deploy/docker-compose.yml exec -T -e P_ADMIN=$pa -e P_VADMIN=$pv -e P_DOOR=$pd web python manage.py shell
Remove-Item "$root\users.py"
# frontend
$key = EnvVal 'FRONT_API_KEY'
Set-Location $root
if (-not (Test-Path "$root\TicketJuy")) { git clone https://github.com/ignaMartin22/TicketJuy.git } else { git -C "$root\TicketJuy" pull }
Invoke-WebRequest "$raw/front.Dockerfile" -UseBasicParsing -OutFile "$root\TicketJuy\Dockerfile.demo"
docker build -f "$root\TicketJuy\Dockerfile.demo" -t ticketjuy-front --build-arg TICKETERA_API_URL=$api --build-arg TICKETERA_FRONT_KEY=$key "$root\TicketJuy"
docker rm -f ticketjuy-front 2>$null
docker run -d --name ticketjuy-front --restart unless-stopped -p 127.0.0.1:3000:3000 -e TICKETERA_API_URL=$api -e TICKETERA_FRONT_KEY=$key ticketjuy-front
Start-Sleep 10
$front = Tunnel 3000 "$root\tunnel-front.log"
Set-Content "$root\FRONT_URL.txt" $front
Write-Host "FRONT_URL=$front"
(Get-Content $envFile) -replace '^FRONT_BASE_URL=.*', "FRONT_BASE_URL=$front" | Set-Content -Encoding ascii $envFile
Set-Location $core; docker compose -f deploy/docker-compose.yml up -d; Start-Sleep 8
$md = @"
# TicketJuy demo (PC SERVIDOR) - credenciales

Copia de prueba, separada de produccion. Pagos de Mercado Pago en modo test.
Las direcciones son tuneles rapidos de Cloudflare: cambian si se reinicia la PC o se cierra cloudflared.

## Direcciones
- Sitio publico: $front
- Panel del boliche (login staff): $front/ingresar
- Admin de Django: $api/admin/
- Backoffice de plataforma: $api/plataforma/

## Usuarios
| Usuario | Contrasena | Para que |
|---|---|---|
| admin | $pa | Superusuario: $api/admin/ y $api/plataforma/ |
| infinity-admin | $pv | Administracion del boliche demo Infinity: $front/ingresar |
| infinity-puerta | $pd | Puerta (escaneo de QR) de Infinity: $front/ingresar |

Generado: $(Get-Date -Format 'yyyy-MM-dd HH:mm')
"@
Set-Content -Encoding utf8 "$root\CREDENCIALES.md" $md
foreach ($u in @("$front/", "$front/ingresar", "$api/admin/login/")) { try { Write-Host "$u -> $((Invoke-WebRequest $u -UseBasicParsing -TimeoutSec 30).StatusCode)" } catch { Write-Host "$u -> ERROR $_" } }
docker ps --format '{{.Names}} {{.Status}}'
Write-Host '==== CREDENCIALES ===='
Get-Content "$root\CREDENCIALES.md"
