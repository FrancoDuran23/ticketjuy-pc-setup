# ticketjuy-pc-setup

Script para levantar una copia DEMO del backend de TicketJuy (ignaMartin22/ticketera-core) en Windows con Docker Desktop + Cloudflare quick tunnel. No contiene secretos: los genera localmente.

## setup5.ps1: Mercado Pago en modo real

Saca la demo del modo test (`MP_TEST_TOKENS=0`, `PAYMENTS_ALLOW_TEST_MODE=0`) y carga la app de Mercado Pago de la plataforma (`MP_APP_ID`, `MP_CLIENT_SECRET`, `MP_WEBHOOK_SECRET`, `MP_REDIRECT_URI`), así el dueño del boliche vincula su cuenta desde https://infinityproducciones.app/admin/cobros. Las credenciales nunca van en este repo: se pasan por parámetro, archivo local o gist secreto. `-Prueba` deja el modo prueba.

## seo.ps1: SEO + GEO + sombra de texto en las cards del front

Sube al front de la demo (`C:\ticketjuy\TicketJuy`) los cambios de SEO/GEO (metadata por página, canonical, Open Graph, `robots.txt`, `sitemap.xml`, `/llms.txt`, datos estructurados) y la sombra difuminada del texto de las cards. Hace backup de los originales en `C:\ticketjuy\seo-backup\<fecha>`, verifica el hash de cada archivo, reconstruye solo el contenedor `ticketjuy-front` y imprime una línea `SEO OK: ...`. No contiene secretos.

```powershell
irm https://raw.githubusercontent.com/FrancoDuran23/ticketjuy-pc-setup/seo1/seo.ps1 | iex
```
