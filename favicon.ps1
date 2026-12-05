# Infinity favicon (transparent PNG) on the TicketJuy demo front. No secrets. Idempotent.
$ErrorActionPreference='Stop'
$root='C:\ticketjuy'; $front="$root\TicketJuy"
$raw='https://raw.githubusercontent.com/FrancoDuran23/ticketjuy-pc-setup/fav2/favicon'
$envFile="$root\ticketera-core\deploy\.env"
if (-not (Test-Path "$front\src\app")) { throw "No esta $front (hace falta el front en C:\ticketjuy\TicketJuy)" }
$ico="$front\src\app\favicon.ico"
$png="$front\src\app\icon.png"
if ((Test-Path $ico) -and -not (Test-Path "$ico.bak")) { Copy-Item $ico "$ico.bak" }
if ((Test-Path $png) -and -not (Test-Path "$png.bak")) { Copy-Item $png "$png.bak" }
New-Item -ItemType Directory -Force -Path "$front\src\app","$front\public\icons" | Out-Null
foreach ($p in @(
  @{u="$raw/favicon.ico"; d=$ico},
  @{u="$raw/icon.png"; d=$png},
  @{u="$raw/apple-touch-icon.png"; d="$front\public\icons\apple-touch-icon.png"}
)) { Invoke-WebRequest $p.u -UseBasicParsing -OutFile $p.d; if ((Get-Item $p.d).Length -lt 1000) { throw "Fallo la descarga de $($p.u)" } }
function EnvVal($k){ $l=Get-Content $envFile -ErrorAction SilentlyContinue | Where-Object { $_ -like "$k=*" } | Select-Object -First 1; if ($l){ ($l -split '=',2)[1] } }
$api=EnvVal 'PUBLIC_API_URL'; if (-not $api -and (Test-Path "$root\API_URL.txt")) { $api=(Get-Content "$root\API_URL.txt" | Select-Object -First 1) }
$key=EnvVal 'FRONT_API_KEY'
if (-not $api -or -not $key) {
  $fenv=docker inspect ticketjuy-front --format '{{range .Config.Env}}{{println .}}{{end}}' 2>$null
  if (-not $api){ $api=(($fenv | Where-Object { $_ -like 'TICKETERA_API_URL=*' } | Select-Object -First 1) -split '=',2)[1] }
  if (-not $key){ $key=(($fenv | Where-Object { $_ -like 'TICKETERA_FRONT_KEY=*' } | Select-Object -First 1) -split '=',2)[1] }
}
if (-not $api -or -not $key) { throw 'No encuentro API URL o FRONT_API_KEY' }
$df="$front\Dockerfile.demo"
if (-not (Test-Path $df)) { Invoke-WebRequest 'https://raw.githubusercontent.com/FrancoDuran23/ticketjuy-pc-setup/fav2/front.Dockerfile' -UseBasicParsing -OutFile $df }
Write-Host 'docker build del front (2-5 min si hay cache)...'
docker build -f $df -t ticketjuy-front --build-arg TICKETERA_API_URL=$api --build-arg TICKETERA_FRONT_KEY=$key $front
if ($LASTEXITCODE -ne 0) { throw 'docker build fallo' }
docker rm -f ticketjuy-front 2>$null
docker run -d --name ticketjuy-front --restart unless-stopped -p 127.0.0.1:3000:3000 -e TICKETERA_API_URL=$api -e TICKETERA_FRONT_KEY=$key ticketjuy-front
Start-Sleep 8
try {
  $r=Invoke-WebRequest 'http://127.0.0.1:3000/favicon.ico' -UseBasicParsing -TimeoutSec 30
  $p=Invoke-WebRequest 'http://127.0.0.1:3000/icon.png' -UseBasicParsing -TimeoutSec 30
  Write-Host "local favicon $($r.StatusCode) $($r.RawContentLength) bytes (ok=5479); icon.png $($p.RawContentLength) bytes (ok=51509 $($p.Headers['Content-Type']))"
} catch { Write-Host "WARN favicon local: $_"; docker logs --tail 30 ticketjuy-front }
Write-Host 'Listo. En el browser: Ctrl+F5 en https://infinityproducciones.app (cache hasta 4 h).'
