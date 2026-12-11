# "Valida hasta" bien a la vista para el comprador (tandas con hora limite, sobre todo las gratis). No tiene secretos.
# Supone qrhora1 aplicado (y qrhora2 recomendado). Se puede correr mas de una vez.
# Front: la hora y el DIA ("Valida hasta las 02:00 del sab 12/12") en la lista de entradas, el resumen del checkout (cartel "Ojo con el horario"),
#        la pagina del pedido (reserva y entradas ya emitidas, gratis o pagas) y en cada entrada con QR. Sin limite = no se muestra nada.
# Back:  los items del pedido traen validUntil (antes de pagar ya se sabe), el mail de entradas (gratis o pago) lleva un cartel destacado con el horario.
# Hace backup de los archivos, reconstruye back (web) y front, verifica y, si algo falla, devuelve todo como estaba. No toca la base de datos.
# Usage: irm https://raw.githubusercontent.com/FrancoDuran23/ticketjuy-pc-setup/qrhora3/qrhora3.ps1 | iex
& {
$ErrorActionPreference='Stop'
$tag='qrhora3'
$root='C:\ticketjuy'; $front="$root\TicketJuy"; $core="$root\ticketera-core"
$raw="https://raw.githubusercontent.com/FrancoDuran23/ticketjuy-pc-setup/$tag"
$envFile="$core\deploy\.env"
$compose='deploy/docker-compose.yml'
# f = archivo en el repo, d = destino, h = hash esperado del archivo nuevo, b = hash del original que se espera reemplazar ('' = archivo nuevo)
$ffiles=@(
  @{f='lib_format.ts'; d='src/lib/format.ts'; h='c477884dff6c82c5e2cd1d1abeae7c10375daff968d11c0367852692e25842c1'; b='db13453ee2ad7d6efbf726ec94ae7bcd2a0c6f940ea6250807ad0259622e5475'},
  @{f='lib_orders.ts'; d='src/lib/orders.ts'; h='53a102ec72c91814a518a9e71f8ca283a1dbff4a9693ffa235411f748dea16cc'; b='c053210bdfdfd409fabef80af61b1fcc69ffa8041c8a6799345d352690b15e6f'},
  @{f='components_valid-until-notice.tsx'; d='src/components/valid-until-notice.tsx'; h='7fa474a9534b17b4ce060c5b7b21dda6ff3437725cff8de8509e8f4b04c8c47d'; b=''},
  @{f='components_ticket-picker.tsx'; d='src/components/ticket-picker.tsx'; h='06f3434ea4f0199ecb01751346824fb45c6927a69d8f4eaff90c6fbd00a3d34e'; b='fc36a7f123e3db24e00ca71b53865793341a23c3d306500acafaa52e16839cb4'},
  @{f='components_ticket-stub.tsx'; d='src/components/ticket-stub.tsx'; h='163dc4c079c7cf0bbe1265c9b2eb059ca944f1c1d8f05491e1f8d1b8bafb0d95'; b='d64b0af2d086311e2aba9644323bd31c76632e48a84e1b6950da82f3e970c1ad'},
  @{f='components_checkout-form.tsx'; d='src/components/checkout-form.tsx'; h='b2e4c15f407279fcbd9e713a32ca0c9a247b40be1bbbc0261dd13d0eb6b3f8e7'; b='5a8ac1b19d5f252836ed9ab60954748736331a328a42de37be988a51aef0d58d'},
  @{f='app_pedido_page.tsx'; d='src/app/[venue]/[event]/pedido/[order]/page.tsx'; h='eedadee3596b36043f563da78f6b5f83356a2e58541f36eda5d3be7367580098'; b='319fff19af9f0019033a44cf5f5a74c70e2a0fd9bfa97a8215ff512cf27d6ecc'}
)
$bfiles=@(
  @{f='core_catalog_views.py'; d='catalog/views.py'; h='73a4f35400081035313fe478352432aaaf6af5fbb2d7ffd1779e17235e7c8974'; b='d9f26052866a19a7a0cd35da7920a505f8786055c693fee3be6192f578f811ed'},
  @{f='core_catalog_ticket_email.py'; d='catalog/ticket_email.py'; h='3a5c1a42ee0eafabff98fd84846d5d9127b6f0bb676d485fd00abbe29dfcdb2e'; b='ed607c7697072cc533a1a2957a387d8dfd05e28b2e907ac09f59301594387592'},
  @{f='core_catalog_email_entradas.html'; d='catalog/templates/catalog/email/entradas.html'; h='b5cc0d5556c75f44777977e91d58266d9ecf825855c798e81712a8969386cb6b'; b='fedc970c50a6486b4156e3eebcb4d3a1b788f69a736a1985d74fb4a946fbf0a9'},
  @{f='core_catalog_email_entradas.txt'; d='catalog/templates/catalog/email/entradas.txt'; h='a399f20a724895f9f3732700562204425ad710e26494484fa6c379d66a7fe71f'; b='214825e1fc312c9f869f9c34cb31c4843c08f96ac3c75f94b923e372aed7583c'}
)
function HashLf($p){ $t=[System.IO.File]::ReadAllText($p) -replace "`r`n","`n"; $sha=[System.Security.Cryptography.SHA256]::Create(); (($sha.ComputeHash([System.Text.Encoding]::UTF8.GetBytes($t)) | ForEach-Object { $_.ToString('x2') }) -join '') }
function Get-Http($u){ try { Invoke-WebRequest $u -UseBasicParsing -TimeoutSec 60 } catch { if ($_.Exception.Response) { [pscustomobject]@{StatusCode=[int]$_.Exception.Response.StatusCode; Content=''} } else { $null } } }
function EnvVal($k){ $l=Get-Content $envFile -ErrorAction SilentlyContinue | Where-Object { $_ -like "$k=*" } | Select-Object -First 1; if ($l){ ($l -split '=',2)[1] } }
function FDest($x){ "$front\" + ($x.d -replace '/','\') }
function BDest($x){ "$core\" + ($x.d -replace '/','\') }
function Start-Front($api,$key){
  $ErrorActionPreference='Continue'
  docker rm -f ticketjuy-front 2>$null | Out-Null
  docker run -d --name ticketjuy-front --restart unless-stopped -p 127.0.0.1:3000:3000 -e TICKETERA_API_URL=$api -e TICKETERA_FRONT_KEY=$key ticketjuy-front | Out-Null
  $ErrorActionPreference='Stop'
}
function Wait-Front { $s=$null; for ($i=0; $i -lt 24; $i++) { Start-Sleep 5; $s=Get-Http 'http://127.0.0.1:3000/'; if ($s -and $s.StatusCode -eq 200) { break } }; $s }
function Rebuild-Web {
  Push-Location $core
  try { $ErrorActionPreference='Continue'; docker compose -f $compose up -d --build web | Out-Host; $c=$LASTEXITCODE; $ErrorActionPreference='Stop' } finally { Pop-Location }
  $c
}
function Wait-Api($api) { $up=$false; for ($i=0; $i -lt 24; $i++) { Start-Sleep 5; $r=Get-Http "$api/api/v1/venues/infinity/events/"; if ($r -and $r.StatusCode -eq 200) { $up=$true; break } }; $up }

$stamp=Get-Date -Format 'yyyyMMdd-HHmmss'
$bak="$root\qrhora3-backup\$stamp"
$tmp="$root\qrhora3-tmp"; New-Item -ItemType Directory -Force -Path $tmp | Out-Null
$api=$null; $key=$null
$backBacked=@(); $backCreated=@(); $frontBacked=@(); $frontCreated=@(); $backTouched=$false; $frontTouched=$false
$backState='?'; $problems=@()

try {
  if (-not (Test-Path "$front\src\app")) { throw "No esta $front (hace falta el front en C:\ticketjuy\TicketJuy)" }
  if (-not (Test-Path "$core\catalog\models.py")) { throw "No esta el back en $core" }

  Write-Host '1/6 Chequeos previos (qrhora1 aplicado)...'
  if (-not (Test-Path -LiteralPath "$core\catalog\night.py")) { throw 'Falta aplicar qrhora.ps1 antes (no existe catalog/night.py en el back). No se toco nada.' }
  if (-not (Test-Path -LiteralPath "$front\src\app\admin\_lib\valid-until.ts")) { throw 'Falta aplicar qrhora.ps1 antes (no existe valid-until.ts en el panel). No se toco nada.' }
  foreach ($x in $bfiles) {
    $dest=BDest $x
    if (-not [System.IO.File]::Exists($dest)) { throw "No encuentro $($x.d) en el back. No se toco nada." }
    $cur=HashLf $dest
    if ($cur -ne $x.h -and $cur -ne $x.b) { throw "$($x.d) del back no es el que espero (cambio de otra persona?). No se toco nada: mandame esto y lo reviso." }
  }

  Write-Host "2/6 Descargando y verificando $($ffiles.Count + $bfiles.Count) archivos..."
  foreach ($x in ($ffiles + $bfiles)) {
    $t="$tmp\$($x.f)"
    Invoke-WebRequest "$raw/qrhora3/files/$($x.f)" -UseBasicParsing -OutFile $t
    $h=(Get-FileHash -LiteralPath $t -Algorithm SHA256).Hash.ToLower()
    if ($h -ne $x.h) { throw "Hash distinto en $($x.f) (descarga incompleta o tag equivocado)" }
  }

  $api=EnvVal 'PUBLIC_API_URL'; if (-not $api -and (Test-Path "$root\API_URL.txt")) { $api=(Get-Content "$root\API_URL.txt" | Select-Object -First 1) }
  $key=EnvVal 'FRONT_API_KEY'
  if (-not $api -or -not $key) {
    $fenv=docker inspect ticketjuy-front --format '{{range .Config.Env}}{{println .}}{{end}}' 2>$null
    if (-not $api){ $api=(($fenv | Where-Object { $_ -like 'TICKETERA_API_URL=*' } | Select-Object -First 1) -split '=',2)[1] }
    if (-not $key){ $key=(($fenv | Where-Object { $_ -like 'TICKETERA_FRONT_KEY=*' } | Select-Object -First 1) -split '=',2)[1] }
  }
  if (-not $api -or -not $key) { throw 'No encuentro API URL o FRONT_API_KEY' }
  $df="$front\Dockerfile.demo"
  if (-not (Test-Path -LiteralPath $df)) { Invoke-WebRequest "$raw/front.Dockerfile" -UseBasicParsing -OutFile $df }

  Write-Host "3/6 Back: backup en $bak, copia de archivos y reinicio de la API (1-2 min). No hay migracion ni cambios en la base..."
  New-Item -ItemType Directory -Force -Path $bak | Out-Null
  $backTouched=$true
  foreach ($x in $bfiles) {
    $dest=BDest $x
    if ((HashLf $dest) -eq $x.h) { continue }   # ya estaba aplicado
    $b="$bak\core\" + ($x.d -replace '/','\')
    [void][System.IO.Directory]::CreateDirectory([System.IO.Path]::GetDirectoryName($b))
    [System.IO.File]::Copy($dest,$b,$true)
    $backBacked += $x
    [System.IO.File]::Copy("$tmp\$($x.f)",$dest,$true)
  }
  $okb=Rebuild-Web
  $apiUp=Wait-Api $api
  $py=@'
import os,django
os.environ.setdefault('DJANGO_SETTINGS_MODULE','ticketera.settings')
django.setup()
from datetime import datetime,timedelta,timezone
from django.template.loader import render_to_string
from catalog.ticket_email import limit_notice
from catalog.views import items_valid_until
J=timezone(timedelta(hours=-3))
n=limit_notice([{'valid_until':datetime(2026,12,12,2,tzinfo=J),'type':'Free'}])
ctx={'order':None,'event':None,'venue':None,'entries':[],'limit_notice':n,'order_url':'','short_id':'x'}
h=render_to_string('catalog/email/entradas.html',ctx)
t=render_to_string('catalog/email/entradas.txt',ctx)
print('QRHORA3_PY', 'las 02:00 del' in n, 'Ojo con el horario' in h, 'OJO CON EL HORARIO' in t)
'@
  $out=''
  if ($apiUp) { $ErrorActionPreference='Continue'; Push-Location $core; $out=($py | docker compose -f $compose exec -T web python - 2>&1 | Out-String); Pop-Location; $ErrorActionPreference='Stop' }
  if ($okb -eq 0 -and $apiUp -and $out -match 'QRHORA3_PY True True True') { $backState='ok' }
  else { Write-Host ($out.Trim()); throw 'la API no volvio bien con el cambio del back' }
  $lst=Get-Http "$api/api/v1/venues/infinity/events/"
  if ($lst -and $lst.StatusCode -eq 200 -and $lst.Content -match '"ticketTypes":\s*\[\s*\{' -and $lst.Content -notmatch '"validUntilTime"') { throw 'la API publica dejo de devolver validUntilTime' }

  Write-Host '4/6 Front: backup de los originales y copia de los archivos...'
  $frontTouched=$true
  foreach ($x in $ffiles) {
    $dest=FDest $x
    if ([System.IO.File]::Exists($dest)) {
      $cur=HashLf $dest
      if ($cur -eq $x.h) { continue }
      if ($x.b -and $cur -ne $x.b) { Write-Host "AVISO: $($x.d) no es el original que esperaba (se respalda y se reemplaza igual)." -ForegroundColor Yellow }
      $b="$bak\front\" + ($x.d -replace '/','\')
      [void][System.IO.Directory]::CreateDirectory([System.IO.Path]::GetDirectoryName($b))
      [System.IO.File]::Copy($dest,$b,$true)
      $frontBacked += $x
    } else { $frontCreated += $x }
    [void][System.IO.Directory]::CreateDirectory([System.IO.Path]::GetDirectoryName($dest))
    [System.IO.File]::Copy("$tmp\$($x.f)",$dest,$true)
  }

  Write-Host '5/6 docker build del front (2-5 min; mientras tanto la web actual sigue andando)...'
  $ErrorActionPreference='Continue'
  docker build -f $df -t ticketjuy-front --build-arg TICKETERA_API_URL=$api --build-arg TICKETERA_FRONT_KEY=$key $front
  $ok=$LASTEXITCODE
  $ErrorActionPreference='Stop'
  if ($ok -ne 0) { throw 'docker build del front fallo' }
  Write-Host 'Reiniciando solo el contenedor ticketjuy-front...'
  Start-Front $api $key

  Write-Host '6/6 Verificando...'
  $base='http://127.0.0.1:3000'
  $h=Wait-Front
  $adm=Get-Http "$base/admin/eventos/nuevo"
  $lst=Get-Http "$api/api/v1/venues/infinity/events/"
  if (-not ($h -and $h.StatusCode -eq 200)) { $problems += "front / respondio $(if($h){$h.StatusCode}else{'nada'})" }
  if (-not ($lst -and $lst.StatusCode -eq 200)) { $problems += "API de fechas respondio $(if($lst){$lst.StatusCode}else{'nada'})" }
  foreach ($x in $ffiles) { if ((HashLf (FDest $x)) -ne $x.h) { $problems += "$($x.d) no quedo con el contenido nuevo" } }
  foreach ($x in $bfiles) { if ((HashLf (BDest $x)) -ne $x.h) { $problems += "$($x.d) del back no quedo con el contenido nuevo" } }
  $ErrorActionPreference='Continue'
  $g1=((docker exec ticketjuy-front sh -c "grep -rl 'Pasada esa hora' .next/static .next/server 2>/dev/null | head -1") | Out-String).Trim()
  $g2=((docker exec ticketjuy-front sh -c "grep -rl 'hasta (hora)' .next/static 2>/dev/null | head -1") | Out-String).Trim()
  $ErrorActionPreference='Stop'
  if ($g1 -notmatch '\.next') { $problems += 'el build del front no tiene el cartel nuevo del horario' }
  if ($g2 -notmatch '\.next') { $problems += 'el build del front perdio el campo "Valida hasta" del panel' }
  $line="front / $(if($h){$h.StatusCode}else{'sin respuesta'}) | admin/eventos/nuevo $(if($adm){$adm.StatusCode}) | api $(if($lst){$lst.StatusCode}) | back: $backState (sin migracion) | backup: $bak"
  if ($problems.Count -gt 0) { throw ($problems -join '; ') }
  Write-Host "QRHORA3 OK: $line" -ForegroundColor Green
  Write-Host 'Proba: en la pagina de una fecha, una entrada con "Valida hasta" muestra "Valida hasta las 02:00 del sab 12/12"; tambien en el checkout, el pedido, la entrada con QR y el mail.'
} catch {
  $why=$_.Exception.Message
  Write-Host "Fallo: $why" -ForegroundColor Yellow
  $rb=@()
  if ($backTouched -and ($backBacked.Count -gt 0)) {
    Write-Host 'Revierto el back...' -ForegroundColor Yellow
    foreach ($x in $backBacked) { [System.IO.File]::Copy("$bak\core\" + ($x.d -replace '/','\'),(BDest $x),$true) }
    $rc=Rebuild-Web
    $up=Wait-Api $api
    $rb += "back revertido ($(if($up){'API ok'}else{'API sin respuesta, revisar docker compose logs web'}))"
  }
  if ($frontTouched -and ($frontBacked.Count -gt 0 -or $frontCreated.Count -gt 0)) {
    Write-Host 'Revierto el front y lo reconstruyo (2-5 min)...' -ForegroundColor Yellow
    foreach ($x in $frontBacked) { [System.IO.File]::Copy("$bak\front\" + ($x.d -replace '/','\'),(FDest $x),$true) }
    foreach ($x in $frontCreated) { Remove-Item -LiteralPath (FDest $x) -Force -ErrorAction SilentlyContinue }
    if ($api -and $key -and (Test-Path -LiteralPath "$front\Dockerfile.demo")) {
      $ErrorActionPreference='Continue'
      docker build -f "$front\Dockerfile.demo" -t ticketjuy-front --build-arg TICKETERA_API_URL=$api --build-arg TICKETERA_FRONT_KEY=$key $front | Out-Null
      $okr=$LASTEXITCODE
      $ErrorActionPreference='Stop'
      if ($okr -eq 0) { Start-Front $api $key; $rh=Wait-Front; $rb += "front revertido (/ $(if($rh){$rh.StatusCode}else{'sin respuesta'}))" }
      else { $rb += 'front: archivos originales restaurados pero el rebuild fallo; la web sigue con la imagen anterior' }
    } else { $rb += 'front: archivos originales restaurados (no reconstrui: falta API URL/clave)' }
  }
  if ($rb.Count -eq 0) { $rb += 'no se cambio nada' }
  Write-Host "QRHORA3 FAIL: $why | $($rb -join ' | ') | backup: $bak" -ForegroundColor Red
  $ErrorActionPreference='Continue'; docker logs --tail 30 ticketjuy-front 2>&1 | Select-Object -Last 30
} finally {
  Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
}
}
