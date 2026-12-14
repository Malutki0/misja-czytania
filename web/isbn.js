// Dane książki po ISBN: Biblioteka Narodowa, Open Library, Apple Books.

async function json(adres) {
  try {
    const r = await fetch(adres, { signal: AbortSignal.timeout(9000) });
    return r.ok ? await r.json() : null;
  } catch { return null; }
}
const q = encodeURIComponent;
const czysc = (s) => (s ?? "").replace(/^[\s/:;,.=]+|[\s/:;,.=]+$/g, "");

export const czystyIsbn = (s) => s.replace(/[^0-9xX]/g, "").toUpperCase();

export function poprawnyIsbn(s) {
  if (/^\d{13}$/.test(s)) return [...s].reduce((a, c, i) => a + c * (i % 2 ? 3 : 1), 0) % 10 === 0;
  if (/^\d{9}[\dX]$/.test(s)) return [...s].reduce((a, c, i) => a + (c === "X" ? 10 : +c) * (10 - i), 0) % 11 === 0;
  return false;
}

export function zKataloguBN(j) {
  const bib = j?.bibs?.find((b) => b.kind === "książka") ?? j?.bibs?.[0];
  if (!bib) return {};
  const pole = (nr, kod) => {
    for (const f of bib.marc?.fields ?? []) for (const s of f[nr]?.subfields ?? []) if (s[kod]) return s[kod];
  };
  let tytul = czysc(pole("245", "a") ?? bib.title);
  const pod = czysc(pole("245", "b"));
  if (pod && pod.length < 60) tytul += ". " + pod[0].toUpperCase() + pod.slice(1);
  const a = czysc(pole("100", "a")), czesci = a.split(", ");
  return { tytul, autor: czesci.length === 2 ? `${czesci[1]} ${czesci[0]}` : a, strony: parseInt(pole("300", "a"), 10) || 0 };
}

async function okladkaApple(fraza) {
  const j = await json(`https://itunes.apple.com/search?term=${q(fraza)}&country=pl&media=ebook&limit=1`);
  return j?.results?.[0]?.artworkUrl100?.replace("100x100bb", "600x600bb");
}

export async function szukaj(isbn) {
  // Zapytanie o BN idzie przez adres strony, bo katalog nie wpuszcza przeglądarek.
  const [bn, ol] = await Promise.all([json(`./bn?isbn=${isbn}`), json(`https://openlibrary.org/search.json?isbn=${isbn}&fields=title,author_name,cover_i,number_of_pages_median&limit=1`)]);
  const r = { tytul: "", autor: "", strony: 0, ...zKataloguBN(bn) };
  const o = ol?.docs?.[0];
  r.tytul ||= o?.title ?? "";
  r.autor ||= o?.author_name?.[0] ?? "";
  if (!r.strony) r.strony = (await json(`https://openlibrary.org/isbn/${isbn}.json`))?.number_of_pages ?? 0;
  if (!r.tytul) {
    const a = (await json(`https://itunes.apple.com/lookup?isbn=${isbn}&country=pl`))?.results?.[0];
    r.tytul = a?.trackName ?? "";
    r.autor = a?.artistName ?? "";
  }
  if (!r.tytul) return null;
  r.okladka = o?.cover_i ? `https://covers.openlibrary.org/b/id/${o.cover_i}-L.jpg` : await okladkaApple(`${r.tytul.split(". ")[0]} ${r.autor}`);
  return r;
}
