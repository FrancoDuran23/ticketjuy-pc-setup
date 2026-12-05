import { Suspense, type CSSProperties, type ReactNode } from "react";
import Image from "next/image";
import type { Metadata } from "next";
import { notFound } from "next/navigation";
import { TicketPicker } from "@/components/ticket-picker";
import { eventParams, getEventCatalog } from "@/lib/catalog";
import { JsonLd } from "@/components/json-ld";
import { nightParts, titleSizeCqi } from "@/lib/format";
import { eventDescription, eventJsonLd, eventPath, eventPlace, absoluteUrl, shareMetadata } from "@/lib/seo";
// Las variables y estilos de la marca (afiche, franja y entradas) viven acá.
import "@/app/(infinity)/infinity.css";

export function generateStaticParams() {
  return eventParams();
}

export async function generateMetadata({
  params,
}: PageProps<"/[venue]/[event]">): Promise<Metadata> {
  const { venue: venueSlug, event: eventSlug } = await params;
  const catalog = await getEventCatalog(venueSlug, eventSlug);
  // Con la fecha inexistente, 404 de verdad (y no una página con 200) para que Google no la indexe.
  if (!catalog) notFound();
  const { venue, event } = catalog;
  // "Entradas {fecha} · Infinity Jujuy": lo que la gente busca. El flyer de la fecha es la imagen al compartir.
  const title = `Entradas ${event.title} · ${venue.name} Jujuy`;
  const description = eventDescription(venue, event);
  const image = event.cover ?? venue.flyerBackdrop;
  return {
    title: { absolute: title },
    description,
    ...shareMetadata({
      title,
      description,
      path: eventPath(event),
      image: image && absoluteUrl(image),
      imageAlt: `Flyer de ${event.title}`,
    }),
  };
}

export default function EventPage({ params }: PageProps<"/[venue]/[event]">) {
  return (
    // .infinity trae las variables de la marca; el fondo lo sigue poniendo el body.
    <div className="infinity bg-transparent!">
      {/* Todo en una pantalla: los datos de la fecha, las entradas y listo. */}
      <main className="ev-grilla mx-auto w-full max-w-5xl px-4 pb-6 pt-8 sm:px-6 sm:pt-12 lg:pb-4 lg:pt-8">
        {/*
          Lo que depende de la fecha (que sale de la URL) va dentro de Suspense: al
          navegar desde otra página, la grilla y el esqueleto aparecen al instante y
          los datos entran apenas se resuelven los params.
        */}
        <Suspense fallback={<EventSkeleton />}>
          <EventContent params={params} />
        </Suspense>
      </main>
    </div>
  );
}

