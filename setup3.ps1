# TicketJuy demo, part 3: set user passwords (passed as params, never stored in the repo), (re)start front tunnel, rewrite CREDENCIALES.md.
param([string]$PA, [string]$PV, [string]$PD)
$ErrorActionPreference = 'Continue'
$env:Path = [Environment]::GetEnvironmentVariable('Path','Machine') + ';' + [Environment]::GetEnvironmentVariable('Path','User')
$root = 'C:\ticketjuy'; $core = "$root\ticketera-core"; $envFile = "$core\deploy\.env"
$raw = 'https://raw.githubusercontent.com/FrancoDuran23/ticketjuy-pc-setup/main'
function Tunnel($port, $log){
  for ($try=1; $try -le 4; $try++) {
    Get-CimInstance Win32_Process -Filter "Name='cloudflared.exe'" | Where-Object { $_.CommandLine -like "*localhost:$port*" } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force }
    if (Test-Path $log) { Remove-Item $log }
    Start-Process -WindowStyle Minimized cloudflared -ArgumentList 'tunnel','--no-autoupdate','--url',"http://127.0.0.1:$port",'--logfile',$log
    for ($i=0; $i -lt 30; $i++) { Start-Sleep 2; if (Test-Path $log) { $m = Select-String -Path $log -Pattern 'https://[a-z0-9-]+\.trycloudflare\.com' | Select-Object -First 1; if ($m) { return $m.Matches[0].Value } } }
    Write-Host "tunnel try $try failed:"; if (Test-Path $log) { Get-Content $log -Tail 5 }
    Start-Sleep 15
  }
  return $null
}
Set-Location $core
$api = (Get-Content "$root\API_URL.txt" | Select-Object -First 1)
try { Write-Host "local front -> $((Invoke-WebRequest 'http://127.0.0.1:3000/' -UseBasicParsing -TimeoutSec 30).StatusCode)" } catch { Write-Host "local front ERROR $_"; docker logs --tail 20 ticketjuy-front }
Invoke-WebRequest "$raw/users.py" -UseBasicParsing -OutFile "$root\users.py"
Get-Content "$root\users.py" -Raw | docker compose -f deploy/docker-compose.yml exec -T -e P_ADMIN=$PA -e P_VADMIN=$PV -e P_DOOR=$PD web python manage.py shell
Remove-Item "$root\users.py"
$front = Tunnel 3000 "$root\tunnel-front.log"
Set-Content "$root\FRONT_URL.txt" "$front"
Write-Host "FRONT_URL=$front"
if ($front) {
  (Get-Content $envFile) -replace '^FRONT_BASE_URL=.*', "FRONT_BASE_URL=$front" | Set-Content -Encoding ascii $envFile
  docker compose -f deploy/docker-compose.yml up -d; Start-Sleep 10
}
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
| admin | $PA | Superusuario: admin de Django y backoffice |
| infinity-admin | $PV | Administracion del boliche demo Infinity (login staff) |
| infinity-puerta | $PD | Puerta, escaneo de QR de Infinity (login staff) |

Generado: $(Get-Date -Format 'yyyy-MM-dd HH:mm')
"@
Set-Content -Encoding utf8 "$root\CREDENCIALES.md" $md
foreach ($u in @("$front/", "$front/ingresar", "$api/admin/login/")) { try { Write-Host "$u -> $((Invoke-WebRequest $u -UseBasicParsing -TimeoutSec 30).StatusCode)" } catch { Write-Host "$u -> ERROR $_" } }
Write-Host "DONE FRONT_URL=$front"
