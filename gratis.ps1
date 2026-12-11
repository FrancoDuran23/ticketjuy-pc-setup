# Entradas gratis ($0) en el panel del boliche, demo Infinity / TicketJuy. No tiene secretos. Se puede correr mas de una vez.
# Front: el formulario de crear/editar evento acepta precio 0 (antes lo rechazaba con "Precio en pesos, sin centavos.");
#        con 0 muestra "Gratis" debajo del precio; el checkout de un pedido de $0 dice "Obtener entradas gratis".
# Back:  la API de gestion (crear evento, agregar/editar tandas por PATCH) acepta precio 0 y sigue rechazando negativos.
#        Los pedidos de $0 ya los resolvia el back: sin Mercado Pago, entradas emitidas al toque, tope 4 por mail / 30 por IP.
# Si algo falla, vuelve solo a como estaba (front y back) y lo reconstruye.
# Usage: irm https://raw.githubusercontent.com/FrancoDuran23/ticketjuy-pc-setup/gratis1/gratis.ps1 | iex
& {
$ErrorActionPreference='Stop'
$tag='gratis1'
$root='C:\ticketjuy'; $front="$root\TicketJuy"; $core="$root\ticketera-core"
$raw="https://raw.githubusercontent.com/FrancoDuran23/ticketjuy-pc-setup/$tag"
$envFile="$core\deploy\.env"
$compose='deploy/docker-compose.yml'
# f = archivo en el repo, d = destino, h = hash esperado del archivo nuevo, b = hash del original que se espera reemplazar (si ya tiene otro, solo avisa)
$files=@(
  @{f='admin_lib_draft.ts'; d='src/app/admin/_lib/draft.ts'; h='29cc1afc3948a3b8742bc0cf257a7d4d08067fa6d4e612476f2aa77d4751dc0d'; b='58b3105963025ddbbe6992ef655b1d1c0a08f85b6493dd9da430ca55e82f7e92'},
  @{f='admin_lib_store.ts'; d='src/app/admin/_lib/store.ts'; h='c58760658f976b2e7baba42e6881e35ee72c02656d630a34a7647c2c3b4ac990'; b='576761f6ee8b1848d9028ff0cb4296a96df36c1e4abe66345c8276cc35663e6e'},
  @{f='admin_components_event-form.tsx'; d='src/app/admin/_components/event-form.tsx'; h='8275efa19496989447ddcf474e572cb46e02a00a8a46e122e4c159eb948b1fb0'; b='626b91be4f5289f65ba6b731de3fb1fbebf846f88a031fb8a2bb3d80a36a20f8'},
  @{f='components_checkout-form.tsx'; d='src/components/checkout-form.tsx'; h='5a8ac1b19d5f252836ed9ab60954748736331a328a42de37be988a51aef0d58d'; b='81d62514742c4b0846d8fc1d6b91a17cb9131e8a0336fb0f6e2e5b5b3b7c8950'}
)
function HashLf($p){ $t=[System.IO.File]::ReadAllText($p) -replace "`r`n","`n"; $sha=[System.Security.Cryptography.SHA256]::Create(); (($sha.ComputeHash([System.Text.Encoding]::UTF8.GetBytes($t)) | ForEach-Object { $_.ToString('x2') }) -join '') }
function WriteUtf8($p,$t){ [System.IO.File]::WriteAllText($p,$t,(New-Object System.Text.UTF8Encoding($false))) }
function Get-Http($u){ try { Invoke-WebRequest $u -UseBasicParsing -TimeoutSec 60 } catch { if ($_.Exception.Response) { [pscustomobject]@{StatusCode=[int]$_.Exception.Response.StatusCode; Content=''} } else { $null } } }
function EnvVal($k){ $l=Get-Content $envFile -ErrorAction SilentlyContinue | Where-Object { $_ -like "$k=*" } | Select-Object -First 1; if ($l){ ($l -split '=',2)[1] } }
function FrontDest($x){ "$front\" + ($x.d -replace '/','\') }
function Start-Front($api,$key){
  $ErrorActionPreference='Continue'
  docker rm -f ticketjuy-front 2>$null | Out-Null
  docker run -d --name ticketjuy-front --restart unless-stopped -p 127.0.0.1:3000:3000 -e TICKETERA_API_URL=$api -e TICKETERA_FRONT_KEY=$key ticketjuy-front | Out-Null
  $ErrorActionPreference='Stop'
}
function Wait-Front { $s=$null; for ($i=0; $i -lt 24; $i++) { Start-Sleep 5; $s=Get-Http 'http://127.0.0.1:3000/'; if ($s -and $s.StatusCode -eq 200) { break } }; $s }

$stamp=Get-Date -Format 'yyyyMMdd-HHmmss'
$bak="$root\gratis-backup\$stamp"
$tmp="$root\gratis-tmp"; New-Item -ItemType Directory -Force -Path $tmp | Out-Null
$mp="$core\catalog\manage.py"
$frontTouched=$false; $backTouched=$false; $api=$null; $key=$null
$frontState='?'; $backState='?'; $problems=@()

try {
  if (-not (Test-Path "$front\src\app")) { throw "No esta $front (hace falta el front en C:\ticketjuy\TicketJuy)" }
  if (-not (Test-Path $mp)) { throw "No esta $mp (hace falta el back en C:\ticketjuy\ticketera-core)" }

  Write-Host "1/6 Descargando y verificando $($files.Count) archivos del front..."
  foreach ($x in $files) {
    $t="$tmp\$($x.f)"
    Invoke-WebRequest "$raw/gratis/files/$($x.f)" -UseBasicParsing -OutFile $t
    $h=(Get-FileHash $t -Algorithm SHA256).Hash.ToLower()
    if ($h -ne $x.h) { throw "Hash distinto en $($x.f) (descarga incompleta o tag equivocado)" }
  }
  foreach ($x in $files) { if (-not [System.IO.File]::Exists((FrontDest $x))) { throw "No encuentro $($x.d) en $front" } }

  $api=EnvVal 'PUBLIC_API_URL'; if (-not $api -and (Test-Path "$root\API_URL.txt")) { $api=(Get-Content "$root\API_URL.txt" | Select-Object -First 1) }
  $key=EnvVal 'FRONT_API_KEY'
  if (-not $api -or -not $key) {
    $fenv=docker inspect ticketjuy-front --format '{{range .Config.Env}}{{println .}}{{end}}' 2>$null
    if (-not $api){ $api=(($fenv | Where-Object { $_ -like 'TICKETERA_API_URL=*' } | Select-Object -First 1) -split '=',2)[1] }
    if (-not $key){ $key=(($fenv | Where-Object { $_ -like 'TICKETERA_FRONT_KEY=*' } | Select-Object -First 1) -split '=',2)[1] }
  }
  if (-not $api -or -not $key) { throw 'No encuentro API URL o FRONT_API_KEY' }
  $df="$front\Dockerfile.demo"
  if (-not (Test-Path $df)) { Invoke-WebRequest "$raw/front.Dockerfile" -UseBasicParsing -OutFile $df }

  Write-Host "2/6 Front: backup de los originales en $bak\front y copia de los archivos..."
  $frontTouched=$true
  foreach ($x in $files) {
    $dest=FrontDest $x
    $cur=HashLf $dest
    if ($x.b -and $cur -ne $x.b -and $cur -ne $x.h) { Write-Host "AVISO: $($x.d) no es el original que esperaba (se respalda y se reemplaza igual)." -ForegroundColor Yellow }
    $b="$bak\front\" + ($x.d -replace '/','\')
    [void][System.IO.Directory]::CreateDirectory([System.IO.Path]::GetDirectoryName($b))
    [System.IO.File]::Copy($dest,$b,$true)
    [System.IO.File]::Copy("$tmp\$($x.f)",$dest,$true)
  }

  Write-Host '3/6 docker build del front (2-5 min; mientras tanto la web actual sigue andando)...'
  $ErrorActionPreference='Continue'
  docker build -f $df -t ticketjuy-front --build-arg TICKETERA_API_URL=$api --build-arg TICKETERA_FRONT_KEY=$key $front
  $ok=$LASTEXITCODE
  $ErrorActionPreference='Stop'
  if ($ok -ne 0) { throw 'docker build del front fallo' }
  Write-Host 'Reiniciando solo el contenedor ticketjuy-front...'
  Start-Front $api $key

  Write-Host '4/6 Back: la API de gestion acepta precio 0 (catalog/manage.py)...'
  $txt=[System.IO.File]::ReadAllText($mp)
  $rxNew='not 0 <= price <= Decimal\("9999999999\.99"\)'
  $rxOld='not 0 < price <= Decimal\("9999999999\.99"\)'
  if ($txt -match $rxNew) { $backState='ok (ya estaba)' }
  elseif (([regex]::Matches($txt,$rxOld)).Count -ne 1) { throw 'catalog/manage.py no tiene la validacion de precio esperada; no lo toque' }
  else {
    New-Item -ItemType Directory -Force -Path "$bak\core\catalog" | Out-Null
    [System.IO.File]::Copy($mp,"$bak\core\catalog\manage.py",$true)
    $backTouched=$true
    WriteUtf8 $mp ([regex]::Replace($txt,$rxOld,'not 0 <= price <= Decimal("9999999999.99")'))
    Push-Location $core
    try {
      $ErrorActionPreference='Continue'
      docker compose -f $compose up -d --build web
      $okb=$LASTEXITCODE
      $ErrorActionPreference='Stop'
      $apiUp=$false
      for ($i=0; $i -lt 18; $i++) { Start-Sleep 5; $r=Get-Http "$api/api/v1/venues/infinity/events/"; if ($r -and $r.StatusCode -eq 200) { $apiUp=$true; break } }
      $py="import os,django`nos.environ.setdefault('DJANGO_SETTINGS_MODULE','ticketera.settings')`ndjango.setup()`nfrom decimal import Decimal`nfrom catalog.manage import price_value,ValidationError`nfrom django.core.exceptions import ValidationError as V2`ndef chk(v):`n    try:`n        return price_value({'price':v})`n    except (ValidationError,V2):`n        return None`nneg=chk(-1)`nprint('PRICE', chk(0), chk('0'), 'NEG_OK' if neg is None else 'NEG_BAD', chk(12000))"
      $out=''
      if ($apiUp) { $ErrorActionPreference='Continue'; $out=($py | docker compose -f $compose exec -T web python - 2>&1 | Out-String); $ErrorActionPreference='Stop' }
      if ($okb -eq 0 -and $apiUp -and $out -match 'PRICE 0\.00 0\.00 NEG_OK 12000') { $backState='ok' }
      else { Write-Host ($out.Trim()); throw 'la API no volvio bien con el cambio del back' }
    } finally { Pop-Location }
  }

  Write-Host '5/6 Verificando...'
  $base='http://127.0.0.1:3000'
  $h=Wait-Front
  $adm=Get-Http "$base/admin/eventos/nuevo"
  $sm=Get-Http "$base/sitemap.xml"
  $lst=Get-Http "$api/api/v1/venues/infinity/events/"
  if (-not ($h -and $h.StatusCode -eq 200)) { $problems += "front / respondio $(if($h){$h.StatusCode}else{'nada'})" }
  if (-not ($lst -and $lst.StatusCode -eq 200)) { $problems += "API de fechas respondio $(if($lst){$lst.StatusCode}else{'nada'})" }
  foreach ($x in $files) { if ((HashLf (FrontDest $x)) -ne $x.h) { $problems += "$($x.d) no quedo con el contenido nuevo" } }
  if (-not ([System.IO.File]::ReadAllText($mp) -match $rxNew)) { $problems += 'manage.py no quedo con precio 0 permitido' }
  # El texto nuevo del checkout tiene que estar en el build del front.
  $ErrorActionPreference='Continue'
  $grep=((docker exec ticketjuy-front sh -c "grep -rl 'Obtener entradas gratis' .next/static .next/server 2>/dev/null | head -1") | Out-String).Trim()
  $ErrorActionPreference='Stop'
  if ($grep -notmatch '\.next') { $problems += 'el build del front no tiene el texto nuevo del checkout' }
  $frontState=if ($h) { "$($h.StatusCode)" } else { 'sin respuesta' }
  $line="front / $frontState | admin/eventos/nuevo $(if($adm){$adm.StatusCode}) | sitemap $(if($sm){$sm.StatusCode}) | api $(if($lst){$lst.StatusCode}) | back: $backState | backup: $bak"
  if ($problems.Count -gt 0) { throw ($problems -join '; ') }
  Write-Host '6/6 Listo.'
  Write-Host "GRATIS OK: $line" -ForegroundColor Green
  Write-Host 'Proba en el panel: editar una fecha, poner Precio 0 en una entrada y guardar (tiene que dejar).'
} catch {
  $why=$_.Exception.Message
  Write-Host "Fallo: $why" -ForegroundColor Yellow
  $rb=@()
  if ($backTouched -and (Test-Path "$bak\core\catalog\manage.py")) {
    Write-Host 'Revierto el back...' -ForegroundColor Yellow
    [System.IO.File]::Copy("$bak\core\catalog\manage.py",$mp,$true)
    Push-Location $core
    $ErrorActionPreference='Continue'; docker compose -f $compose up -d --build web | Out-Null; $ErrorActionPreference='Stop'
    Pop-Location
    $rb += 'back revertido'
  }
  if ($frontTouched) {
    Write-Host 'Revierto el front y lo reconstruyo (2-5 min)...' -ForegroundColor Yellow
    foreach ($x in $files) {
      $b="$bak\front\" + ($x.d -replace '/','\')
      if (Test-Path $b) { [System.IO.File]::Copy($b,(FrontDest $x),$true) }
    }
    if ($api -and $key -and (Test-Path "$front\Dockerfile.demo")) {
      $ErrorActionPreference='Continue'
      docker build -f "$front\Dockerfile.demo" -t ticketjuy-front --build-arg TICKETERA_API_URL=$api --build-arg TICKETERA_FRONT_KEY=$key $front | Out-Null
      $okr=$LASTEXITCODE
      $ErrorActionPreference='Stop'
      if ($okr -eq 0) { Start-Front $api $key; $rh=Wait-Front; $rb += "front revertido (/ $(if($rh){$rh.StatusCode}else{'sin respuesta'}))" }
      else { $rb += "front: archivos originales restaurados pero el rebuild fallo; la web sigue con la imagen anterior" }
    } else { $rb += 'front: archivos originales restaurados (no reconstrui: falta API URL/clave)' }
  }
  if ($rb.Count -eq 0) { $rb += 'no se cambio nada' }
  Write-Host "GRATIS FAIL: $why | $($rb -join ' | ') | backup: $bak" -ForegroundColor Red
  $ErrorActionPreference='Continue'; docker logs --tail 30 ticketjuy-front 2>&1 | Select-Object -Last 30
} finally {
  Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue
}
}
