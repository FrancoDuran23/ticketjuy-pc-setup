# "Valida hasta" por tanda (hora limite del QR en la puerta) para el demo Infinity / TicketJuy. No tiene secretos.
# Supone que gratis.ps1 (gratis1) ya esta aplicado. Se puede correr mas de una vez.
# Cada tanda puede tener una hora (opcional, vacio = sin limite). Las fiestas cruzan la medianoche: en la noche del viernes,
# 02:00 es el sabado a las 02:00; 23:30 es el viernes a las 23:30 (antes de las 08:00 cuenta como el dia despues de la noche).
# Back:  columna nueva TicketType.valid_until_time (nullable) + migracion 0023, API de gestion y publica, puerta rechaza
#        con 409 "Entrada vencida: valida hasta las HH:MM" (sin quemar la entrada), mail con la hora.
# Front: campo "Valida hasta (hora)" en el panel con la fecha resuelta, la hora en la pagina de la fecha, y el aviso en el escaner.
# Antes de tocar nada hace un backup de la base (pg_dump). Si algo falla, devuelve el codigo a como estaba (la columna nueva queda: es inofensiva).
# Usage: irm https://raw.githubusercontent.com/FrancoDuran23/ticketjuy-pc-setup/qrhora1/qrhora.ps1 | iex
& {
$ErrorActionPreference='Stop'
$tag='qrhora1'
$root='C:\ticketjuy'; $front="$root\TicketJuy"; $core="$root\ticketera-core"
$raw="https://raw.githubusercontent.com/FrancoDuran23/ticketjuy-pc-setup/$tag"
$envFile="$core\deploy\.env"
$compose='deploy/docker-compose.yml'
# f = archivo en el repo, d = destino, h = hash esperado del archivo nuevo, b = hash del original que se espera reemplazar
$ffiles=@(
  @{f='lib_mock-data.ts'; d='src/lib/mock-data.ts'; h='1f20340f99f5543b354e6e9f89da46241fe641851e3fd1c58fedf2e8ba1d0570'; b='db9858558f428e2dcc1c0f20cb7be055a1ad6cd9ee0b3b95f1739266b9233f98'},
  @{f='admin_lib_server.ts'; d='src/app/admin/_lib/server.ts'; h='b1cb566d88c94f21a486a7b15b275ee80dc3e869ba931356685d0215fce9573b'; b='a8eed41c606a7a4b1605726a026f5bba2ec3ac09bea162c82b1c2deac704b218'},
  @{f='admin_lib_store.ts'; d='src/app/admin/_lib/store.ts'; h='8b579a7cd6d3ceb9d77162b495158caac4cc62b13a9141e090d642a6515af8f2'; b='c58760658f976b2e7baba42e6881e35ee72c02656d630a34a7647c2c3b4ac990'},
  @{f='admin_lib_draft.ts'; d='src/app/admin/_lib/draft.ts'; h='6c690130a2b2d7f6361389036cbc38f7a4b357d392927d888cbb9ed1ca61a384'; b='29cc1afc3948a3b8742bc0cf257a7d4d08067fa6d4e612476f2aa77d4751dc0d'},
  @{f='admin_lib_valid-until.ts'; d='src/app/admin/_lib/valid-until.ts'; h='c32a7b27a593352bb5a575f923fc6dd41239c8da57e2e70bee66cdada6e98c5b'; b=''},
  @{f='admin_components_event-form.tsx'; d='src/app/admin/_components/event-form.tsx'; h='880da99183a84dc96efc8931747919558cd0b5f80bacd79d33a6692a37d31c12'; b='8275efa19496989447ddcf474e572cb46e02a00a8a46e122e4c159eb948b1fb0'},
  @{f='components_ticket-picker.tsx'; d='src/components/ticket-picker.tsx'; h='fc36a7f123e3db24e00ca71b53865793341a23c3d306500acafaa52e16839cb4'; b='ed6f385cc50eff6fdbe4f72bf84859b4b9c1b5f129ece317c7e414fbe4915ba5'},
  @{f='lib_door.ts'; d='src/lib/door.ts'; h='b043a11e1c8f88fe051f1d6bdebae8200a020f18d7d0dc430c5760a285b847d4'; b='76256b01a4dafd047072a5a30b6b63327157b6e724089c31ae9a6b26f03fcc2f'},
  @{f='app_puerta_actions.ts'; d='src/app/puerta/actions.ts'; h='ca951e709356f1e48fa65464f9686607882994830a064cb7ce46fe0648d5e976'; b='11310ed6a6d8d37217bb2eb269dcc576902164924227bd8efed6278e5f22ed82'},
  @{f='app_puerta_scanner.tsx'; d='src/app/puerta/[venue]/[event]/scanner.tsx'; h='68f4f5449d95afe00d64162a1f3b6683b9099bdd72fe23bb510cc036ca12578b'; b='229a044cb5bfe693bf7d4af615fa34786bde35980004ff3512268cb647d059d4'}
)
$bfiles=@(
  @{f='core_catalog_night.py'; d='catalog/night.py'; h='11dcdb00ec45e8cb2337bec3192edd6b57280a9dac56158325796434fa482477'; b=''},
  @{f='core_catalog_migration_0023.py'; d='catalog/migrations/0023_tickettype_valid_until_time.py'; h='0166f2dbf2fef502b07fe59173bd55f6127f4e030ccd5c8184a3c46d1fbfcc32'; b=''},
  @{f='core_catalog_models.py'; d='catalog/models.py'; h='131c950f36e4439e1f8cab49f7f6e369dd9801445d7ff8fec8a36309c24d3d6b'; b='3f91dd406504bb5db790d7a3c78f57b285566b8395e79d57a8350bcca93a8e88'},
  @{f='core_catalog_manage.py'; d='catalog/manage.py'; h='ce7d2e96a9443e1091efb4a3715c0452a2765cca373a1b141e4ca799399ea9cd'; b='6ecdc747afdcdb15f06c1d18cd2a35955d9131b38d038207d7de47925282da08'},
  @{f='core_catalog_views.py'; d='catalog/views.py'; h='d9f26052866a19a7a0cd35da7920a505f8786055c693fee3be6192f578f811ed'; b='337718936a4f30a63de7d19b4435e9a3d3497dbca10004a71755394f3def5752'},
  @{f='core_catalog_door.py'; d='catalog/door.py'; h='9af351af8d2be8282ffda8098a94c95cb6df2cea041971855ec882cff3b435f3'; b='b7549979ba6b33ffcd05957238c9cb9987d2ee3143cd22a6bc77a1b9a0d6a9a2'},
  @{f='core_catalog_ticket_email.py'; d='catalog/ticket_email.py'; h='ed607c7697072cc533a1a2957a387d8dfd05e28b2e907ac09f59301594387592'; b='8e34e502c301fa07eb4c24f58b76d1b8c344c438dd6995bddde4fe8086a940c7'}
)
$gratisDraft='29cc1afc3948a3b8742bc0cf257a7d4d08067fa6d4e612476f2aa77d4751dc0d'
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
$bak="$root\qrhora-backup\$stamp"
$tmp="$root\qrhora-tmp"; New-Item -ItemType Directory -Force -Path $tmp | Out-Null
$api=$null; $key=$null
$backBacked=@(); $backCreated=@(); $frontBacked=@(); $frontCreated=@(); $backTouched=$false; $frontTouched=$false
$dbState='NO'; $backState='?'; $problems=@()

try {
  if (-not (Test-Path "$front\src\app")) { throw "No esta $front (hace falta el front en C:\ticketjuy\TicketJuy)" }
  if (-not (Test-Path "$core\catalog\models.py")) { throw "No esta el back en $core" }

  Write-Host "1/7 Chequeos previos (gratis1 aplicado, archivos del back como se esperan)..."
  $newDraft=($ffiles | Where-Object { $_.f -eq 'admin_lib_draft.ts' }).h
  $curDraft=HashLf "$front\src\app\admin\_lib\draft.ts"
  if ($curDraft -ne $gratisDraft -and $curDraft -ne $newDraft) { throw 'Falta aplicar gratis.ps1 antes (draft.ts del panel no es el de gratis1). No se toco nada.' }
  if (-not ([System.IO.File]::ReadAllText("$core\catalog\manage.py") -match 'not 0 <= price <=')) { throw 'Falta aplicar gratis.ps1 antes (catalog/manage.py no acepta precio 0). No se toco nada.' }
  foreach ($x in $bfiles) {
    $dest=BDest $x
    if ([System.IO.File]::Exists($dest)) {
      $cur=HashLf $dest
      if ($cur -ne $x.h -and $x.b -and $cur -ne $x.b) { throw "$($x.d) del back no es el original que espero (cambio de otra persona?). No se toco nada: mandame esto y lo reviso." }
    } elseif ($x.b) { throw "No encuentro $($x.d) en el back. No se toco nada." }
  }

  Write-Host "2/7 Descargando y verificando $($ffiles.Count + $bfiles.Count) archivos..."
  foreach ($x in ($ffiles + $bfiles)) {
    $t="$tmp\$($x.f)"
    Invoke-WebRequest "$raw/qrhora/files/$($x.f)" -UseBasicParsing -OutFile $t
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

  Write-Host "3/7 Backup de la base (pg_dump) en $bak ..."
  New-Item -ItemType Directory -Force -Path $bak | Out-Null
  Push-Location $core
  try {
    $ErrorActionPreference='Continue'
    docker compose -f $compose exec -T db sh -c 'pg_dump -U $POSTGRES_USER -d $POSTGRES_DB -Fc -f /tmp/qrhora.dump' 2>&1 | Out-Null
    $okd=$LASTEXITCODE
    if ($okd -eq 0) { docker compose -f $compose cp db:/tmp/qrhora.dump "$bak\db.dump" 2>&1 | Out-Null; $okd=$LASTEXITCODE }
    $ErrorActionPreference='Stop'
  } finally { Pop-Location }
  if ($okd -eq 0 -and (Test-Path -LiteralPath "$bak\db.dump") -and (Get-Item -LiteralPath "$bak\db.dump").Length -gt 1000) { $dbState="si ($([math]::Round((Get-Item -LiteralPath "$bak\db.dump").Length/1KB)) KB)" }
  else { Write-Host 'AVISO: no pude hacer el backup de la base. Sigo igual: lo unico que se agrega es una columna opcional (no se pierde nada).' -ForegroundColor Yellow }

  Write-Host '4/7 Back: copia de archivos, migracion 0023 y reinicio de la API (1-2 min)...'
  $backTouched=$true
  foreach ($x in $bfiles) {
    $dest=BDest $x
    if ([System.IO.File]::Exists($dest)) {
      if ((HashLf $dest) -eq $x.h) { continue }   # ya estaba aplicado
      $b="$bak\core\" + ($x.d -replace '/','\')
      [void][System.IO.Directory]::CreateDirectory([System.IO.Path]::GetDirectoryName($b))
      [System.IO.File]::Copy($dest,$b,$true)
      $backBacked += $x
    } else { $backCreated += $x }
    [void][System.IO.Directory]::CreateDirectory([System.IO.Path]::GetDirectoryName($dest))
    [System.IO.File]::Copy("$tmp\$($x.f)",$dest,$true)
  }
  $okb=Rebuild-Web
  $apiUp=Wait-Api $api
  $py=@'
import os,django
os.environ.setdefault('DJANGO_SETTINGS_MODULE','ticketera.settings')
django.setup()
from datetime import datetime,time,timedelta,timezone
from django.db.migrations.recorder import MigrationRecorder
from catalog.models import TicketType
from catalog.night import resolve_valid_until
J=timezone(timedelta(hours=-3))
a=resolve_valid_until(datetime(2026,12,12,1,tzinfo=J),time(2,0)).isoformat()
b=resolve_valid_until(datetime(2026,12,11,23,tzinfo=J),time(23,30)).isoformat()
m=MigrationRecorder.Migration.objects.filter(app='catalog',name='0023_tickettype_valid_until_time').exists()
n=TicketType.objects.filter(valid_until_time__isnull=False).count()
print('QRHORA_PY', a, b, m, n)
'@
  $out=''
  if ($apiUp) { $ErrorActionPreference='Continue'; Push-Location $core; $out=($py | docker compose -f $compose exec -T web python - 2>&1 | Out-String); Pop-Location; $ErrorActionPreference='Stop' }
  if ($okb -eq 0 -and $apiUp -and $out -match 'QRHORA_PY 2026-12-12T02:00:00-03:00 2026-12-11T23:30:00-03:00 True \d+') { $backState='ok' }
  else { Write-Host ($out.Trim()); throw 'la API no volvio bien con la migracion / el cambio del back' }
  $lst=Get-Http "$api/api/v1/venues/infinity/events/"
  if ($lst -and $lst.StatusCode -eq 200 -and $lst.Content -match '"ticketTypes":\s*\[\s*\{' -and $lst.Content -notmatch '"validUntilTime"') { throw 'la API publica no devuelve validUntilTime' }

  Write-Host '5/7 Front: backup de los originales y copia de los archivos...'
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

  Write-Host '6/7 docker build del front (2-5 min; mientras tanto la web actual sigue andando)...'
  $ErrorActionPreference='Continue'
  docker build -f $df -t ticketjuy-front --build-arg TICKETERA_API_URL=$api --build-arg TICKETERA_FRONT_KEY=$key $front
  $ok=$LASTEXITCODE
  $ErrorActionPreference='Stop'
  if ($ok -ne 0) { throw 'docker build del front fallo' }
  Write-Host 'Reiniciando solo el contenedor ticketjuy-front...'
  Start-Front $api $key

  Write-Host '7/7 Verificando...'
  $base='http://127.0.0.1:3000'
  $h=Wait-Front
  $adm=Get-Http "$base/admin/eventos/nuevo"
  $sm=Get-Http "$base/sitemap.xml"
  $lst=Get-Http "$api/api/v1/venues/infinity/events/"
  if (-not ($h -and $h.StatusCode -eq 200)) { $problems += "front / respondio $(if($h){$h.StatusCode}else{'nada'})" }
  if (-not ($lst -and $lst.StatusCode -eq 200)) { $problems += "API de fechas respondio $(if($lst){$lst.StatusCode}else{'nada'})" }
  foreach ($x in $ffiles) { if ((HashLf (FDest $x)) -ne $x.h) { $problems += "$($x.d) no quedo con el contenido nuevo" } }
  foreach ($x in $bfiles) { if ((HashLf (BDest $x)) -ne $x.h) { $problems += "$($x.d) del back no quedo con el contenido nuevo" } }
  $ErrorActionPreference='Continue'
  $g1=((docker exec ticketjuy-front sh -c "grep -rl 'hasta (hora)' .next/static 2>/dev/null | head -1") | Out-String).Trim()
  $g2=((docker exec ticketjuy-front sh -c "grep -rl 'Entrada vencida' .next/static .next/server 2>/dev/null | head -1") | Out-String).Trim()
  $ErrorActionPreference='Stop'
  if ($g1 -notmatch '\.next') { $problems += 'el build del front no tiene el campo nuevo del panel' }
  if ($g2 -notmatch '\.next') { $problems += 'el build del front no tiene el aviso nuevo del escaner' }
  $line="front / $(if($h){$h.StatusCode}else{'sin respuesta'}) | admin/eventos/nuevo $(if($adm){$adm.StatusCode}) | sitemap $(if($sm){$sm.StatusCode}) | api $(if($lst){$lst.StatusCode}) | back: $backState (migracion 0023 aplicada) | backup base: $dbState | backup: $bak"
  if ($problems.Count -gt 0) { throw ($problems -join '; ') }
  Write-Host "QRHORA OK: $line" -ForegroundColor Green
  Write-Host 'Proba en el panel: editar una fecha, en una entrada poner "Valida hasta" 02:00 y guardar (abajo dice el dia, ej. "Vale hasta el sab 12/12 02:00").'
} catch {
  $why=$_.Exception.Message
  Write-Host "Fallo: $why" -ForegroundColor Yellow
  $rb=@()
  if ($backTouched -and ($backBacked.Count -gt 0 -or $backCreated.Count -gt 0)) {
    Write-Host 'Revierto el back (la columna nueva queda en la base: es opcional e inofensiva)...' -ForegroundColor Yellow
    foreach ($x in $backBacked) { [System.IO.File]::Copy("$bak\core\" + ($x.d -replace '/','\'),(BDest $x),$true) }
    foreach ($x in $backCreated) { Remove-Item -LiteralPath (BDest $x) -Force -ErrorAction SilentlyContinue }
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
  Write-Host "QRHORA FAIL: $why | $($rb -join ' | ') | backup: $bak" -ForegroundColor Red
  $ErrorActionPreference='Continue'; docker logs --tail 30 ticketjuy-front 2>&1 | Select-Object -Last 30
} finally {
  Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
}
}
