const TZ = "America/Argentina/Jujuy";

const ars = new Intl.NumberFormat("es-AR", {
  style: "currency",
  currency: "ARS",
  maximumFractionDigits: 0,
});

export function formatPrice(amount: number) {
  return ars.format(amount);
}

function part(iso: string, opts: Intl.DateTimeFormatOptions) {
  return new Intl.DateTimeFormat("es-AR", { timeZone: TZ, ...opts })
    .format(new Date(iso))
    .replace(/\./g, "");
}

/**
 * Los eventos que arrancan de madrugada se muestran por la noche anterior
 * ("la noche del viernes"), que es como lo piensa la gente.
 */
function nightIso(iso: string) {
  const hour = Number(part(iso, { hour: "2-digit", hour12: false }));
  return hour < 8
    ? new Date(new Date(iso).getTime() - 8 * 3600_000).toISOString()
    : iso;
}

/** Partes de la fecha para los bloques de fecha. */
export function nightParts(iso: string) {
  const night = nightIso(iso);
  return {
    day: part(night, { day: "numeric" }),
    month: part(night, { month: "short" }),
    monthLong: part(night, { month: "long" }),
    weekday: part(night, { weekday: "long" }),
    time: part(iso, { hour: "2-digit", minute: "2-digit", hour12: false }),
  };
}

/** "viernes 20 de noviembre, desde las 00:30" */
export function formatNight(iso: string) {
  const p = nightParts(iso);
  return `${p.weekday} ${p.day} de ${p.monthLong}, desde las ${p.time}`;
}

/** Cargo de servicio redondeado a pesos enteros. */
export function serviceFee(price: number, rate: number) {
  return Math.round(price * rate);
}

/**
 * Tamaño (en cqi, el ancho de la tarjeta) para que la palabra más larga del título entre en una línea.
 * Con eso los títulos largos ("2° Aniversario Moon · White Party") bajan a 2 o 3 líneas en vez de cortarse.
 * Una letra de la tipografía de títulos (pesada y ancha, en mayúsculas) mide ~0,76 em.
 */
export function titleSizeCqi(title: string, max: number, usable = 84) {
  const longest = Math.max(...title.split(/\s+/).map((w) => w.length), 1);
  return Math.min(max, +(usable / (longest * 0.76)).toFixed(2));
}

const validUntilFmt = new Intl.DateTimeFormat("es-AR", {
  timeZone: TZ,
  weekday: "short",
  day: "2-digit",
  month: "2-digit",
  hour: "2-digit",
  minute: "2-digit",
  hour12: false,
});

/**
 * Hasta qué hora vale una entrada, para mostrarle al comprador: "las 02:00 del sáb 12/12" (hora de Jujuy).
 * `iso` es el instante ya resuelto por la API (respeta la noche: 02:00 de la noche del viernes es el sábado).
 * null si no hay límite o el valor no es una fecha; nunca tira.
 */
export function formatValidUntil(iso: string | null | undefined): string | null {
  if (!iso) return null;
  const date = new Date(iso);
  if (Number.isNaN(date.getTime())) return null;
  const p: Record<string, string> = {};
  for (const part of validUntilFmt.formatToParts(date)) p[part.type] = part.value.replace(/\./g, "");
  const hour = p.hour === "24" ? "00" : p.hour;
  return `las ${hour}:${p.minute} del ${p.weekday} ${p.day}/${p.month}`;
}
