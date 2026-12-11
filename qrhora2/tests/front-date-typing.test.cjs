// Regresion: tipear la fecha del evento a mano (el navegador pasa por años 0002, 0020, 0202...) no puede romper la pagina.
// Uso: compilar dates.ts, valid-until.ts, draft.ts y format.ts con tsc a una carpeta: node front-date-typing.test.cjs <carpeta-compilada>
const assert = require("node:assert/strict");
const dir = process.argv[2] || "/tmp/vuc2";
const { fromNightInputs, safeNightIso, parseNightDate } = require(`${dir}/dates.js`);
const { resolveValidUntil } = require(`${dir}/valid-until.js`);
const { validate, emptyDraft } = require(`${dir}/draft.js`);
const { formatNight } = require(`${dir}/format.js`);

let n = 0;
const t = (name, fn) => { fn(); n++; console.log("OK  ", name); };

// Lo que hace el formulario en cada render: preview + hint. Nunca debe tirar.
const render = (date, time, limit) => {
  const iso = safeNightIso(date, time);
  const preview = iso ? formatNight(iso) : null;
  const hint = resolveValidUntil(date, time, limit);
  return { preview, hint };
};

const weird = ["", "2", "0002-12-11", "0020-12-11", "0202-12-11", "0999-12-11", "1900-12-11", "1999-12-31", "2026-12-11", "2100-01-01", "2101-01-01",
  "20261-12-11", "202612-12-11", "999999-12-11", "2026-13-11", "2026-02-30", "2026-00-10", "2026-12-00", "abc", "2026-12", "-2026-12-11", "2026-12-11x"];
for (const time of ["00:30", "23:00", "", "25:00", "ab:cd"]) {
  for (const limit of ["", "02:00", "25:00", "x"]) {
    t(`typing nunca tira (hora "${time}", limite "${limit}")`, () => {
      for (const d of weird) assert.doesNotThrow(() => render(d, time, limit), `date=${d}`);
    });
  }
}
t("transitorios del año no dan preview ni hint", () => {
  for (const d of ["0002-12-11", "0020-12-11", "0202-12-11", "20261-12-11"]) {
    assert.deepEqual(render(d, "00:30", "02:00"), { preview: null, hint: null }, d);
    assert.equal(safeNightIso(d, "00:30"), null, d);
  }
});
t("fecha completa sigue andando (viernes 11/12 00:30 -> sábado 12/12)", () => {
  const { preview, hint } = render("2026-12-11", "00:30", "02:00");
  assert.ok(preview && /vie/i.test(preview), preview);
  assert.equal(hint.label, "sáb 12/12 02:00");
  assert.equal(safeNightIso("2026-12-11", "23:00"), "2026-12-11T23:00:00-03:00");
  assert.equal(safeNightIso("2026-12-11", "00:30"), "2026-12-12T00:30:00-03:00");
});
t("fromNightInputs siempre devuelve año de 4 dígitos", () => {
  assert.equal(fromNightInputs("0202-12-11", "00:30"), "0202-12-12T00:30:00-03:00");
  assert.equal(fromNightInputs("0002-12-11", "23:00"), "0002-12-11T23:00:00-03:00");
});
t("parseNightDate", () => {
  assert.deepEqual(parseNightDate("2026-12-11"), { y: 2026, m: 12, d: 11 });
  assert.equal(parseNightDate("2026-02-30"), null);
  assert.equal(parseNightDate("0202-12-11"), null);
});
t("validate: año inválido es un error de campo, no una excepción", () => {
  const d = emptyDraft();
  d.title = "x"; d.time = "00:30"; d.tickets = [d.tickets[0]]; d.tickets[0].price = "0"; d.tickets[0].capacity = "10";
  for (const date of ["0202-12-11", "0002-12-11", "20261-12-11", "2026-02-30"]) {
    d.date = date;
    let errors;
    assert.doesNotThrow(() => { errors = validate(d, { isNew: true }); });
    assert.ok(errors.date, date);
  }
  d.date = "2030-12-11";
  assert.equal(validate(d, { isNew: true }).date, undefined);
  d.date = "2020-01-01";
  assert.equal(validate(d, { isNew: true }).date, "La fecha ya pasó.");
});
console.log(`\n${n} pruebas OK`);
