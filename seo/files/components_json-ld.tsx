/** Datos estructurados (schema.org) para Google y los buscadores con IA. Se muestran en el HTML del servidor. */
export function JsonLd({ data }: { data: object }) {
  return (
    <script
      type="application/ld+json"
      // El "<" se escapa para que un texto del panel no pueda cerrar la etiqueta.
      dangerouslySetInnerHTML={{ __html: JSON.stringify(data).replace(/</g, "\\u003c") }}
    />
  );
}
