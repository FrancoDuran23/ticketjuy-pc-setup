import type { Metadata } from "next";
import { formatNight, formatPrice, nightParts, serviceFee } from "@/lib/format";
import { availableTickets, cheapestAvailable, type Event, type Venue } from "@/lib/mock-data";
import { SITE } from "@/lib/site";

// SEO y GEO: textos para los buscadores y datos estructurados (schema.org) de Infinity y de cada fecha.
// Sólo usa datos de la API y de src/lib/site.ts: lo que no se sabe (teléfono, horarios) no se inventa.

export const absoluteUrl = (path: string) => new URL(path, SITE.url).toString();

export const eventPath = (e: Pick<Event, "venueSlug" | "slug">) =>
  `/${encodeURIComponent(e.venueSlug)}/${encodeURIComponent(e.slug)}`;

/** La fecha con la hora de Jujuy (-03:00), como la pide Google: "2026-12-06T01:00:00-03:00". */
export function jujuyIso(iso: string) {
  return `${new Date(new Date(iso).getTime() - 3 * 3600_000).toISOString().slice(0, 19)}-03:00`;
}

/** Lo que paga el comprador por una entrada: el precio más el cargo de servicio si lo paga él. */
function finalPrice(venue: Venue, base: number) {
  return venue.feeMode === "buyer" ? base + serviceFee(base, venue.buyerFeeRate) : base;
}

/** Coordenadas del link de Google Maps del boliche ("...query=-24.18,-65.27"), si las trae. */
function geoFromMaps(url?: string) {
  const m = url?.match(/query=(-?\d+(?:\.\d+)?),(-?\d+(?:\.\d+)?)/);
  return m ? { "@type": "GeoCoordinates", latitude: Number(m[1]), longitude: Number(m[2]) } : undefined;
}

/**
 * Dónde es una fecha. El panel guarda "Lugar · Dirección" en "Ingreso" (por ejemplo "Moon · Pasquini López 111, Alto La Viña");
 * si la fecha no lo trae, se usa el lugar fijo de src/lib/site.ts.
 */
export function eventPlace(event: Pick<Event, "doorsNote">) {
  const [name, ...rest] = event.doorsNote.split(" · ");
  const street = rest.join(" · ").trim();
  return name.trim() && street
    ? { name: name.trim(), street }
    : { name: SITE.place.name, street: SITE.place.street };
}

function postalAddress(street: string) {
  return {
    "@type": "PostalAddress",
    streetAddress: street,
    addressLocality: SITE.place.city,
    addressRegion: SITE.place.region,
    addressCountry: SITE.place.country,
  };
}

const sameAs = (venue: Venue) => (venue.instagram ? [`https://www.instagram.com/${venue.instagram}/`] : undefined);

/** Infinity Producciones en la portada: la organización que vende las entradas (el lugar de cada fecha va en su Event). */
export function venueJsonLd(venue: Venue) {
  return {
    "@context": "https://schema.org",
    "@type": "Organization",
    "@id": `${SITE.url}/#organizacion`,
    name: SITE.name,
    alternateName: ["Infinity", "Infinity Jujuy"],
    description: `Infinity Producciones organiza noches de boliche en ${venue.city}, Jujuy, y vende online las entradas de cada fecha, con QR en el celular.`,
    url: SITE.url,
    logo: absoluteUrl(venue.logo ?? "/brand/infinity/infinity-logo.svg"),
    image: venue.flyerBackdrop ? absoluteUrl(venue.flyerBackdrop) : undefined,
    slogan: venue.tagline,
    areaServed: { "@type": "City", name: venue.city },
    sameAs: sameAs(venue),
  };
}

/** Una fecha: Event con lugar, artistas y entradas (precio en pesos y disponibilidad). */
export function eventJsonLd(venue: Venue, event: Event) {
  const url = absoluteUrl(eventPath(event));
  const place = eventPlace(event);
  return {
    "@context": "https://schema.org",
    "@type": "Event",
    name: event.title,
    description: event.description,
    url,
    image: [event.cover ?? venue.flyerBackdrop].filter(Boolean).map((src) => absoluteUrl(src as string)),
    startDate: jujuyIso(event.startsAt),
    eventStatus: "https://schema.org/EventScheduled",
    eventAttendanceMode: "https://schema.org/OfflineEventAttendanceMode",
    typicalAgeRange: `${event.ageLimit}-`,
    inLanguage: "es-AR",
    location: {
      "@type": "Place",
      name: place.name,
      address: postalAddress(place.street),
      geo: geoFromMaps(venue.mapsUrl),
    },
    performer: event.lineup.map((name) => ({ "@type": "Person", name })),
    organizer: { "@type": "Organization", name: SITE.name, url: SITE.url },
    offers: event.ticketTypes.map((t) => ({
      "@type": "Offer",
      name: t.name,
      url,
      price: finalPrice(venue, t.price),
      priceCurrency: "ARS",
      availability: availableTickets(t) > 0 ? "https://schema.org/InStock" : "https://schema.org/SoldOut",
    })),
  };
}

/** Descripción para el buscador: qué, cuándo, quiénes y desde cuánto. */
export function eventDescription(venue: Venue, event: Event) {
  const base = cheapestAvailable(event);
  const parts = [
    `${event.title} en ${eventPlace(event).name}, ${venue.city} (${venue.name}): ${formatNight(event.startsAt)}.`,
    event.lineup.length ? `Con ${event.lineup.join(" y ")}.` : "",
    `+${event.ageLimit}.`,
    base === null ? "Entradas agotadas." : `Entradas desde ${formatPrice(finalPrice(venue, base))}, con QR en el celu.`,
  ];
  return parts.filter(Boolean).join(" ");
}

/** "sábado 5 de diciembre" para los textos de llms.txt. */
export function eventDay(iso: string) {
  const p = nightParts(iso);
  return `${p.weekday} ${p.day} de ${p.monthLong}`;
}

/** Open Graph y Twitter de una página: lo que se ve al compartir el link en WhatsApp, Instagram o X. */
export function shareMetadata(page: { title: string; description: string; path: string; image?: string; imageAlt?: string }): Metadata {
  const images = page.image ? [{ url: page.image, alt: page.imageAlt ?? page.title }] : undefined;
  return {
    alternates: { canonical: page.path },
    openGraph: {
      type: "website",
      siteName: SITE.name,
      locale: "es_AR",
      url: page.path,
      title: page.title,
      description: page.description,
      images,
    },
    twitter: { card: "summary_large_image", title: page.title, description: page.description, images: images?.map((i) => i.url) },
  };
}

export { finalPrice };
