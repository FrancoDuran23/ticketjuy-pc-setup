# SEO + GEO + event-card text shadow for the Infinity / TicketJuy demo front. No secrets. Idempotent.
# Usage: irm https://raw.githubusercontent.com/FrancoDuran23/ticketjuy-pc-setup/seo1/seo.ps1 | iex
$ErrorActionPreference='Stop'
$tag='seo1'
$root='C:\ticketjuy'; $front="$root\TicketJuy"
$raw="https://raw.githubusercontent.com/FrancoDuran23/ticketjuy-pc-setup/$tag"
$envFile="$root\ticketera-core\deploy\.env"
if (-not (Test-Path "$front\src\app")) { throw "No esta $front (hace falta el front en C:\ticketjuy\TicketJuy)" }
$files=@(
  @{f='app_globals.css'; d='src/app/globals.css'; h='8fdcf53d4b59e50f175c7af614feb12ccaef6d4b5da1f0c99848c3792cabbb3f'},
  @{f='app_infinity_components_event-ring.tsx'; d='src/app/(infinity)/_components/event-ring.tsx'; h='de9a3f1640f2bbbc169245e5f2622663d483f45658070a9c44487cabe34a6fb3'},
  @{f='app_infinity_infinity.css'; d='src/app/(infinity)/infinity.css'; h='41b004f769eb17e30fe7b1273dc70a032c763b5354a543617766e5d5708c1dfc'},
  @{f='app_infinity_page.tsx'; d='src/app/(infinity)/page.tsx'; h='96ef3b76c141242abc91b453940e86b776bbe566c6ebce9b9dc9a80fb995f4ce'},
  @{f='app_layout.tsx'; d='src/app/layout.tsx'; h='102b48c540b3f26020b073f4a989eecee7c09bb5e35ec9d04249bc6970c0fcf3'},
  @{f='app_llms.txt_route.ts'; d='src/app/llms.txt/route.ts'; h='22c4c1dbc720f0391ff21f9a0cbea4cba538c6c9346c2f73e689e583743a6e8a'},
  @{f='app_robots.ts'; d='src/app/robots.ts'; h='a5a78ef972ccd7634ace1a996d45e0d399420c3d9869a4746a38780a714f64e6'},
  @{f='app_sitemap.ts'; d='src/app/sitemap.ts'; h='3a74d64ab30b9211ddc50a6dfa28f9f5d0ebfc0bc9d77285eca444c7a0033446'},
  @{f='app_venue_event_page.tsx'; d='src/app/[venue]/[event]/page.tsx'; h='1e2573a9a8cb809c90ee79170d4c378312294ec6f50b3c0545504940fa04bd94'},
  @{f='app_venue_page.tsx'; d='src/app/[venue]/page.tsx'; h='d9439b6656b9131dc24de89750ea2f166572a71aa5ec5d96fcca7a450f30e37a'},
  @{f='components_flyer.tsx'; d='src/components/flyer.tsx'; h='0e7a23b248a15c33675ebd81e93b5128fa51e36e2395a8b18ae1178586ea8e0b'},
  @{f='components_json-ld.tsx'; d='src/components/json-ld.tsx'; h='c667b457eb7c868c4db57cc70becbdb86c83daa5736de348f3c052aa635f5b86'},
  @{f='components_ticket-stub.tsx'; d='src/components/ticket-stub.tsx'; h='d64b0af2d086311e2aba9644323bd31c76632e48a84e1b6950da82f3e970c1ad'},
  @{f='lib_format.ts'; d='src/lib/format.ts'; h='db13453ee2ad7d6efbf726ec94ae7bcd2a0c6f940ea6250807ad0259622e5475'},
  @{f='lib_seo.ts'; d='src/lib/seo.ts'; h='cca838b13cd2e5349683b478fcc5d14c0fe97290ae1f331633c92c114e2c8209'},
  @{f='lib_site.ts'; d='src/lib/site.ts'; h='8bae946e16a9159a55844e08acbb04c0387eaf8c2793bf11e56dad1380d6ccec'}
)
$stamp=Get-Date -Format 'yyyyMMdd-HHmmss'
$bak="$root\seo-backup\$stamp"
Write-Host "1/4 Backup de los originales en $bak y copia de $($files.Count) archivos..."
$tmp="$root\seo-tmp"; New-Item -ItemType Directory -Force -Path $tmp | Out-Null
foreach ($x in $files) {
  $t="$tmp\$($x.f)"
  Invoke-WebRequest "$raw/seo/files/$($x.f)" -UseBasicParsing -OutFile $t
  $h=(Get-FileHash $t -Algorithm SHA256).Hash.ToLower()
  if ($h -ne $x.h) { throw "Hash distinto en $($x.f) (descarga incompleta o tag equivocado)" }
}
foreach ($x in $files) {
  $dest="$front\" + ($x.d -replace '/','\')
  if ([System.IO.File]::Exists($dest)) {
    $b="$bak\" + ($x.d -replace '/','\')
    [void][System.IO.Directory]::CreateDirectory([System.IO.Path]::GetDirectoryName($b))
    [System.IO.File]::Copy($dest,$b,$true)
  }
  [void][System.IO.Directory]::CreateDirectory([System.IO.Path]::GetDirectoryName($dest))
  [System.IO.File]::Copy("$tmp\$($x.f)",$dest,$true)
}
Remove-Item $tmp -Recurse -Force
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
if (-not (Test-Path $df)) { Invoke-WebRequest "$raw/front.Dockerfile" -UseBasicParsing -OutFile $df }
Write-Host '2/4 docker build del front (2-5 min)...'
$ErrorActionPreference='Continue'
docker build -f $df -t ticketjuy-front --build-arg TICKETERA_API_URL=$api --build-arg TICKETERA_FRONT_KEY=$key $front
$ok=$LASTEXITCODE
$ErrorActionPreference='Stop'
if ($ok -ne 0) { throw "docker build fallo. Los originales estan en $bak (copialos de vuelta a $front y reconstruye)." }
Write-Host '3/4 Reiniciando solo el contenedor ticketjuy-front...'
$ErrorActionPreference='Continue'
docker rm -f ticketjuy-front 2>$null | Out-Null
docker run -d --name ticketjuy-front --restart unless-stopped -p 127.0.0.1:3000:3000 -e TICKETERA_API_URL=$api -e TICKETERA_FRONT_KEY=$key ticketjuy-front | Out-Null
$ErrorActionPreference='Stop'
function Get-Http($u){ try { Invoke-WebRequest $u -UseBasicParsing -TimeoutSec 60 } catch { if ($_.Exception.Response) { [pscustomobject]@{StatusCode=[int]$_.Exception.Response.StatusCode; Content=''} } else { $null } } }
Write-Host '4/4 Verificando...'
$base='http://127.0.0.1:3000'; $s=$null; $r=$null; $l=$null
for ($i=0; $i -lt 12; $i++) {
  Start-Sleep 5
  $s=Get-Http "$base/sitemap.xml"; $r=Get-Http "$base/robots.txt"; $l=Get-Http "$base/llms.txt"
  if ($s -and $s.StatusCode -eq 200 -and $r -and $r.StatusCode -eq 200 -and $l -and $l.StatusCode -eq 200) { break }
}
$urls=if ($s -and $s.Content) { ([regex]::Matches($s.Content,'<loc>')).Count } else { 0 }
$moon=if ($l -and $l.Content -match 'Moon') { 'si' } else { 'no' }
$ev=Get-Http "$base/infinity/2-aniversario-moon-white-party"
$ld=if ($ev -and $ev.Content -match 'application/ld\+json') { 'si' } else { 'no' }
$cn=if ($ev -and $ev.Content -match 'rel="canonical"') { 'si' } else { 'no' }
$line="sitemap $($s.StatusCode) ($urls urls) | robots $($r.StatusCode) | llms.txt $($l.StatusCode) (Moon: $moon) | evento: JSON-LD $ld, canonical $cn"
if ($s.StatusCode -eq 200 -and $r.StatusCode -eq 200 -and $l.StatusCode -eq 200 -and $ld -eq 'si') { Write-Host "SEO OK: $line" -ForegroundColor Green } else { Write-Host "SEO REVISAR: $line" -ForegroundColor Yellow; docker logs --tail 30 ticketjuy-front }
Write-Host "Backup: $bak. Publico: https://infinityproducciones.app/sitemap.xml (puede tardar hasta 1 min por el cache de Cloudflare)."
