# Baja automatica de fechas para el demo Infinity / TicketJuy. No tiene secretos. Se puede correr mas de una vez.
# Cada fecha sale sola de la web a las 10:00 (hora de Jujuy) de la manana siguiente a su noche, y desde ahi no se vende.
# La fecha NO se borra ni se despublica en el admin: sigue completa, con sus ventas.
# Front: oculta la fecha de portada, listado, sitemap y llms.txt; su pagina da "no encontrada" (noindex); el checkout rechaza.
# Back:  rechaza pedidos nuevos con 409 event_finished (catalog/cutoff.py + 4 lineas en catalog/orders.py).
# Usage: irm https://raw.githubusercontent.com/FrancoDuran23/ticketjuy-pc-setup/autobaja1/autobaja.ps1 | iex
$ErrorActionPreference='Stop'
$tag='autobaja1'
$root='C:\ticketjuy'; $front="$root\TicketJuy"; $core="$root\ticketera-core"
$raw="https://raw.githubusercontent.com/FrancoDuran23/ticketjuy-pc-setup/$tag"
$envFile="$core\deploy\.env"
$compose='deploy/docker-compose.yml'
if (-not (Test-Path "$front\src\app")) { throw "No esta $front (hace falta el front en C:\ticketjuy\TicketJuy)" }
# f = archivo en el repo, d = destino, h = hash esperado del archivo nuevo, b = hash del original que se espera reemplazar (si ya tiene otro, solo avisa)
$files=@(
  @{f='lib_cutoff.ts'; d='src/lib/cutoff.ts'; h='0bf8e5439b562fc33ed727d4820d96b3f983c110383b782831b6b31b828efdcc'; b=''},
  @{f='lib_catalog.ts'; d='src/lib/catalog.ts'; h='1812662e0019f67d1d313f926367a8ca5a542eb0c49b8a71a996c6d3537fc1db'; b='ce6ecbac29a1ccbbb3b4a9d2b88cbb079876137cbc9375722c4cee8bd4bd638d'},
  @{f='app_venue_event_pedido_order_page.tsx'; d='src/app/[venue]/[event]/pedido/[order]/page.tsx'; h='319fff19af9f0019033a44cf5f5a74c70e2a0fd9bfa97a8215ff512cf27d6ecc'; b='ab76e1b699dcc53bba6711f209bfd5900befe3370d434263d1f394e3056bd7d8'},
  @{f='app_venue_event_checkout_actions.ts'; d='src/app/[venue]/[event]/checkout/actions.ts'; h='a3e82b68a7b5048bd89b8e2798b4001002bed9c044b68cef5ce14f448a4dcbe1'; b='16b26fd186fb016857c7df378570166afafbc263f06842dfa5c822f8878e021b'},
  @{f='components_checkout-form.tsx'; d='src/components/checkout-form.tsx'; h='81d62514742c4b0846d8fc1d6b91a17cb9131e8a0336fb0f6e2e5b5b3b7c8950'; b='01efc522d7ff50ba6fb8a759800622f58ce6da66a3995de7054f4f3018dfdcc5'},
  @{f='app_llms.txt_route.ts'; d='src/app/llms.txt/route.ts'; h='c71365a1299777578323cf7618b0367b55a14040649bc453b558d0e8e957e3ed'; b='22c4c1dbc720f0391ff21f9a0cbea4cba538c6c9346c2f73e689e583743a6e8a'}
)
$cutoffPy=@{f='core_catalog_cutoff.py'; h='9a053f389a03b4f08933a022c7f45b22d1ae8dae6ae638d7d27f9569891856cf'}
function HashLf($p){ $t=[System.IO.File]::ReadAllText($p) -replace "`r`n","`n"; $sha=[System.Security.Cryptography.SHA256]::Create(); (($sha.ComputeHash([System.Text.Encoding]::UTF8.GetBytes($t)) | ForEach-Object { $_.ToString('x2') }) -join '') }
function WriteUtf8($p,$t){ [System.IO.File]::WriteAllText($p,$t,(New-Object System.Text.UTF8Encoding($false))) }
function Get-Http($u){ try { Invoke-WebRequest $u -UseBasicParsing -TimeoutSec 60 } catch { if ($_.Exception.Response) { [pscustomobject]@{StatusCode=[int]$_.Exception.Response.StatusCode; Content=''} } else { $null } } }
function EnvVal($k){ $l=Get-Content $envFile -ErrorAction SilentlyContinue | Where-Object { $_ -like "$k=*" } | Select-Object -First 1; if ($l){ ($l -split '=',2)[1] } }
$stamp=Get-Date -Format 'yyyyMMdd-HHmmss'
$bak="$root\autobaja-backup\$stamp"
$tmp="$root\autobaja-tmp"; New-Item -ItemType Directory -Force -Path $tmp | Out-Null

