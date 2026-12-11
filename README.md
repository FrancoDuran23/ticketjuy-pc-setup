# ticketjuy-pc-setup

Script para levantar una copia DEMO del backend de TicketJuy (ignaMartin22/ticketera-core) en Windows con Docker Desktop + Cloudflare quick tunnel. No contiene secretos: los genera localmente.

## setup5.ps1: Mercado Pago en modo real

Saca la demo del modo test (`MP_TEST_TOKENS=0`, `PAYMENTS_ALLOW_TEST_MODE=0`) y carga la app de Mercado Pago de la plataforma (`MP_APP_ID`, `MP_CLIENT_SECRET`, `MP_WEBHOOK_SECRET`, `MP_REDIRECT_URI`), así el dueño del boliche vincula su cuenta desde https://infinityproducciones.app/admin/cobros. Las credenciales nunca van en este repo: se pasan por parámetro, archivo local o gist secreto. `-Prueba` deja el modo prueba.

## seo.ps1: SEO + GEO + sombra de texto en las cards del front

Sube al front de la demo (`C:\ticketjuy\TicketJuy`) los cambios de SEO/GEO (metadata por página, canonical, Open Graph, `robots.txt`, `sitemap.xml`, `/llms.txt`, datos estructurados) y la sombra difuminada del texto de las cards. Hace backup de los originales en `C:\ticketjuy\seo-backup\<fecha>`, verifica el hash de cada archivo, reconstruye solo el contenedor `ticketjuy-front` y imprime una línea `SEO OK: ...`. No contiene secretos.

```powershell
irm https://raw.githubusercontent.com/FrancoDuran23/ticketjuy-pc-setup/seo1/seo.ps1 | iex
```

## qrhora.ps1: "Válida hasta" por tanda (hora límite del QR)

Cada tanda puede tener una hora opcional hasta la que vale su QR en la puerta (pensado para entradas gratis; vacío = sin límite). Las fiestas cruzan la medianoche: en la noche del viernes, 02:00 es el sábado 02:00 y 23:30 es el viernes 23:30 (antes de las 08:00 cuenta como el día siguiente a la noche; misma regla que `autobaja`). Supone `gratis.ps1` ya aplicado. Hace backup de la base (`pg_dump`) y de los archivos, aplica la migración `0023` (columna nullable `valid_until_time`), reconstruye back y front, verifica y revierte el código si algo falla (la columna queda: es inofensiva). Imprime `QRHORA OK: ...` o `QRHORA FAIL: ...`. No contiene secretos. Las pruebas están en `qrhora/tests/`.

```powershell
irm https://raw.githubusercontent.com/FrancoDuran23/ticketjuy-pc-setup/qrhora1/qrhora.ps1 | iex
```
