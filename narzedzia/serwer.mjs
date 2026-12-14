// Podgląd wersji na telefon: node narzedzia/serwer.mjs, potem http://localhost:8123
import http from "node:http";
import { readFile } from "node:fs/promises";
import { extname, join, normalize } from "node:path";

const folder = join(import.meta.dirname, "..", "web");
const typy = { ".html": "text/html", ".js": "text/javascript", ".css": "text/css", ".svg": "image/svg+xml", ".png": "image/png", ".webmanifest": "application/manifest+json" };

http.createServer(async (q, o) => {
  const u = new URL(q.url, "http://localhost");
  try {
    if (u.pathname === "/bn") {
      const isbn = (u.searchParams.get("isbn") ?? "").replace(/[^0-9X]/g, "");
      const r = await fetch(`https://data.bn.org.pl/api/institutions/bibs.json?isbnIssn=${isbn}&limit=3`);
      o.writeHead(r.status, { "content-type": "application/json" }).end(await r.text());
      return;
    }
    const plik = normalize(u.pathname === "/" ? "/index.html" : u.pathname);
    const tresc = await readFile(join(folder, plik));
    o.writeHead(200, { "content-type": typy[extname(plik)] ?? "text/plain", "cache-control": "no-store" }).end(tresc);
  } catch {
    o.writeHead(404).end("Nie ma takiego pliku");
  }
}).listen(8123, "127.0.0.1");
