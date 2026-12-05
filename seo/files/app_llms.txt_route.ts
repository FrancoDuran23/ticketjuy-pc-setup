import { connection } from "next/server";
import { getVenueCatalog, HOME_VENUE } from "@/lib/catalog";
import { formatPrice, nightParts } from "@/lib/format";
import { cheapestAvailable } from "@/lib/mock-data";
import { absoluteUrl, eventDay, eventPath, eventPlace, finalPrice, jujuyIso } from "@/lib/seo";
import { SITE } from "@/lib/site";

// Resumen del sitio en texto plano para buscadores con IA (llms.txt): qué es Infinity, cómo se compran
// las entradas y las próximas fechas. Se arma con el catálogo, así que siempre está al día.
export async function GET() {
  await connection();
  const catalog = await getVenueCatalog(HOME_VENUE);
  const venue = catalog?.venue;
  const events = [...(catalog?.events ?? [])].sort((a, b) => a.startsAt.localeCompare(b.startsAt));

  const fechas = events.length
    ? events.map((e) => {
        const base = cheapestAvailable(e);
        const precio = base === null || !venue ? "agotada" : `entradas desde ${formatPrice(finalPrice(venue, base))}`;
        const lineup = e.lineup.length ? `, con ${e.lineup.join(" y ")}` : "";
        return `- [${e.title}](${absoluteUrl(eventPath(e))}): noche del ${eventDay(e.startsAt)} (abre el ${jujuyIso(e.startsAt).slice(0, 10)} a las ${nightParts(e.startsAt).time} h, hora de Argentina), en ${eventPlace(e).name}, ${eventPlace(e).street}, ${venue?.city ?? "San Salvador de Jujuy"}${lineup}. +${e.ageLimit}, ${precio}.`;
      })
    : ["- Por ahora no hay fechas a la venta."];

  const body = [
    `# ${SITE.name}`,
    "",
    `> Infinity Producciones organiza noches de boliche en ${venue?.city ?? "San Salvador de Jujuy"}, Jujuy, Argentina. Acá se compran online las entradas de cada fecha (pago en pesos argentinos) y se entra con el código QR desde el celular.`,
    "",
    "## Datos",
    ...(venue?.instagram ? [`- Instagram: https://www.instagram.com/${venue.instagram}/`] : []),
    `- Sitio oficial: ${SITE.url}`,
    "",
    "## Próximas fechas",
    ...fechas,
    "",
    "## Cómo comprar entradas",
    `1. Entrá a ${SITE.url} y elegí la fecha.`,
    "2. Elegí el tipo de entrada y la cantidad, y completá tus datos.",
    "3. Pagá online. Las entradas llegan con un código QR, que se muestra desde el celular en la puerta.",
    "4. Hay que llevar el DNI. Cada fecha tiene su edad mínima (indicada en su página).",
    "",
    "## Enlaces",
    `- [Portada y próximas fechas](${SITE.url}/)`,
    `- [Sitemap](${SITE.url}/sitemap.xml)`,
    "",
  ];

  return new Response(body.join("\n"), {
    headers: {
      "Content-Type": "text/plain; charset=utf-8",
      "Cache-Control": "public, max-age=0, s-maxage=300, stale-while-revalidate=3600",
    },
  });
}
