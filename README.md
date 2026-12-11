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

## qrhora2.ps1: arreglo de la caída al tipear la fecha del evento

Arreglo urgente solo de front (sobre `qrhora1`). Al escribir la fecha a mano en "Nuevo evento", el navegador pasa por años intermedios (0002, 0020, 0202...); el panel armaba un ISO inválido para la vista previa "Se muestra como" y `Intl` tiraba `Invalid time value`, lo que rompía toda la página ("This page couldn't load"). Pasaba con o sin "Válida hasta" (ya existía antes de `qrhora1`). Ahora una fecha incompleta o fuera de 2000-2100 no muestra vista previa ni aviso (nunca tira) y al guardar dice "Fecha no válida. Revisá el año.". Hace backup de los 4 archivos, reconstruye el front, verifica y revierte si algo falla. Imprime `QRHORA2 OK: ...` o `QRHORA2 FAIL: ...`. No contiene secretos. Prueba en `qrhora2/tests/`.

```powershell
irm https://raw.githubusercontent.com/FrancoDuran23/ticketjuy-pc-setup/qrhora2/qrhora2.ps1 | iex
```

## qrhora3.ps1: el comprador ve hasta qué hora vale su entrada

Sobre `qrhora1`. Las tandas con "Válida hasta" muestran al comprador la hora **y el día** ("Válida hasta las 02:00 del sáb 12/12", ya resuelto con la regla de la noche): en la lista de entradas, en el resumen del checkout (cartel "Ojo con el horario", visible también en el celu), en la página del pedido (reserva y entradas emitidas, gratis o pagas) y en cada entrada con QR. Los items del pedido de la API traen `validUntil`, y el mail de entradas (gratis y pago) lleva un cartel destacado. Sin límite no se muestra nada. No hay PDF ni Wallet (el botón de Wallet de la demo es un cartel de "próximamente"). Hace backup de los archivos del back y del front, reconstruye `web` y el front, verifica y revierte si algo falla; no toca la base. Imprime `QRHORA3 OK: ...` o `QRHORA3 FAIL: ...`. No contiene secretos. Pruebas en `qrhora3/tests/`.

```powershell
irm https://raw.githubusercontent.com/FrancoDuran23/ticketjuy-pc-setup/qrhora3/qrhora3.ps1 | iex
```

## qrhora4.ps1: el cartel "Válida hasta" en un renglón propio

Sobre `qrhora3`, solo front. En la lista de entradas de la fecha el cartel "Válida hasta las 02:00 del sáb 12/12" estaba apretado al lado de los botones − 0 + y se partía en dos renglones. Ahora va en un renglón propio de lado a lado, debajo del nombre, el precio y los botones, como un cartelito con fondo suave. También evita que "del sáb 12/12" se corte en el resumen del pedido y en el cartel del QR. No cambia textos ni fechas. Hace backup de los 3 archivos, reconstruye el front, verifica (front `/` 200, hashes, marcador `vu-pill` en el build) y revierte si algo falla. Imprime `QRHORA4 OK: ...` o `QRHORA4 FAIL: ...`. No contiene secretos.

```powershell
irm https://raw.githubusercontent.com/FrancoDuran23/ticketjuy-pc-setup/qrhora4/qrhora4.ps1 | iex
```

## portada1.ps1: la cuenta regresiva sigue a cada fecha y las gratis dicen "Entradas free"

Sobre `qrhora4`, solo front. En la portada, al deslizar entre fechas, la cuenta regresiva quedaba fija en la primera fecha; ahora muestra la de la fecha que está en el medio y cambia al deslizar. Las fechas con todas las entradas gratis decían "Entradas desde $ 0" / "Comprar entradas · desde $ 0": ahora dicen "Entradas free" en la tarjeta del carrusel (y en la lista de fechas de otros venues), y el botón de abajo de la fecha dice "Obtener entradas free" con "Entradas free" debajo. Si la fecha tiene entradas gratis y pagas, muestra "Entradas desde $ X" (la paga más barata) y "Hay entradas free". Comprueba que `ticket-picker.tsx` sea el de qrhora4, hace backup de los 5 archivos, reconstruye el front, verifica (front `/` 200, API 200, hashes, marcador `Obtener entradas free` en el build) y revierte si algo falla. Imprime `PORTADA1 OK: ...` o `PORTADA1 FAIL: ...`. No contiene secretos.

```powershell
irm https://raw.githubusercontent.com/FrancoDuran23/ticketjuy-pc-setup/portada1/portada1.ps1 | iex
```
