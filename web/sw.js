// Po każdej zmianie plików podnieś numer. Telefon pobierze nową wersję i włączy ją przy następnym otwarciu.
const WERSJA = "misja-2";
const PLIKI = ["./", "styl.css", "aplikacja.js", "logika.js", "isbn.js", "manifest.webmanifest", "ikony/ikona.svg", "ikony/ikona-180.png", "ikony/ikona-192.png"];

self.addEventListener("install", (e) => {
  e.waitUntil(caches.open(WERSJA).then((c) => c.addAll(PLIKI.map((p) => new Request(p, { cache: "reload" })))));
});

self.addEventListener("activate", (e) => {
  e.waitUntil(caches.keys().then((n) => Promise.all(n.filter((x) => x.startsWith("misja-") && x !== WERSJA && x !== "misja-okladki").map((x) => caches.delete(x)))));
});

self.addEventListener("fetch", (e) => {
  const r = e.request;
  const u = new URL(r.url);
  if (r.method !== "GET") return;
  if (r.mode === "navigate") return e.respondWith(caches.match("./", { cacheName: WERSJA }).then((x) => x ?? fetch(r)));
  if (u.origin === location.origin) {
    if (!u.pathname.endsWith("/bn")) e.respondWith(caches.match(r, { cacheName: WERSJA }).then((x) => x ?? fetch(r)));
    return;
  }
  if (r.destination === "image") {
    e.respondWith(caches.open("misja-okladki").then(async (c) => {
      const jest = await c.match(r);
      if (jest) return jest;
      const o = await fetch(r);
      if (o.ok || o.type === "opaque") c.put(r, o.clone()).catch(() => {});
      return o;
    }));
  }
});
