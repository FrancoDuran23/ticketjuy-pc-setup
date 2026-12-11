// Prueba de la resolución de "Válida hasta" del panel (src/app/admin/_lib/valid-until.ts y draft.ts).
// Uso: compilar los .ts con tsc a una carpeta y pasarla: node front-valid-until.test.cjs <carpeta-compilada>
const assert = require("node:assert/strict");
const dir = process.argv[2] || "/tmp/vuc";
const { resolveValidUntil, isHHMM } = require(`${dir}/valid-until.js`);
const { validate, emptyDraft, draftToInput, draftFromEvent } = require(`${dir}/draft.js`);

let n = 0;
const t = (name, fn) => { fn(); n++; console.log("OK  ", name); };

// Fiesta del viernes 11/12/2026: el formulario guarda la fecha de la NOCHE (2026-12-11) y la hora de inicio.
for (const start of ["23:00", "01:00"]) {
  for (const [hhmm, iso, label] of [
    ["02:00", "2026-12-12T02:00:00-03:00", "sáb 12/12 02:00"],
    ["06:00", "2026-12-12T06:00:00-03:00", "sáb 12/12 06:00"],
    ["07:59", "2026-12-12T07:59:00-03:00", "sáb 12/12 07:59"],
    ["08:00", "2026-12-11T08:00:00-03:00", "vie 11/12 08:00"],
    ["23:30", "2026-12-11T23:30:00-03:00", "vie 11/12 23:30"],
  ]) {
    t(`inicio ${start}, límite ${hhmm}`, () => {
      const r = resolveValidUntil("2026-12-11", start, hhmm);
      assert.equal(r.iso, iso);
      assert.equal(r.label, label);
    });
  }
}
t("23:30 con inicio 01:00 queda antes de que abra", () => {
  assert.equal(resolveValidUntil("2026-12-11", "01:00", "23:30").beforeStart, true);
  assert.equal(resolveValidUntil("2026-12-11", "23:00", "02:00").beforeStart, false);
  assert.equal(resolveValidUntil("2026-12-11", "23:00", "23:30").beforeStart, false);
});
t("cambio de año", () => assert.equal(resolveValidUntil("2026-12-31", "23:00", "02:00").iso, "2027-01-01T02:00:00-03:00"));
t("incompleto o inválido", () => {
  assert.equal(resolveValidUntil("", "01:00", "02:00"), null);
  assert.equal(resolveValidUntil("2026-12-11", "01:00", ""), null);
  assert.equal(resolveValidUntil("2026-12-11", "01:00", "25:00"), null);
  assert.equal(isHHMM("2:00"), false);
  assert.equal(isHHMM("02:00"), true);
});

// Formulario: validación y armado del payload.
const base = () => {
  const d = emptyDraft();
  d.title = "Free"; d.date = "2027-01-10"; d.time = "01:00"; d.tickets = [d.tickets[0]];
  d.tickets[0].price = "0"; d.tickets[0].capacity = "100";
  return d;
};
t("vacío = sin límite", () => {
  const d = base();
  assert.equal(validate(d, { isNew: true })["ticket.general-1.validUntil"], undefined);
  assert.equal(draftToInput(d).ticketTypes[0].validUntilTime, null);
});
t("02:00 se acepta y viaja como HH:MM", () => {
  const d = base(); d.tickets[0].validUntil = "02:00";
  assert.equal(validate(d, { isNew: true })["ticket.general-1.validUntil"], undefined);
  assert.equal(draftToInput(d).ticketTypes[0].validUntilTime, "02:00");
});
t("horas inválidas se rechazan", () => {
  for (const bad of ["25:00", "2:00", "02:60", "abc", "02:00:00"]) {
    const d = base(); d.tickets[0].validUntil = bad;
    assert.ok(validate(d, { isNew: true })["ticket.general-1.validUntil"], bad);
  }
});
t("al editar vuelve la hora guardada", () => {
  const d = draftFromEvent({
    slug: "x", venueSlug: "v", title: "T", lineup: [], description: "", startsAt: "2027-01-10T04:00:00+00:00",
    doorsNote: "", ageLimit: 18, salesOpen: true, isPublished: true,
    ticketTypes: [{ id: "general-1", kind: "general", name: "G", description: "", price: 0, capacity: 5, sold: 0, validUntilTime: "02:00" },
                  { id: "vip-1", kind: "vip", name: "V", description: "", price: 1, capacity: 5, sold: 0, validUntilTime: null }],
  });
  assert.equal(d.tickets[0].validUntil, "02:00");
  assert.equal(d.tickets[1].validUntil, "");
});
console.log(`${n} pruebas OK`);
