// formatValidUntil (src/lib/format.ts): el texto que ve el comprador. Uso: node front-valid-until-label.test.cjs <carpeta con format.js compilado>
const assert = require("node:assert/strict");
const dir = process.argv[2] || "/tmp/vuc3";
const { formatValidUntil } = require(`${dir}/format.js`);
let n = 0;
const t = (name, fn) => { fn(); n++; console.log("OK  ", name); };

t("02:00 de la noche del viernes es sábado", () => assert.equal(formatValidUntil("2026-12-12T02:00:00-03:00"), "las 02:00 del sáb 12/12"));
t("el mismo instante en UTC da la misma hora de Jujuy", () => assert.equal(formatValidUntil("2026-12-12T05:00:00Z"), "las 02:00 del sáb 12/12"));
t("noche del viernes 23:30", () => assert.equal(formatValidUntil("2026-12-11T23:30:00-03:00"), "las 23:30 del vie 11/12"));
t("medianoche no sale como 24:00", () => assert.equal(formatValidUntil("2026-12-12T00:00:00-03:00"), "las 00:00 del sáb 12/12"));
t("cambio de año", () => assert.equal(formatValidUntil("2027-01-01T02:00:00-03:00"), "las 02:00 del vie 01/01"));
t("sin límite o valor inválido: nada, sin tirar", () => {
  for (const v of [null, undefined, "", "no-es-fecha", "2026-13-45T99:99:00"]) assert.equal(formatValidUntil(v), null, String(v));
});
console.log(`\n${n} pruebas OK`);
