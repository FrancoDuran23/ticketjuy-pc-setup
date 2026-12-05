import type { MetadataRoute } from "next";
import { SITE } from "@/lib/site";

// Se permite todo lo público, también a los buscadores con IA (para que respondan con las fechas de Infinity).
// Quedan afuera el panel, el ingreso, la portería, los RRPP, las entradas de cada comprador y el pago.
const PRIVADO = ["/admin/", "/ingresar", "/puerta", "/rrpp", "/entrada/", "/*/*/checkout", "/*/*/pedido"];

const BOTS = [
  "*",
  "Googlebot",
  "Bingbot",
  "Applebot",
  "GPTBot",
  "OAI-SearchBot",
  "ChatGPT-User",
  "PerplexityBot",
  "Perplexity-User",
  "Google-Extended",
  "ClaudeBot",
  "Claude-SearchBot",
  "Claude-User",
  "anthropic-ai",
  "Applebot-Extended",
  "CCBot",
  "Amazonbot",
  "DuckAssistBot",
  "meta-externalagent",
];

export default function robots(): MetadataRoute.Robots {
  return {
    rules: [{ userAgent: BOTS, allow: "/", disallow: PRIVADO }],
    sitemap: `${SITE.url}/sitemap.xml`,
    host: SITE.url,
  };
}
