// Baja automática de las fechas: cada fecha sale de la web a las 10:00 (hora de Jujuy) de la mañana
// siguiente a su noche, y desde ese momento no se vende más. Solo mira la web: en el admin las fechas
// pasadas siguen completas, con sus ventas.
//
// Convención de la noche (la misma que format.ts): una fecha que arranca antes de las 08:00 es de la noche
// anterior ("la noche del viernes" abre el sábado a la 01:00). La baja es a las 10:00 del primer día
// calendario DESPUÉS de esa noche. Ejemplos (hora de Jujuy):
//   abre sáb 01:00  -> noche del viernes -> baja sáb 10:00
//   abre vie 22:00  -> noche del viernes -> baja sáb 10:00
const TZ = "America/Argentina/Jujuy";

/** Hora local a la que se baja la fecha. */
export const CUTOFF_HOUR = 10;
/** Antes de esta hora local, la fecha pertenece a la noche anterior. */
export const NIGHT_EDGE_HOUR = 8;

const parts = new Intl.DateTimeFormat("en-CA", {
  timeZone: TZ,
  year: "numeric",
  month: "2-digit",
  day: "2-digit",
  hour: "2-digit",
  minute: "2-digit",
  second: "2-digit",
  hourCycle: "h23",
});

function localParts(utcMs: number) {
  const p = Object.fromEntries(parts.formatToParts(new Date(utcMs)).map((x) => [x.type, Number(x.value)]));
  return { y: p.year, m: p.month, d: p.day, h: p.hour, min: p.minute, s: p.second };
}

/** Diferencia (ms) entre la hora local de Jujuy y UTC en ese instante. */
function offsetMs(utcMs: number) {
  const l = localParts(utcMs);
  return Date.UTC(l.y, l.m - 1, l.d, l.h, l.min, l.s) - Math.floor(utcMs / 1000) * 1000;
}

/** Instante UTC (ms) de una hora local de Jujuy. El día puede pasarse del mes: Date.UTC lo normaliza. */
function localToUtcMs(y: number, m: number, d: number, h: number) {
  const wall = Date.UTC(y, m - 1, d, h);
  let utc = wall - offsetMs(wall);
  utc = wall - offsetMs(utc); // segunda vuelta, por si el desfase cambia entre ambos instantes
  return utc;
}

/** Instante (ms UTC) en que la fecha sale de la web. NaN si startsAt no es una fecha válida. */
export function eventCutoffMs(startsAt: string): number {
  const t = Date.parse(startsAt);
  if (Number.isNaN(t)) return NaN;
  const l = localParts(t);
  const daysAfterNight = l.h < NIGHT_EDGE_HOUR ? 0 : 1;
  return localToUtcMs(l.y, l.m, l.d + daysAfterNight, CUTOFF_HOUR);
}

/** true si la fecha ya pasó su hora de baja. Una fecha sin hora válida no se oculta. */
export function isPastCutoff(startsAt: string, nowMs: number = Date.now()): boolean {
  const cutoff = eventCutoffMs(startsAt);
  return !Number.isNaN(cutoff) && nowMs >= cutoff;
}
