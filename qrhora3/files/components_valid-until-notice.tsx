import { formatValidUntil } from "@/lib/format";

/** Reloj chico, mismo trazo que el resto de los íconos. */
function ClockIcon() {
  return (
    <svg viewBox="0 0 24 24" className="size-4 shrink-0" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" aria-hidden>
      <circle cx="12" cy="12" r="9" />
      <path d="M12 7v5l3 2" />
    </svg>
  );
}

/** Una línea: "Válida hasta las 02:00 del sáb 12/12". Nada si la entrada no tiene límite. */
export function ValidUntilInline({ iso, className = "" }: { iso: string | null | undefined; className?: string }) {
  const when = formatValidUntil(iso);
  if (!when) return null;
  return (
    <p className={`flex items-center gap-1.5 text-xs font-semibold text-[var(--tono,var(--accent))] ${className}`}>
      <ClockIcon />
      <span>Válida hasta {when}</span>
    </p>
  );
}

export type ValidUntilLimit = { name: string; iso: string | null | undefined };

/**
 * Cartel destacado con el horario límite de las entradas del pedido. Si ninguna tiene límite no muestra nada.
 * Con un solo horario lo dice una vez; con varios, uno por tipo de entrada.
 */
export function ValidUntilBox({ limits, className = "" }: { limits: ValidUntilLimit[]; className?: string }) {
  const known = limits
    .map((l) => ({ name: l.name, when: formatValidUntil(l.iso) }))
    .filter((l): l is { name: string; when: string } => l.when !== null);
  if (known.length === 0) return null;
  const distinct = new Set(known.map((l) => l.when));
  const all = known.length === limits.length;
  return (
    <section role="note" className={`rounded-2xl border border-accent/50 bg-accent/10 p-4 ${className}`}>
      <p className="flex items-center gap-2 font-semibold text-accent">
        <ClockIcon />
        Ojo con el horario
      </p>
      {distinct.size === 1 ? (
        <p className="mt-1 text-luz">
          {all ? (known.length === 1 ? "Tu entrada vale" : "Tus entradas valen") : `${known.map((l) => l.name).join(", ")} ${known.length === 1 ? "vale" : "valen"}`}{" "}
          hasta <strong>{known[0].when}</strong>.
        </p>
      ) : (
        <ul className="mt-1 flex flex-col gap-0.5 text-luz">
          {known.map((l) => (
            <li key={l.name}>
              {l.name}: hasta <strong>{l.when}</strong>
            </li>
          ))}
        </ul>
      )}
      <p className="mt-1 text-sm text-tenue">Pasada esa hora el QR ya no sirve en la puerta.</p>
    </section>
  );
}
