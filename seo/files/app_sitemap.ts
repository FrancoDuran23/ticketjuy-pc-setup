import type { MetadataRoute } from "next";
import { connection } from "next/server";
import { getVenueCatalog, HOME_VENUE } from "@/lib/catalog";
import { absoluteUrl, eventPath } from "@/lib/seo";

// La portada y cada fecha a la venta. Las fechas salen del catálogo (cacheado un minuto), así que
// una fecha nueva aparece sola. Se arma con cada pedido: el build no depende de que el back responda.
export default async function sitemap(): Promise<MetadataRoute.Sitemap> {
  await connection();
  const catalog = await getVenueCatalog(HOME_VENUE);
  const events = catalog?.events ?? [];
  return [
    { url: absoluteUrl("/"), changeFrequency: "daily", priority: 1 },
    ...events.map((e) => ({
      url: absoluteUrl(eventPath(e)),
      changeFrequency: "daily" as const,
      priority: 0.9,
    })),
  ];
}
