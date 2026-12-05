import Image from "next/image";
import { useId, ViewTransition } from "react";
import { titleSizeCqi } from "@/lib/format";
import type { Event } from "@/lib/mock-data";

/**
 * El flyer de la fecha si lo subieron; si no, la foto del boliche teñida con su
 * neón. Encima, el título como afiche.
 */
export function Flyer({
  event,
  backdrop,
  size = "lg",
  className = "",
  priority = false,
}: {
  event: Event;
  /** Foto de fondo, normalmente la del boliche. */
  backdrop?: string;
  size?: "sm" | "lg";
  className?: string;
  priority?: boolean;
}) {
  const grano = useId();
  const photo = event.cover ?? backdrop;
  // Mismo nombre en la lista y en el evento: el flyer "viaja" al navegar.
  return (
    <ViewTransition name={`flyer-${event.venueSlug}-${event.slug}`} share="flyer-vuela" default="none">
    <div
      className={`relative isolate flex flex-col justify-end overflow-hidden bg-noche-2 ${size === "lg" ? "@container" : ""} ${className}`}
      role="img"
      aria-label={`Flyer de ${event.title}`}
    >
      {photo && (
        <Image
          src={photo}
          alt=""
          fill
          priority={priority}
          sizes={size === "lg" ? "(min-width: 1024px) 480px, 100vw" : "96px"}
          className={`-z-20 object-cover ${event.cover ? "" : "opacity-80 contrast-110"}`}
        />
      )}
      {/* Teñido celeste a magenta, como el video de la portada. El flyer propio va a color. */}
      {!event.cover && <div className="tinte absolute inset-0 -z-10" aria-hidden />}
      {/* Grano */}
      <svg className="absolute inset-0 -z-10 size-full opacity-[0.12] mix-blend-overlay" aria-hidden>
        <filter id={grano}>
          <feTurbulence type="fractalNoise" baseFrequency="0.9" numOctaves="2" stitchTiles="stitch" />
        </filter>
        <rect width="100%" height="100%" filter={`url(#${grano})`} />
      </svg>
      <div className="absolute inset-x-0 bottom-0 -z-10 h-3/4 bg-gradient-to-t from-noche via-noche/70 to-transparent" aria-hidden />
      <div className={`texto-sobre-flyer ${size === "lg" ? "p-4 sm:p-6" : "p-4"}`}>
        <p
          className={`display uppercase text-white text-balance [overflow-wrap:anywhere] ${size === "lg" ? "" : "text-xl"}`}
          // Los títulos largos bajan a 2 o 3 líneas en vez de cortarse.
          style={size === "lg" ? { fontSize: `${titleSizeCqi(event.title, 11, 86)}cqi` } : undefined}
        >
          {event.title}
        </p>
        <p
          className={`mt-3 font-medium text-white/85 ${
            size === "lg" ? "text-base" : "text-sm"
          }`}
        >
          {event.lineup.join(", ")}
        </p>
      </div>
    </div>
    </ViewTransition>
  );
}