Write-Host "1/5 Descargando y verificando $($files.Count + 1) archivos..."
foreach ($x in ($files + $cutoffPy)) {
  $t="$tmp\$($x.f)"
  Invoke-WebRequest "$raw/autobaja/files/$($x.f)" -UseBasicParsing -OutFile $t
  $h=(Get-FileHash $t -Algorithm SHA256).Hash.ToLower()
  if ($h -ne $x.h) { throw "Hash distinto en $($x.f) (descarga incompleta o tag equivocado)" }
}

Write-Host "2/5 Front: backup de los originales en $bak y copia de los archivos..."
foreach ($x in $files) {
  $dest="$front\" + ($x.d -replace '/','\')
  if ([System.IO.File]::Exists($dest)) {
    if ($x.b) { $cur=HashLf $dest; if ($cur -ne $x.b -and $cur -ne (HashLf "$tmp\$($x.f)")) { Write-Host "AVISO: $($x.d) no es el original que esperaba (se respalda y se reemplaza igual)." -ForegroundColor Yellow } }
    $b="$bak\front\" + ($x.d -replace '/','\')
    [void][System.IO.Directory]::CreateDirectory([System.IO.Path]::GetDirectoryName($b))
    [System.IO.File]::Copy($dest,$b,$true)
  }
  [void][System.IO.Directory]::CreateDirectory([System.IO.Path]::GetDirectoryName($dest))
  [System.IO.File]::Copy("$tmp\$($x.f)",$dest,$true)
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
if (-not (Test-Path $df)) { Invoke-WebRequest "$raw/front.Dockerfile" -UseBasicParsing -OutFile $df }

Write-Host '3/5 docker build del front (2-5 min; mientras tanto la web actual sigue andando)...'
$ErrorActionPreference='Continue'
docker build -f $df -t ticketjuy-front --build-arg TICKETERA_API_URL=$api --build-arg TICKETERA_FRONT_KEY=$key $front
$ok=$LASTEXITCODE
$ErrorActionPreference='Stop'
if ($ok -ne 0) { throw "docker build fallo. La web sigue con la version anterior. Los originales estan en $bak\front (copialos de vuelta a $front si hace falta)." }
Write-Host 'Reiniciando solo el contenedor ticketjuy-front...'
$ErrorActionPreference='Continue'
docker rm -f ticketjuy-front 2>$null | Out-Null
docker run -d --name ticketjuy-front --restart unless-stopped -p 127.0.0.1:3000:3000 -e TICKETERA_API_URL=$api -e TICKETERA_FRONT_KEY=$key ticketjuy-front | Out-Null
$ErrorActionPreference='Stop'

Write-Host '4/5 Back: rechazar pedidos de fechas dadas de baja (catalog/cutoff.py + 4 lineas en catalog/orders.py)...'
$backend='omitido'
$op="$core\catalog\orders.py"
if (-not (Test-Path $op)) { Write-Host "AVISO: no encuentro $op, el back queda sin cambios (el front igual ya no vende)." -ForegroundColor Yellow }
else {
  $txt=[System.IO.File]::ReadAllText($op)
  $applied=($txt -match 'event_finished')
  $m=([regex]'(?<i>[ \t]*)if not event\.sales_open:(?<e>\r?\n)[ \t]*raise OrderConflict\("sales_paused"\)').Match($txt)
  if (-not $applied -and -not $m.Success) { Write-Host 'AVISO: catalog/orders.py es distinto al esperado; no lo toque. El front igual ya no vende fechas dadas de baja.' -ForegroundColor Yellow }
  else {
    New-Item -ItemType Directory -Force -Path "$bak\core\catalog" | Out-Null
    [System.IO.File]::Copy($op,"$bak\core\catalog\orders.py",$true)
    [System.IO.File]::Copy("$tmp\$($cutoffPy.f)","$core\catalog\cutoff.py",$true)
    if (-not $applied) {
      $i=$m.Groups['i'].Value; $e=$m.Groups['e'].Value
      $add=$e+$i+'# Baja automatica: pasada la hora de baja de la fecha (catalog/cutoff.py) no se reserva mas.'+$e+$i+'from .cutoff import event_finished'+$e+$i+'if event_finished(event):'+$e+$i+'    raise OrderConflict("event_finished")'
      WriteUtf8 $op ($txt.Insert($m.Index+$m.Length,$add))
    }
    Push-Location $core
    $ErrorActionPreference='Continue'
    docker compose -f $compose up -d --build web
    $okb=$LASTEXITCODE
    $ErrorActionPreference='Stop'
    $apiUp=$false
    for ($i=0; $i -lt 18; $i++) { Start-Sleep 5; $r=Get-Http "$api/api/v1/venues/infinity/events/"; if ($r -and $r.StatusCode -eq 200) { $apiUp=$true; break } }
    $py="import os,django`nos.environ.setdefault('DJANGO_SETTINGS_MODULE','ticketera.settings')`ndjango.setup()`nimport catalog.orders`nfrom catalog.cutoff import event_cutoff`nfrom datetime import datetime,timezone`nprint('CUT', event_cutoff(datetime(2026,12,6,4,tzinfo=timezone.utc)).isoformat())"
    $out=''
    if ($apiUp) { $ErrorActionPreference='Continue'; $out=($py | docker compose -f $compose exec -T web python - 2>&1 | Out-String); $ErrorActionPreference='Stop' }
    if ($okb -eq 0 -and $apiUp -and $out -match 'CUT 2026-12-06T10:00:00-03:00') { $backend='ok' }
    else {
      Write-Host 'La API no volvio bien con el cambio: revierto el back a como estaba...' -ForegroundColor Yellow
      [System.IO.File]::Copy("$bak\core\catalog\orders.py",$op,$true)
      Remove-Item "$core\catalog\cutoff.py" -Force -ErrorAction SilentlyContinue
      $ErrorActionPreference='Continue'
      docker compose -f $compose up -d --build web
      $ErrorActionPreference='Stop'
      Start-Sleep 20
      $backend='REVERTIDO'
      $ErrorActionPreference='Continue'
      docker compose -f $compose logs --tail 20 web
      $ErrorActionPreference='Stop'
    }
    Pop-Location
  }
}
Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue

Write-Host '5/5 Verificando (hora de Jujuy, cada fecha contra su hora de baja)...'
$base='http://127.0.0.1:3000'
$off=[TimeSpan]::FromHours(-3)
function CutoffOf($iso){ $u=[DateTimeOffset]::Parse($iso,[System.Globalization.CultureInfo]::InvariantCulture); $l=$u.ToOffset($off); $day=$l.Date; if ($l.Hour -ge 8) { $day=$day.AddDays(1) }; New-Object System.DateTimeOffset -ArgumentList $day.AddHours(10),$off }
$s=$null
for ($i=0; $i -lt 18; $i++) { Start-Sleep 5; $s=Get-Http "$base/sitemap.xml"; if ($s -and $s.StatusCode -eq 200) { break } }
$h=Get-Http "$base/"; $l=Get-Http "$base/llms.txt"
$now=[DateTimeOffset]::UtcNow
$list=Get-Http "$api/api/v1/venues/infinity/events/"
$problems=@(); $rows=@()
if ($list -and $list.StatusCode -eq 200) {
  foreach ($m in [regex]::Matches($list.Content,'"slug":\s*"([^"]+)"[^{}]*?"startsAt":\s*"([^"]+)"')) {
    $slug=$m.Groups[1].Value; $cut=CutoffOf $m.Groups[2].Value; $past=($now -ge $cut)
    $inSm=($s -and $s.Content -match [regex]::Escape("/infinity/$slug</loc>"))
    $state=if ($past) { 'baja' } else { 'visible' }
    $rows += "$slug (baja $($cut.ToString('dd/MM HH:mm'))): $state"
    if ($past -and $inSm) { $problems += "$slug sigue en el sitemap" }
    if (-not $past -and -not $inSm) { $problems += "$slug falta en el sitemap" }
    if ($past) { $p=Get-Http "$base/infinity/$slug"; if ($p -and ($p.Content -match 'Comprar entradas' -or $p.Content -notmatch 'noindex')) { $problems += "$slug todavia ofrece compra" } }
  }
} else { $problems += 'no pude leer la lista de fechas de la API' }
$line="front / $(if($h){$h.StatusCode}) | sitemap $(if($s){$s.StatusCode}) | llms.txt $(if($l){$l.StatusCode}) | fechas: $($rows -join '; ') | back: $backend"
if ($problems.Count -eq 0 -and $h -and $h.StatusCode -eq 200 -and $s.StatusCode -eq 200 -and $l.StatusCode -eq 200 -and $backend -eq 'ok') { Write-Host "AUTOBAJA OK: $line" -ForegroundColor Green }
else { Write-Host "AUTOBAJA REVISAR: $line | problemas: $($problems -join ', ')" -ForegroundColor Yellow; $ErrorActionPreference='Continue'; docker logs --tail 30 ticketjuy-front }
Write-Host "Ahora son las $((Get-Date).ToString('HH:mm')) (PC). Backup: $bak. Publico: https://infinityproducciones.app/sitemap.xml (puede tardar hasta 1 min por el cache)."
