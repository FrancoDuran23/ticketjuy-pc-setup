# ticketjuy-pc-setup

Script para levantar una copia DEMO del backend de TicketJuy (ignaMartin22/ticketera-core) en Windows con Docker Desktop + Cloudflare quick tunnel. No contiene secretos: los genera localmente.

## setup5.ps1: Mercado Pago en modo real

Saca la demo del modo test (`MP_TEST_TOKENS=0`, `PAYMENTS_ALLOW_TEST_MODE=0`) y carga la app de Mercado Pago de la plataforma (`MP_APP_ID`, `MP_CLIENT_SECRET`, `MP_WEBHOOK_SECRET`, `MP_REDIRECT_URI`), así el dueño del boliche vincula su cuenta desde https://infinityproducciones.app/admin/cobros. Las credenciales nunca van en este repo: se pasan por parámetro, archivo local o gist secreto. `-Prueba` deja el modo prueba.
