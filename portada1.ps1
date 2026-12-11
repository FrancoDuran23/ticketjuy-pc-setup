# Portada: la cuenta regresiva del carrusel cambia con cada fecha, y las fechas gratis dicen "Entradas free" (sobre qrhora4). No tiene secretos.
# 1) En la portada, al deslizar entre fechas, la cuenta regresiva seguia mostrando la de la primera fecha. Ahora es la de la fecha que esta en el medio.
# 2) Las fechas con entradas gratis decian "Entradas desde $ 0" / "Comprar entradas desde $ 0". Ahora: todas gratis = "Entradas free" (y el boton de abajo
#    "Obtener entradas free"); gratis y pagas = "Entradas desde $ X" (la paga mas barata) + "Hay entradas free". Solo pagas: igual que antes.
# Solo front, sin migracion. Supone qrhora4 aplicado. Se puede correr mas de una vez.
# Hace backup de los 5 archivos, reconstruye solo el front (2-5 min; la web actual sigue andando), verifica y, si algo falla, devuelve todo como estaba.
# Usage: irm https://raw.githubusercontent.com/FrancoDuran23/ticketjuy-pc-setup/portada1/portada1.ps1 | iex
& {
$ErrorActionPreference='Stop'
$tag='portada1'
$root='C:\ticketjuy'; $front="$root\TicketJuy"; $core="$root\ticketera-core"
$raw="https://raw.githubusercontent.com/FrancoDuran23/ticketjuy-pc-setup/$tag"
$envFile="$core\deploy\.env"
# f = archivo en el repo, d = destino, h = hash esperado del archivo nuevo, b = hash del archivo de qrhora4 que se reemplaza
$ffiles=@(
  @{f='infinity_components_event-ring.tsx'; d='src/app/(infinity)/_components/event-ring.tsx'; h='e3cba47e24d63a2e4aea07ff319e1cc2600aa2c6561ac1d5444e9bfcef70b61b'; b='de9a3f1640f2bbbc169245e5f2622663d483f45658070a9c44487cabe34a6fb3'},
  @{f='infinity_page.tsx'; d='src/app/(infinity)/page.tsx'; h='09bdcdc63d3f1c3521d9e7fe758dd08940438f8592e7cf99174c071318bab045'; b='96ef3b76c141242abc91b453940e86b776bbe566c6ebce9b9dc9a80fb995f4ce'},
  @{f='venue_page.tsx'; d='src/app/[venue]/page.tsx'; h='ae6925bee500e6dd8aeaac68575783eaf264eff7bd81bb0dc7ee4ee237640a1f'; b='d9439b6656b9131dc24de89750ea2f166572a71aa5ec5d96fcca7a450f30e37a'},
  @{f='components_ticket-picker.tsx'; d='src/components/ticket-picker.tsx'; h='79e4cf425678c1346be4283e99c9f49ecb3a1ff19af1cd4d3e74e1b92ac31015'; b='913ae9339d6d6920c089f201ed522aca387e4d956a8d933b4f9d1dbef74f12bd'},
  @{f='lib_mock-data.ts'; d='src/lib/mock-data.ts'; h='bc606227140b0f01d4615f6c6f9c5d6db64af2e5c7480477caf4042f2d11fbc0'; b='1f20340f99f5543b354e6e9f89da46241fe641851e3fd1c58fedf2e8ba1d0570'}
)
function HashLf($p){ $t=[System.IO.File]::ReadAllText($p) -replace "`r`n","`n"; $sha=[System.Security.Cryptography.SHA256]::Create(); (($sha.ComputeHash([System.Text.Encoding]::UTF8.GetBytes($t)) | ForEach-Object { $_.ToString('x2') }) -join '') }
function Get-Http($u){ try { Invoke-WebRequest $u -UseBasicParsing -TimeoutSec 60 } catch { if ($_.Exception.Response) { [pscustomobject]@{StatusCode=[int]$_.Exception.Response.StatusCode; Content=''} } else { $null } } }
function EnvVal($k){ $l=Get-Content $envFile -ErrorAction SilentlyContinue | Where-Object { $_ -like "$k=*" } | Select-Object -First 1; if ($l){ ($l -split '=',2)[1] } }
function FDest($x){ "$front\" + ($x.d -replace '/','\') }
function Start-Front($api,$key){
  $ErrorActionPreference='Continue'
  docker rm -f ticketjuy-front 2>$null | Out-Null
  docker run -d --name ticketjuy-front --restart unless-stopped -p 127.0.0.1:3000:3000 -e TICKETERA_API_URL=$api -e TICKETERA_FRONT_KEY=$key ticketjuy-front | Out-Null
  $ErrorActionPreference='Stop'
}
function Wait-Front { $s=$null; for ($i=0; $i -lt 24; $i++) { Start-Sleep 5; $s=Get-Http 'http://127.0.0.1:3000/'; if ($s -and $s.StatusCode -eq 200) { break } }; $s }

$stamp=Get-Date -Format 'yyyyMMdd-HHmmss'
$bak="$root\portada1-backup\$stamp"
$tmp="$root\portada1-tmp"; New-Item -ItemType Directory -Force -Path $tmp | Out-Null
$api=$null; $key=$null
$frontBacked=@(); $frontCreated=@(); $frontTouched=$false; $problems=@()

try {
  if (-not (Test-Path "$front\src\app")) { throw "No esta $front (hace falta el front en C:\ticketjuy\TicketJuy)" }

  Write-Host '1/5 Chequeos previos (qrhora4 aplicado)...'
  $tp="$front\src\components\ticket-picker.tsx"
  if (-not (Test-Path -LiteralPath $tp)) { throw "No encuentro src\components\ticket-picker.tsx en el front. No se toco nada." }
  $curTp=HashLf $tp
  $okTp=($ffiles | Where-Object { $_.f -eq 'components_ticket-picker.tsx' })
  if ($curTp -ne $okTp.b -and $curTp -ne $okTp.h) { throw 'ticket-picker.tsx del front no es el de qrhora4 (falta qrhora4 o lo cambio otra persona?). No se toco nada: mandame esto y lo reviso.' }
  $vn="$front\src\components\valid-until-notice.tsx"
  if (-not (Test-Path -LiteralPath $vn)) { throw 'Falta aplicar qrhora3/qrhora4 antes (no existe valid-until-notice.tsx). No se toco nada.' }

  Write-Host "2/5 Descargando y verificando $($ffiles.Count) archivos..."
  foreach ($x in $ffiles) {
    $t="$tmp\$($x.f)"
    Invoke-WebRequest "$raw/portada1/files/$($x.f)" -UseBasicParsing -OutFile $t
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

  Write-Host "3/5 Front: backup de los originales en $bak y copia de los archivos..."
  New-Item -ItemType Directory -Force -Path $bak | Out-Null
  $frontTouched=$true
  foreach ($x in $ffiles) {
    $dest=FDest $x
    if ([System.IO.File]::Exists($dest)) {
      $cur=HashLf $dest
      if ($cur -eq $x.h) { continue }   # ya estaba aplicado
      if ($x.b -and $cur -ne $x.b) { Write-Host "AVISO: $($x.d) no es el original que esperaba (se respalda y se reemplaza igual)." -ForegroundColor Yellow }
      $b="$bak\front\" + ($x.d -replace '/','\')
      [void][System.IO.Directory]::CreateDirectory([System.IO.Path]::GetDirectoryName($b))
      [System.IO.File]::Copy($dest,$b,$true)
      $frontBacked += $x
    } else { $frontCreated += $x }
    [void][System.IO.Directory]::CreateDirectory([System.IO.Path]::GetDirectoryName($dest))
    [System.IO.File]::Copy("$tmp\$($x.f)",$dest,$true)
  }

  Write-Host '4/5 docker build del front (2-5 min; mientras tanto la web actual sigue andando)...'
  $ErrorActionPreference='Continue'
  docker build -f $df -t ticketjuy-front --build-arg TICKETERA_API_URL=$api --build-arg TICKETERA_FRONT_KEY=$key $front
  $ok=$LASTEXITCODE
  $ErrorActionPreference='Stop'
  if ($ok -ne 0) { throw 'docker build del front fallo' }
  Write-Host 'Reiniciando solo el contenedor ticketjuy-front...'
  Start-Front $api $key

  Write-Host '5/5 Verificando...'
  $base='http://127.0.0.1:3000'
  $h=Wait-Front
  $adm=Get-Http "$base/admin/eventos/nuevo"
  $lst=Get-Http "$api/api/v1/venues/infinity/events/"
  if (-not ($h -and $h.StatusCode -eq 200)) { $problems += "front / respondio $(if($h){$h.StatusCode}else{'nada'})" }
  if (-not ($lst -and $lst.StatusCode -eq 200)) { $problems += "API de fechas respondio $(if($lst){$lst.StatusCode}else{'nada'})" }
  foreach ($x in $ffiles) { if ((HashLf (FDest $x)) -ne $x.h) { $problems += "$($x.d) no quedo con el contenido nuevo" } }
  $ErrorActionPreference='Continue'
  $g1=((docker exec ticketjuy-front sh -c "grep -rl 'Obtener entradas free' .next/static .next/server 2>/dev/null | head -1") | Out-String).Trim()
  $g2=((docker exec ticketjuy-front sh -c "grep -rl 'hasta (hora)' .next/static 2>/dev/null | head -1") | Out-String).Trim()
  $ErrorActionPreference='Stop'
  if ($g1 -notmatch '\.next') { $problems += 'el build del front no tiene los textos nuevos de entradas free' }
  if ($g2 -notmatch '\.next') { $problems += 'el build del front perdio el campo "Valida hasta"' }
  $line="front / $(if($h){$h.StatusCode}else{'sin respuesta'}) | admin/eventos/nuevo $(if($adm){$adm.StatusCode}) | api $(if($lst){$lst.StatusCode}) | backup: $bak"
  if ($problems.Count -gt 0) { throw ($problems -join '; ') }
  Write-Host "PORTADA1 OK: $line" -ForegroundColor Green
  Write-Host 'Proba en el celu: en la portada desliza entre fechas y mira que la cuenta regresiva cambie con cada una; una fecha gratis tiene que decir "Entradas free".'
} catch {
  $why=$_.Exception.Message
  Write-Host "Fallo: $why" -ForegroundColor Yellow
  $rb=@()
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
  Write-Host "PORTADA1 FAIL: $why | $($rb -join ' | ') | backup: $bak" -ForegroundColor Red
  $ErrorActionPreference='Continue'; docker logs --tail 30 ticketjuy-front 2>&1 | Select-Object -Last 30
} finally {
  Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
}
}
