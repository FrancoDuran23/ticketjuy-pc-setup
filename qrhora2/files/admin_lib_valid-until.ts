/**
 * "Válida hasta" de una tanda: hora (Jujuy) hasta la que vale el QR en la puerta.
 *
 * Las fiestas cruzan la medianoche: si la fecha es la noche del viernes y se pone 02:00, es el sábado a las 02:00.
 * Misma regla que el back (catalog/night.py) y que `fromNightInputs` (dates.ts):
 * una hora antes de las 08:00 cae el día siguiente a la noche; de las 08:00 en adelante, el mismo día.
 */

import { parseNightDate, safeNightIso } from "./dates";

/** Antes de esta hora, una hora del día pertenece a la madrugada que sigue a la noche. */
const NIGHT_CUTOFF_HOUR = 8;
const HHMM = /^([01]\d|2[0-3]):([0-5]\d)$/;
const DAYS = ["dom", "lun", "mar", "mié", "jue", "vie", "sáb"];

const pad = (n: number) => String(n).padStart(2, "0");

export const isHHMM = (value: string) => HHMM.test(value.trim());

export type ResolvedValidUntil = {
  /** "2026-12-12T02:00:00-03:00" */
  iso: string;
  /** "sáb 12/12 02:00" */
  label: string;
  /** El límite cae antes de que abra la fecha: las entradas vencerían antes de empezar. */
  beforeStart: boolean;
};

/**
 * `nightDate` es la fecha de la noche ("2026-12-11"), `startTime` la hora de inicio del formulario y `hhmm` el límite.
 * null si la fecha o la hora todavía no están completas o no son válidas.
 */
export function resolveValidUntil(nightDate: string, startTime: string, hhmm: string): ResolvedValidUntil | null {
  // Se usa al renderizar el formulario mientras se tipea: nunca tiene que tirar.
  try {
    const match = HHMM.exec(hhmm.trim());
    const date = parseNightDate(nightDate);
    if (!match || !date || !/^\d{2}:\d{2}$/.test(startTime)) return null;
    const hour = Number(match[1]);
    const day = new Date(0);
    day.setUTCFullYear(date.y, date.m - 1, date.d);
    if (hour < NIGHT_CUTOFF_HOUR) day.setUTCDate(day.getUTCDate() + 1);
    const iso = `${String(day.getUTCFullYear()).padStart(4, "0")}-${pad(day.getUTCMonth() + 1)}-${pad(day.getUTCDate())}T${match[1]}:${match[2]}:00-03:00`;
    const label = `${DAYS[day.getUTCDay()]} ${pad(day.getUTCDate())}/${pad(day.getUTCMonth() + 1)} ${match[1]}:${match[2]}`;
    const start = safeNightIso(nightDate, startTime);
    const beforeStart = start !== null && Date.parse(iso) < Date.parse(start);
    return { iso, label, beforeStart };
  } catch {
    return null;
  }
}