async function EventContent({ params }: { params: PageProps<"/[venue]/[event]">["params"] }) {
  const { venue: venueSlug, event: eventSlug } = await params;
  const catalog = await getEventCatalog(venueSlug, eventSlug);
  if (!catalog) notFound();
  const { venue, event } = catalog;
  const d = nightParts(event.startsAt);
  const tone = eventTone(event.slug);
  // El flyer de la fecha si lo subieron; si no, la foto del boliche (teñida con el color de la noche).
  const poster = event.cover ?? venue.flyerBackdrop;
  // "Lugar · Dirección" se carga en "Ingreso" desde el panel: el lugar va en "Lugar" y la dirección en "Ingreso".
  const place = event.doorsNote.includes(" · ") ? eventPlace(event) : null;

  return (
    <div className="contents" style={{ "--tono": tone } as CSSProperties}>
      <JsonLd data={eventJsonLd(venue, event)} />
      {/* El afiche de la fecha: la foto de la pista teñida con el color de la noche, y el título encima. */}
      <header
        className="ev-afiche @container entra relative isolate flex flex-col justify-end overflow-hidden rounded-[1.75rem] [grid-area:afiche]"
        // Con flyer propio de la fecha no se tiñe (ver infinity.css).
        data-flyer={event.cover ? "" : undefined}
      >
        {poster && (
          // En su propia capa: Image con fill necesita un padre posicionado y el afiche es sticky en la compu.
          <div className="absolute inset-0 -z-30">
            <Image
              src={poster}
              alt={`Flyer de ${event.title}`}
              fill
              priority
              sizes="(min-width: 1024px) 40vw, 100vw"
              className="object-cover"
            />
          </div>
        )}
        <div className="ev-afiche-tinte absolute inset-0 -z-20" aria-hidden />
        <div className="inf-grano -z-10" aria-hidden />
        <div className="texto-sobre-flyer p-5 sm:p-7">
          <p className="inf-titulo text-xs uppercase tracking-[0.2em] text-white/70">
            {d.weekday} {d.day} {d.monthLong}
          </p>
          <h1
            className="inf-titulo mt-2 uppercase leading-[0.92] text-balance [overflow-wrap:anywhere]"
            // Los títulos largos bajan a 2 o 3 líneas: el tamaño se ajusta a la palabra más larga.
            style={{ fontSize: `min(3.6rem, ${titleSizeCqi(event.title, 12.5, 86)}cqi)` }}
          >
            {event.title}
          </h1>
          <p className="mt-3 text-white/80 sm:text-lg">{event.lineup.join(" · ")}</p>
          {/* En la compu la descripción va en el afiche, así la columna de la compra entra en la pantalla. */}
          <p className="mt-3 max-w-[30rem] text-sm text-white/65 text-pretty max-lg:hidden">{event.description}</p>
        </div>
      </header>

      <div className="flex flex-col gap-5 [grid-area:compra] lg:gap-4">
        {/* Los datos como el talón de una entrada impresa: una franja, sin íconos. */}
        <dl className="ev-franja entra" style={{ "--d": "120ms" } as CSSProperties}>
          <Dato label="Abre">
            {d.day} {d.month} · {d.time}
          </Dato>
          <Dato label="Lugar">
            {venue.mapsUrl ? (
              <a href={venue.mapsUrl} target="_blank" rel="noreferrer" className="underline decoration-white/30 underline-offset-4 hover:decoration-[var(--tono)]">
                {place?.name ?? venue.name}
              </a>
            ) : (
              (place?.name ?? venue.name)
            )}
          </Dato>
          <Dato label="Edad">+{event.ageLimit} · con DNI</Dato>
          <Dato label="Ingreso">{place?.street ?? event.doorsNote}</Dato>
          {event.dressCode && <Dato label="Vestimenta">{event.dressCode}</Dato>}
        </dl>

        <section aria-labelledby="entradas">
          <h2 id="entradas" className="inf-titulo scroll-mt-24 text-xl sm:text-2xl">
            Entradas
          </h2>
          <TicketPicker venue={venue} event={event} />
        </section>

        <p className="max-w-[34rem] text-sm text-white/60 text-pretty lg:hidden">{event.description}</p>
      </div>
    </div>
  );
}

/** El color de cada noche, siempre el mismo para la misma fecha: celeste, magenta o violeta. */
function eventTone(slug: string) {
  const tones = ["#ee10b8", "#17b8f1", "#8b5cf6"];
  let h = 0;
  for (const ch of slug) h = (h * 31 + ch.charCodeAt(0)) >>> 0;
  return tones[h % tones.length];
}

/** Mientras llegan los datos: la misma grilla, con bloques en el lugar de cada cosa. */
function EventSkeleton() {
  const bloque = "animate-pulse rounded-xl bg-white/[0.06]";
  return (
    <>
      <div className={`${bloque} rounded-[1.75rem] [grid-area:afiche]`} aria-hidden />
      <section className="flex flex-col gap-5 [grid-area:compra]" aria-busy="true" aria-label="Cargando entradas">
        <div className={`${bloque} h-16`} />
        <h2 className="inf-titulo text-xl sm:text-2xl">Entradas</h2>
        <div className="flex flex-col gap-2">
          <div className={`${bloque} h-16`} />
          <div className={`${bloque} h-16`} />
        </div>
      </section>
    </>
  );
}

function Dato({ label, children }: { label: string; children: ReactNode }) {
  return (
    <div className="min-w-0">
      <dt className="text-[0.62rem] font-semibold uppercase tracking-[0.14em] text-white/45">{label}</dt>
      <dd className="inf-titulo mt-1 text-[0.9rem] uppercase leading-snug text-pretty">{children}</dd>
    </div>
  );
}
