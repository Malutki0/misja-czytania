import { Dzien, Misja, STATUSY, noweId, pusteDane, sprawdzDane, zeSwifta } from "./logika.js";
import { czystyIsbn, poprawnyIsbn, szukaj } from "./isbn.js";

const $ = (s) => document.querySelector(s);
const ekran = $("#ekran"), arkusz = $("#arkusz"), dymek = $("#dymek");
const h = (s) => String(s ?? "").replace(/[&<>"']/g, (c) => `&#${c.charCodeAt(0)};`);
const liczba = (s) => { const n = parseInt(s, 10); return Number.isFinite(n) && n >= 0 ? n : null; };
const odmiana = (n, a, b, c) => (n === 1 ? a : n % 10 >= 2 && n % 10 <= 4 && !(n % 100 >= 12 && n % 100 <= 14) ? b : c);
const stron = (n) => `${n} ${odmiana(n, "strona", "strony", "stron")}`;
const dni = (n) => `${n} ${n === 1 ? "dzień" : "dni"}`;

const KOLORY = [
  ["pomarancz", "Pomarańczowy", "#cc612b", "#e0804c"], ["czerwony", "Ceglasty", "#b23a34", "#e07a70"], ["roz", "Różowy", "#b83b6b", "#e07ba0"],
  ["sliwka", "Śliwkowy", "#85427a", "#c081b6"], ["fiolet", "Fioletowy", "#5f4bb0", "#9c8be0"], ["niebieski", "Niebieski", "#336bb8", "#6e9fe0"],
  ["morski", "Morski", "#1f7480", "#4da6b2"], ["zielony", "Zielony", "#338561", "#57ab86"], ["oliwka", "Oliwkowy", "#6b7327", "#9fa84e"],
  ["miod", "Miodowy", "#9a6a0c", "#cf9a3a"], ["grafit", "Grafitowy", "#55606b", "#96a2ae"],
];
const IKONY = {
  dzis: '<circle cx="12" cy="12" r="9"/><circle cx="12" cy="12" r="4.5"/><circle cx="12" cy="12" r=".6"/>',
  biblioteka: '<path d="M5 4v16M9 4v16M5 4h4M5 20h4M13 5.2l3.8-1 4 15-3.8 1z"/>',
  statystyki: '<path d="M5 20v-7M12 20V4M19 20v-11"/>',
  ustawienia: '<path d="M4 7h9M19 7h1M4 17h1M11 17h9"/><circle cx="16" cy="7" r="2.6"/><circle cx="8" cy="17" r="2.6"/>',
  ogien: '<path d="M12 3c1 4 6 6 6 11a6 6 0 0 1-12 0c0-2 1-3.5 2-4.5.5 1.5 1.3 2 2 2 .5-3 .5-5.5 2-8.5z"/>',
  iks: '<path d="M6 6l12 12M18 6 6 18"/>', wstecz: '<path d="M15 5l-7 7 7 7"/>', kosz: '<path d="M5 7h14M10 7V4h4v3M7 7l1 13h8l1-13"/>',
  gwiazda: '<path d="m12 3.5 2.6 5.4 5.9.8-4.3 4.1 1.1 5.9L12 16.9l-5.3 2.8 1.1-5.9-4.3-4.1 5.9-.8z"/>',
  wolny: '<path d="M5 9h11v5a5 5 0 0 1-5 5h-1a5 5 0 0 1-5-5zM16 10h1.5a2.5 2.5 0 0 1 0 5H16M8 3v2M12 3v2"/>', kolko: '<circle cx="12" cy="12" r="9"/>',
};
const ik = (n) => `<svg viewBox="0 0 24 24" aria-hidden="true">${IKONY[n]}</svg>`;

// Zapis na telefonie
const KLUCZ = "misja-czytaj", KLUCZ_OKLADEK = "misja-czytaj-okladki";
let okladki = {};
let popup = null; // komunikat po wczytaniu

function wczytaj() {
  try { okladki = JSON.parse(localStorage.getItem(KLUCZ_OKLADEK)) ?? {}; } catch { okladki = {}; }
  const surowe = localStorage.getItem(KLUCZ);
  if (!surowe) return pusteDane();
  try { const d = sprawdzDane(JSON.parse(surowe)); if (d) return d; } catch { /* niżej odkładamy plik na bok */ }
  localStorage.setItem(`${KLUCZ}-nieodczytane-${Date.now()}`, surowe);
  popup = "Nie udało się odczytać danych. Odłożyłem je na bok, wczytaj kopię w Ustawieniach.";
  return pusteDane();
}
function doPamieci(klucz, d) {
  try { localStorage.setItem(klucz, JSON.stringify(d)); return true; } catch { powiedz("Brak miejsca w pamięci telefonu. Zmiana nie została zapisana."); return false; }
}
let wydarzenia = [];
const m = new Misja(wczytaj(), { zapisz: (d) => doPamieci(KLUCZ, d), zdarzenie: (co, x) => wydarzenia.push([co, x]) });

const widok = { karta: "dzis", ksiazka: null, filtr: "wszystkie", szukaj: "" };
const iOS = /iPhone|iPad|iPod/.test(navigator.userAgent) || (navigator.platform === "MacIntel" && navigator.maxTouchPoints > 1);
const zainstalowana = () => matchMedia("(display-mode: standalone)").matches || navigator.standalone === true;

// Wygląd
const ciemnySystem = matchMedia("(prefers-color-scheme: dark)");
function motyw() {
  const s = m.d.settings, g = new Date().getHours();
  let t = s.autoNight && (g >= 21 || g < 6) ? "night" : s.theme;
  if (!["light", "dark", "sepia", "night"].includes(t)) t = ciemnySystem.matches ? "dark" : "light";
  const k = KOLORY.find((x) => x[0] === s.accent) ?? KOLORY[0];
  const r = document.documentElement;
  r.dataset.motyw = t;
  r.style.setProperty("--akcent", k[t === "dark" || t === "night" ? 3 : 2]);
  $('meta[name="theme-color"]').content = getComputedStyle(r).getPropertyValue("--tlo").trim();
}

// Elementy
function okladka(b, w) {
  const src = okladki[b.id];
  const ok = typeof src === "string" && /^(https:\/\/|data:image\/)/.test(src);
  return `<div class="okladka" style="--w:${w}px"><span>${h(b.title)}</span>${ok ? `<img src="${h(src)}" alt="" loading="lazy">` : ""}</div>`;
}
const pasek = (x, opis) => `<div class="pasek ${x >= 1 ? "pelny" : ""}" role="progressbar" aria-label="${h(opis)}" aria-valuemin="0" aria-valuemax="100" aria-valuenow="${Math.round(Math.min(1, x) * 100)}"><i style="width:${Math.min(1, x) * 100}%"></i></div>`;
const kolo = (x, srodek) => `<div class="kolo ${x >= 1 ? "pelne" : ""}"><svg viewBox="0 0 132 132" aria-hidden="true"><circle cx="66" cy="66" r="59"/><circle cx="66" cy="66" r="59" stroke-dasharray="370.7" stroke-dashoffset="${370.7 * (1 - Math.min(1, x))}" ${x > 0 ? "" : 'stroke-opacity="0"'}/></svg><div>${srodek}</div></div>`;
const pole = (etykieta, nazwa, wartosc, atr = "") => `<label>${etykieta}<input name="${nazwa}" value="${h(wartosc)}" autocomplete="off" ${atr}></label>`;
const cyfry = 'inputmode="numeric" pattern="[0-9]*" maxlength="5"';
const opcje = (lista, wybrana) => lista.map(([w, n]) => `<option value="${h(w)}" ${String(w) === String(wybrana) ? "selected" : ""}>${h(n)}</option>`).join("");
const wlacznik = (a, opis, jest, id = "") => `<label class="wlacznik">${opis}<input type="checkbox" role="switch" data-z="${a}" data-id="${id}" ${jest ? "checked" : ""}></label>`;

// Ekran Dziś
function opisMisji(b, x) {
  if (x.przedStartem) return `Start ${Dzien.ladnie(b.missionStart)}, koniec ${Dzien.ladnie(x.koniec)}`;
  if (x.dzienWolny) return `Dzień wolny. Na resztę misji zostało: ${dni(x.zostaloDni)}`;
  if (x.poTerminie) return `Po terminie, misja miała się skończyć ${Dzien.ladnie(x.koniec)}`;
  return `Dzień ${x.nr + 1} z ${b.missionDays}, koniec ${Dzien.ladnie(x.koniec)}`;
}
function kartaMisji(b) {
  const x = m.misja(b);
  const glowa = `<button class="rzad" data-a="ksiazka" data-id="${h(b.id)}" style="align-items:flex-start;gap:16px">${okladka(b, 84)}
    <span class="stos ciasny rosnie"><h2>${h(b.title)}</h2><span class="szary">${h(b.author)}</span>${x ? `<span class="maly szary">${opisMisji(b, x)}</span>` : ""}</span></button>`;
  if (!x) {
    return `<section class="karta stos" style="gap:18px">${glowa}<form class="wpis" data-f="strony-ksiazki" data-id="${h(b.id)}">${pole("Ile stron ma ta książka?", "n", "", cyfry + ' placeholder="np. 320" required')}<button class="p glowny">Zapisz</button></form></section>`;
  }
  const dzis = m.stronyDnia(m.dzis, b), strona = m.strona(b), r = m.rozdzial(b, x.doStrony), czas = m.ileZostalo(b);
  let srodek, obok;
  if (x.przedStartem) {
    srodek = `<span class="maly szary">start</span><b style="font-size:27px">${Dzien.ladnie(b.missionStart, { day: "numeric", month: "numeric" })}</b>`;
    obok = `<p class="gruby">${stron(x.cel)} ${m.rowneDni ? "dziennie" : "pierwszego dnia"}</p><button class="link" data-a="teraz" data-id="${h(b.id)}">Zacznij już dziś</button>`;
  } else if (x.dzienWolny) {
    srodek = `${ik("wolny")}`;
    obok = `<p class="gruby">Dziś masz wolne</p><button class="link" data-a="wolny" data-d="${m.dzis}">Cofnij dzień wolny</button>`;
  } else {
    srodek = `<b>${dzis}</b><span class="maly szary">z ${x.cel}</span>`;
    obok = dzis >= x.cel ? `<h3 class="ok">Misja dnia na 100%</h3><p class="maly szary">Jutro kolejna kratka.</p>`
      : `<h3>Dziś do strony ${x.doStrony}</h3><p class="maly szary">${r ? `Rozdział: ${h(r.title)}. ` : ""}Jeszcze ${stron(x.cel - dzis)}.</p>`;
  }
  return `<section class="karta stos" style="gap:18px">${glowa}
    <div class="dzis">${kolo(x.cel > 0 && !x.przedStartem ? dzis / x.cel : 0, srodek)}<div class="stos ciasny">${obok}</div></div>
    <div class="stos ciasny"><div class="rzad miedzy maly"><span>Strona ${strona} z ${b.totalPages}</span><span class="gruby liczby">${Math.trunc(m.postep(b) * 100)}%</span></div>${pasek(m.postep(b), "Postęp książki")}${czas ? `<p class="maly szary">Do końca około ${czas} czytania</p>` : ""}</div>
    <form class="wpis" data-f="strona" data-id="${h(b.id)}">${pole("Jestem na stronie", "n", "", `${cyfry} placeholder="Jestem na stronie ${strona}" required`)}<button class="p glowny">Zapisz</button></form>
    <div class="szybkie">${[5, 10, 20].map((n) => `<button class="p" data-a="plus" data-n="${n}" aria-label="Dodaj ${n} stron">+${n}</button>`).join("")}</div>
    ${m.d.timerStart == null ? `<button class="p szeroki" data-a="stoper">Włącz stoper</button>` : ""}</section>`;
}
function kartaStopera() {
  const b = m.ksiazka(m.d.timerBook);
  return `<section class="karta stos"><p class="szary">Czytasz: ${h(b?.title ?? "")}</p><div class="stoper" id="stoper" role="timer">00:00</div>
    <div class="rzad"><button class="p glowny rosnie" data-a="stoper-koniec">Kończę czytać</button><button class="p" data-a="stoper-anuluj">Anuluj</button></div></section>`;
}
function lancuch() {
  const kratka = (k) => {
    if (k > m.dzis) return `<span class="przyszly" aria-hidden="true"></span>`;
    const n = m.stronyDnia(k), jest = m.zaliczony(k), wolny = m.wolny(k);
    const opis = `${Dzien.ladnie(k)}: ${jest ? "misja zrobiona" : wolny ? "dzień wolny" : n ? stron(n) : "bez czytania"}`;
    return `<button class="${jest ? "jest" : n ? "czesc" : ""} ${k === m.dzis ? "dzisiaj" : ""}" data-a="dzien" data-d="${k}" aria-label="${opis}">${jest ? ik("iks") : wolny ? ik("wolny") : n || Number(k.slice(8))}</button>`;
  };
  const g = m.glosy, po = m.d.settings.habitCue;
  return `<section class="stos"><h2>Nie przerwij łańcucha</h2>${m.wczorajPrzerwa ? `<p class="uwaga">Wczoraj była przerwa. Zdarza się, tylko nie opuszczaj drugiego dnia z rzędu.</p>` : ""}
    <div class="lancuch">${Dzien.tydzien(m.dzis).map((k) => `<span aria-hidden="true">${Dzien.krotko(k)}</span>`).join("")}${[4, 3, 2, 1, 0].flatMap((t) => Dzien.tydzien(Dzien.dodaj(m.dzis, -7 * t))).map(kratka).join("")}</div>
    ${po ? `<p>Po ${h(po)} czytam i od razu odhaczam kratkę.</p>` : `<button class="link" data-a="karta" data-k="ustawienia">Ustal, po czym czytasz</button>`}
    ${g ? `<p class="maly szary">${g} ${odmiana(g, "głos", "głosy", "głosów")} na to, że czytasz regularnie</p>` : ""}</section>`;
}
function dzis() {
  const b = m.aktywna, s = m.seria(), c = m.cytatDnia, social = m.d.social[m.dzis] ?? 0, tempo = m.tempo ?? 30;
  const data = Dzien.ladnie(m.dzis, { weekday: "long", day: "numeric", month: "long" });
  const gora = `<header class="gora"><h1>${data[0].toUpperCase() + data.slice(1)}</h1><span class="seria rzad ${s.dni ? "jest" : ""}" style="gap:5px">${ik("ogien")}<span>${dni(s.dni)}</span></span></header>`;
  const instalacja = iOS && !zainstalowana() ? `<section class="karta stos"><h2>Najpierw dodaj aplikację do telefonu</h2>
    <p>W Safari stuknij Udostępnij, a potem „Do ekranu początkowego”. Otwórz Misję Czytaj z nowej ikony i dopiero tam dodaj książki.</p>
    <p class="maly szary">Ikona ma osobną pamięć. To, co wpiszesz tutaj w Safari, nie przejdzie do niej samo.</p></section>` : "";
  if (!m.d.books.length) {
    return `${gora}${instalacja}<section class="stos"><h2>Wybierz pierwszą książkę</h2><p class="szary">Podzielę ją na dni i codziennie powiem, do której strony czytać.</p>
      <button class="p glowny" data-a="dodaj">Dodaj książkę</button><button class="p" data-a="wczytaj-kopie">Wczytaj kopię z Maca</button></section>`;
  }
  return `${gora}${instalacja}${s.zamrozone.length && s.dni ? `<p class="maly szary">Seria uratowana zamrożeniem z ${Dzien.ladnie(s.zamrozone[0])}.</p>` : ""}
    ${m.d.timerStart != null ? kartaStopera() : ""}
    ${b ? kartaMisji(b) : `<section class="karta stos"><h2>Nie masz aktywnej misji</h2><p>Dodaj książkę albo wybierz jedną z biblioteki.</p><button class="p glowny" data-a="dodaj">Dodaj książkę</button></section>`}
    ${lancuch()}
    ${m.kroki.length ? `<section class="karta stos"><h2>Kroki z książek</h2><div class="lista">${m.kroki.map((k) => `<div class="rzad"><button class="ikona napis" data-a="krok-gotowy" data-id="${h(k.id)}" aria-label="Odhacz krok: ${h(k.step)}">${ik("kolko")}</button><div><p>${h(k.step)}</p><p class="maly szary">${h(k.title)}</p></div></div>`).join("")}</div></section>` : ""}
    <section class="karta stos"><h2>Wyzwania tygodnia</h2>${m.wyzwania.map((q) => `<div class="stos ciasny"><div class="rzad miedzy"><span>${q.nazwa}</span><span class="maly szary liczby">${q.opis}</span></div>${pasek(q.postep, q.nazwa)}</div>`).join("")}</section>
    <section class="karta stos"><h2>Social media dziś</h2><form class="wpis" data-f="social">${pole("Minuty z Czasu przed ekranem", "n", social || "", cyfry + ' placeholder="np. 45"')}<button class="p">Zapisz</button></form>
      ${social ? `<p class="gruby napis">W tym czasie: około ${stron(Math.trunc((social / 60) * tempo))}.</p>` : `<p class="maly szary">30 minut to w twoim tempie około ${stron(Math.trunc(tempo / 2))}.</p>`}</section>
    ${c ? `<section class="stos"><h2>Cytat na dziś</h2><p class="cytat">${h(c.n.text)}</p><p class="maly szary">${h(c.b.title)}, ${h(c.b.author)}${c.n.page ? `, s. ${c.n.page}` : ""}</p></section>` : ""}`;
}

// Biblioteka
function podpis(b) {
  if (b.status === "wishlist" || b.status === "paused") return STATUSY[b.status];
  if (b.status === "done") return b.rating ? `Ocena ${b.rating} na 5` : "Przeczytana";
  if (!b.totalPages) return "Uzupełnij liczbę stron";
  return b.status === "reading" ? `${Math.trunc(m.postep(b) * 100)}%` : stron(b.totalPages);
}
function polka() {
  const f = widok.filtr, s = widok.szukaj.toLocaleLowerCase("pl");
  const lista = m.d.books.filter((b) => (f === "wszystkie" || b.status === f) && `${b.title} ${b.author}`.toLocaleLowerCase("pl").includes(s));
  return lista.length ? lista.map((b) => `<button data-a="ksiazka" data-id="${h(b.id)}">${okladka(b, 110)}<b>${h(b.title)}</b><span class="maly szary">${podpis(b)}</span></button>`).join("") : `<p class="szary" style="grid-column:1/-1">Nic tu nie ma.</p>`;
}
function biblioteka() {
  return `<header class="rzad miedzy"><h1>Biblioteka</h1><button class="p glowny" data-a="dodaj">Dodaj</button></header>
    <input type="search" id="szukaj" placeholder="Tytuł albo autor" aria-label="Szukaj w bibliotece" value="${h(widok.szukaj)}">
    <div class="filtry">${[["wszystkie", "Wszystkie"], ...Object.entries(STATUSY)].map(([k, n]) => `<button data-a="filtr" data-k="${k}" aria-pressed="${widok.filtr === k}">${n}</button>`).join("")}</div>
    <div class="polka" id="polka">${polka()}</div>`;
}
function ksiazka(b) {
  const x = m.misja(b), id = h(b.id), w = m.wpisy(b), n = m.notatki(b), RODZAJ = { thought: "Myśl", quote: "Cytat", word: "Słowo" };
  return `<button class="link rzad" data-a="wstecz" style="gap:4px;margin:-8px 0 -14px -6px">${ik("wstecz")}Wróć</button>
    <header class="rzad" style="align-items:flex-start;gap:18px">${okladka(b, 112)}<div class="stos ciasny rosnie"><h1 style="font-size:27px;overflow-wrap:anywhere">${h(b.title)}</h1><p class="szary">${h(b.author)}</p>
      <p class="maly">${b.totalPages ? `Strona ${m.strona(b)} z ${b.totalPages}` : "Brak liczby stron"}</p>${b.totalPages ? pasek(m.postep(b), "Postęp książki") : ""}
      ${b.status === "reading" && x ? `<p class="maly szary">${opisMisji(b, x)}</p>` : ""}${b.status === "done" && b.finishedOn ? `<p class="maly ok">Skończona ${Dzien.ladnie(b.finishedOn, { day: "numeric", month: "long", year: "numeric" })}</p>` : ""}</div></header>
    <div class="stos">${b.status !== "reading" && b.status !== "done" ? `<button class="p glowny" data-a="teraz" data-id="${id}">Czytaj teraz</button>` : ""}
      <div class="rzad"><button class="p rosnie" data-a="edytuj" data-id="${id}">Edytuj</button><select class="rosnie" data-z="status" data-id="${id}" aria-label="Status książki" style="width:auto">${opcje(Object.entries(STATUSY), b.status)}</select></div></div>
    <section class="karta stos"><h2>Ocena</h2><div class="gwiazdki">${[1, 2, 3, 4, 5].map((i) => `<button class="${i <= (b.rating ?? 0) ? "pelna" : ""}" data-a="ocena" data-id="${id}" data-n="${i}" aria-label="Ocena ${i} na 5" aria-pressed="${i === b.rating}">${ik("gwiazda")}</button>`).join("")}</div>
      <textarea data-w="review" data-id="${id}" placeholder="Co myślisz o tej książce?" aria-label="Twoja opinia">${h(b.review)}</textarea></section>
    <section class="karta stos"><h2>3 lekcje</h2>${[0, 1, 2].map((i) => `<input data-w="lessons" data-id="${id}" value="${h(b.lessons?.[i])}" placeholder="Lekcja ${i + 1}" aria-label="Lekcja ${i + 1}">`).join("")}</section>
    <section class="karta stos"><h2>Jeden krok po lekturze</h2><p class="maly szary">Co zmienisz dzięki tej książce? Krok czeka na ekranie Dziś, aż go odhaczysz.</p>
      <input data-w="step" data-id="${id}" value="${h(b.step)}" placeholder="np. Po kolacji odkładam telefon" aria-label="Krok po lekturze">${b.step ? wlacznik("krok", "Zrobione", b.stepDone === true, id) : ""}</section>
    <section class="stos"><h2>Notatki i cytaty</h2><form class="karta stos" data-f="notatka" data-id="${id}"><textarea name="t" placeholder="Cytat albo myśl" aria-label="Treść notatki" required></textarea>
      <div class="rzad"><select name="r" aria-label="Rodzaj notatki">${opcje(Object.entries(RODZAJ), "quote")}</select><input name="s" ${cyfry} placeholder="strona" aria-label="Strona"></div><button class="p glowny">Zapisz notatkę</button></form>
      ${n.length ? `<div class="lista">${n.map((y) => `<div class="rzad"><div class="rosnie"><p class="${y.kind === "quote" ? "cytat" : ""}">${h(y.text)}</p><p class="maly szary">${RODZAJ[y.kind] ?? "Notatka"}${y.page ? `, s. ${h(y.page)}` : ""}, ${Dzien.ladnie(y.created)}</p></div><button class="ikona" data-a="usun-notatke" data-id="${h(y.id)}" aria-label="Usuń notatkę">${ik("kosz")}</button></div>`).join("")}</div>` : ""}</section>
    ${w.length ? `<section class="stos"><h2>Historia</h2><div class="lista">${w.map((l) => `<div class="rzad miedzy"><span class="rosnie">${Dzien.ladnie(l.day, { weekday: "short", day: "numeric", month: "long" })}</span><span class="gruby ${l.target > 0 && l.pages >= l.target ? "ok" : ""}">${stron(l.pages)}</span><button class="ikona" data-a="usun-wpis" data-id="${h(l.id)}" aria-label="Usuń wpis">${ik("kosz")}</button></div>`).join("")}</div></section>` : ""}`;
}

// Statystyki
function statystyki() {
  const rok = Dzien.rok(m.dzis), gotowe = m.wTymRoku.length, cel = Math.max(1, m.d.settings.yearGoal);
  const kafel = (n, w, o) => `<div class="karta"><span class="maly szary">${n}</span><b>${w}</b><span class="maly szary">${o}</span></div>`;
  const ost = Array.from({ length: 14 }, (_, i) => Dzien.dodaj(m.dzis, i - 13)), maks = Math.max(1, ...ost.map((k) => m.stronyDnia(k)));
  const naDzien = new Map(); for (const l of m.d.logs) naDzien.set(l.day, (naDzien.get(l.day) ?? 0) + l.pages);
  const pocz = Dzien.tydzien(`${rok}-01-01`)[0], ile = Dzien.miedzy(pocz, Dzien.tydzien(m.dzis)[6]) + 1, szczyt = Math.max(1, ...naDzien.values());
  const kratki = Array.from({ length: ile }, (_, i) => { const k = Dzien.dodaj(pocz, i), n = naDzien.get(k) ?? 0;
    return `<i class="${Dzien.rok(k) !== rok || k > m.dzis ? "poza" : ""}" ${n ? `style="background:color-mix(in srgb, var(--akcent) ${Math.round(25 + (75 * n) / szczyt)}%, var(--tlo))"` : ""}></i>`; }).join("");
  const od = m.odznaki, s7 = m.stronyZ(7);
  return `<h1>Statystyki</h1>
    <section class="karta stos"><div class="rzad miedzy"><h2>Plan roku ${rok}</h2><span class="gruby napis">${gotowe} z ${cel}</span></div>${pasek(gotowe / cel, "Plan roku")}<p class="szary">W tempie z ostatnich 30 dni przeczytasz w rok około ${m.prognozaRoku} ${odmiana(m.prognozaRoku, "książkę", "książki", "książek")}.</p></section>
    <div class="kafle">${kafel("Seria", m.seria().dni, `rekord: ${dni(m.najdluzszaSeria)}`)}${kafel("Ostatnie 7 dni", s7, `średnio ${Math.trunc(s7 / 7)} dziennie`)}${kafel("Ostatnie 30 dni", m.stronyZ(30), "stron")}${kafel("Tempo", m.tempo ? Math.trunc(m.tempo) : "?", m.tempo ? "stron na godzinę" : "włącz stoper")}</div>
    <section class="stos"><h2>Ostatnie 14 dni</h2><div class="slupki" role="img" aria-label="Strony dziennie, ostatnie 14 dni: ${ost.map((k) => m.stronyDnia(k)).join(", ")}">${ost.map((k) => { const n = m.stronyDnia(k); return `<div><i class="${m.zaliczony(k) ? "jest" : n ? "" : "zero"}" style="height:${(n / maks) * 100}%"></i><span>${Number(k.slice(8))}</span></div>`; }).join("")}</div><p class="maly szary">Najwięcej: ${stron(maks === 1 && !ost.some((k) => m.stronyDnia(k)) ? 0 : maks)}. Zielony słupek to misja na 100%.</p></section>
    <section class="stos"><h2>Kalendarz ${rok}</h2><div class="rok" id="rok" role="img" aria-label="Dni z czytaniem w ${rok} roku: ${m.dniZWpisami.filter((k) => Dzien.rok(k) === rok).length}"><div>${kratki}</div></div></section>
    <section class="stos"><div class="rzad miedzy"><h2>Odznaki</h2><span class="szary">${od.filter((o) => o.jest).length} z ${od.length}</span></div><div class="lista">${[...od].sort((a, b) => b.jest - a.jest).map((o) => `<div class="rzad"><span class="${o.jest ? "napis" : "szary"}" style="display:grid;${o.jest ? "" : "opacity:.5"}">${ik("gwiazda")}</span><div class="rosnie"><p class="gruby">${o.nazwa}</p><p class="maly szary">${o.opis}</p></div>${o.jest ? `<span class="maly ok gruby">Zdobyta</span>` : ""}</div>`).join("")}</div></section>`;
}

// Ustawienia
function ustawienia() {
  const s = m.d.settings, wybrany = KOLORY.find((k) => k[0] === s.accent) ?? KOLORY[0], ciemne = ["dark", "night"].includes(document.documentElement.dataset.motyw);
  return `<h1>Ustawienia</h1>
    <section class="grupa"><h2>Wygląd</h2><div class="wiersze"><label>Motyw<select data-z="motyw">${opcje([["system", "Jak system"], ["light", "Jasny"], ["sepia", "Sepia"], ["dark", "Ciemny"], ["night", "Nocny"]], s.theme)}</select></label>
      ${wlacznik("auto-noc", "Nocny sam od 21:00 do 6:00", s.autoNight === true)}<div class="kolory" role="group" aria-label="Kolor: ${wybrany[1]}">${KOLORY.map((k) => `<button data-a="kolor" data-k="${k[0]}" aria-label="${k[1]}" aria-pressed="${k === wybrany}"><i style="background:${k[ciemne ? 3 : 2]}"></i></button>`).join("")}</div></div></section>
    <section class="grupa"><h2>Cele</h2><div class="wiersze"><label>Czytam po<input data-u="habitCue" value="${h(s.habitCue)}" placeholder="np. kolacji"></label>
      <label>Książek w roku<input data-u="yearGoal" ${cyfry} value="${h(s.yearGoal)}"></label>
      <label>Sobota i niedziela<select data-z="weekend">${opcje([[50, "Połowa celu"], [100, "Taki sam cel"], [150, "Półtora raza"], [200, "Dwa razy więcej"]], s.weekendPercent ?? 100)}</select></label>
      </div><p class="stopka">Jeden opuszczony dzień w tygodniu nie przerywa serii. Dzień wolny ustawisz, stukając w kratkę łańcucha.</p></section>
    <section class="grupa"><h2>Kopia danych</h2><div class="wiersze"><button class="p glowny" data-a="kopia">Zapisz kopię</button><button class="p" data-a="wczytaj-kopie">Wczytaj kopię</button></div>
      <p class="stopka">Wszystko jest zapisane tylko na tym telefonie. Ten sam plik działa na Macu, na iCloud Drive jest w folderze „Misja czytania” jako dane.json. Okładki nie są w kopii.</p></section>`;
}

// Rysowanie
const KARTY = [["dzis", "Dziś", dzis], ["biblioteka", "Biblioteka", biblioteka], ["statystyki", "Statystyki", statystyki], ["ustawienia", "Ustawienia", ustawienia]];
function rysuj(odGory = false) {
  motyw();
  const b = widok.ksiazka && m.ksiazka(widok.ksiazka), y = scrollY;
  ekran.innerHTML = b ? ksiazka(b) : KARTY.find((k) => k[0] === widok.karta)[2]();
  $("#karty").innerHTML = KARTY.map(([k, n]) => `<button data-a="karta" data-k="${k}" ${k === widok.karta ? 'aria-current="page"' : ""}>${ik(k)}${n}</button>`).join("");
  scrollTo(0, odGory ? 0 : y);
  const r = $("#rok"); if (r) r.scrollLeft = r.scrollWidth;
  tik();
  oglos();
}
function oglos() {
  const w = wydarzenia; wydarzenia = [];
  const k = w.find(([co]) => co === "ksiazka"), o = w.find(([co]) => co === "odznaka");
  if (k) pokazArkusz(`<h2 id="arkusz-tytul">Misja ukończona</h2><div style="display:grid;justify-items:center;gap:14px;padding:8px 0">${okladka(k[1], 150)}<h3>${h(k[1].title)}</h3><p class="szary">${stron(k[1].totalPages)}</p></div>${o ? `<p>Nowa odznaka: ${o[1].nazwa}</p>` : ""}<button class="p glowny szeroki" data-a="ksiazka" data-id="${h(k[1].id)}">Oceń i zapisz 3 lekcje</button><button class="p szeroki" data-a="zamknij">Zamknij</button>`);
  else if (o) powiedz(`Nowa odznaka: ${o[1].nazwa}`, true);
  else if (w.some(([co]) => co === "misja")) powiedz("Misja dnia na 100%", true);
}
let zegarDymka;
function powiedz(t, cofnij = false) {
  dymek.innerHTML = `<span>${h(t)}</span>${cofnij ? `<button data-a="cofnij">Cofnij</button>` : ""}`;
  dymek.classList.add("widac");
  clearTimeout(zegarDymka);
  zegarDymka = setTimeout(() => dymek.classList.remove("widac"), 5000);
}
function pokazArkusz(html) {
  arkusz.innerHTML = `<div class="stos" style="gap:16px">${html}</div>`;
  if (!arkusz.open) arkusz.showModal();
  arkusz.scrollTop = 0;
}
const zamknij = () => arkusz.open && arkusz.close();
function tik() {
  const e = $("#stoper");
  if (!e || m.d.timerStart == null) return;
  const s = Math.max(0, Math.floor((Date.now() - zeSwifta(m.d.timerStart)) / 1000)), d = (n) => String(n).padStart(2, "0");
  e.textContent = `${s >= 3600 ? Math.floor(s / 3600) + ":" : ""}${d(Math.floor((s % 3600) / 60))}:${d(s % 60)}`;
}

// Arkusze
function arkuszKsiazki(b) {
  const n = b ?? { id: noweId(), title: "", author: "", totalPages: "", startPage: "", status: m.aktywna ? "queue" : "reading", missionDays: 7 };
  pokazArkusz(`<div class="rzad miedzy"><h2 id="arkusz-tytul">${b ? "Edytuj książkę" : "Nowa książka"}</h2><button class="link" data-a="zamknij">Anuluj</button></div>
    <form class="wpis" data-f="isbn">${pole("ISBN z tyłu okładki", "isbn", b?.isbn, 'inputmode="numeric" maxlength="20" placeholder="978…"')}<button class="p">Szukaj</button></form>
    <p class="maly szary" id="isbn-wynik" role="status">${b ? "" : "Na iPhonie przytrzymaj pole i wybierz „Skanuj tekst”, żeby odczytać numer aparatem."}</p>
    <form class="stos" data-f="ksiazka" data-id="${h(n.id)}" data-nowa="${b ? "" : "1"}">${pole("Tytuł", "title", n.title, "required")}${pole("Autor", "author", n.author)}
      <div class="rzad">${pole("Liczba stron", "totalPages", n.totalPages || "", cyfry)}${pole("Zaczynam od strony", "startPage", n.startPage || "", cyfry + ' placeholder="0"')}</div>
      <div class="rzad">${pole("Ile dni na misję", "missionDays", n.missionDays, cyfry + " required")}<label class="rosnie">Status<select name="status">${opcje(Object.entries(STATUSY), n.status)}</select></label></div>
      <label>Początek misji<input type="date" name="missionStart" value="${h(n.missionStart ?? m.dzis)}"></label>
      <label>Okładka ze zdjęcia<input type="file" name="zdjecie" accept="image/*"></label><input type="hidden" name="okladka"><input type="hidden" name="isbn" value="${h(b?.isbn)}">
      <button class="p glowny">Zapisz książkę</button></form>${b ? `<button class="p usun" data-a="usun-ksiazke" data-id="${h(b.id)}">Usuń książkę</button>` : ""}`);
}
function arkuszDnia(k) {
  const b = m.aktywna, n = m.stronyDnia(k);
  pokazArkusz(`<div class="rzad miedzy"><h2 id="arkusz-tytul">${Dzien.ladnie(k, { weekday: "long", day: "numeric", month: "long" })}</h2><button class="link" data-a="zamknij">Zamknij</button></div>
    <p>${n ? `Przeczytane: ${stron(n)}.` : "Bez czytania."}${m.wolny(k) ? " Dzień wolny od misji." : ""}</p>
    ${b ? `<form class="wpis" data-f="dzien" data-d="${k}">${pole(`Dopisz strony: ${h(b.title)}`, "n", "", cyfry + " required")}<button class="p glowny">Dopisz</button></form>` : ""}
    <button class="p" data-a="wolny" data-d="${k}">${m.wolny(k) ? "Cofnij dzień wolny" : "Ustaw dzień wolny"}</button>`);
}
function zapytaj(tytul, opis, akcja, przycisk, id = "") {
  pokazArkusz(`<h2 id="arkusz-tytul">${h(tytul)}</h2><p>${h(opis)}</p><button class="p usun szeroki" data-a="${akcja}" data-id="${h(id)}">${h(przycisk)}</button><button class="p szeroki" data-a="zamknij">Anuluj</button>`);
}

// Pliki
async function zmniejsz(plik) {
  const obraz = await createImageBitmap(plik), w = 360, c = document.createElement("canvas");
  c.width = w; c.height = Math.round((obraz.height / obraz.width) * w);
  c.getContext("2d").drawImage(obraz, 0, 0, c.width, c.height);
  return c.toDataURL("image/jpeg", 0.8);
}
async function zapiszKopie() {
  const plik = new File([JSON.stringify(m.d, null, 2)], `Misja Czytaj kopia ${m.dzis}.json`, { type: "application/json" });
  if (iOS && navigator.canShare?.({ files: [plik] })) {
    try { await navigator.share({ files: [plik] }); } catch (e) { if (e.name !== "AbortError") powiedz("Nie udało się zapisać kopii."); }
    return;
  }
  const a = Object.assign(document.createElement("a"), { href: URL.createObjectURL(plik), download: plik.name });
  a.click();
  setTimeout(() => URL.revokeObjectURL(a.href), 10000);
}
let czekaKopia = null;
function wybierzKopie() {
  const p = Object.assign(document.createElement("input"), { type: "file", accept: ".json,application/json", hidden: true });
  document.body.append(p); // Safari gubi wybrany plik, gdy pola nie ma na stronie
  p.oncancel = () => p.remove();
  p.onchange = async () => { p.remove(); if (p.files[0]) przyjmijKopie(await p.files[0].text()); };
  p.click();
}
function przyjmijKopie(t) {
  let d = null;
  try { d = sprawdzDane(JSON.parse(t)); } catch { /* komunikat niżej */ }
  if (!d) return powiedz("To nie jest kopia Misji Czytaj.");
  czekaKopia = d;
  if (m.d.books.length) zapytaj("Zastąpić dane na telefonie?", `W kopii jest książek: ${d.books.length}, wpisów: ${d.logs.length}. Zastąpi to wszystko, co masz teraz w telefonie.`, "kopia-ok", "Zastąp dane");
  else AKCJE["kopia-ok"]();
}

// Stuknięcia
const AKCJE = {
  karta: (e) => { widok.karta = e.k; widok.ksiazka = null; rysuj(true); },
  ksiazka: (e) => { zamknij(); widok.ksiazka = e.id; widok.karta = "biblioteka"; rysuj(true); },
  wstecz: () => { widok.ksiazka = null; rysuj(true); },
  zamknij, dodaj: () => arkuszKsiazki(), edytuj: (e) => arkuszKsiazki(m.ksiazka(e.id)),
  cofnij: () => { m.cofnij(); rysuj(); powiedz("Cofnięte"); },
  plus: (e) => { const n = Number(e.n); m.dopisz(m.aktywna, m.dzis, n); powiedz(`Dopisane: ${stron(n)}`, true); rysuj(); },
  teraz: (e) => { m.czytajTeraz(m.ksiazka(e.id)); widok.ksiazka = null; widok.karta = "dzis"; rysuj(true); },
  dzien: (e) => arkuszDnia(e.d), wolny: (e) => { m.przelaczWolny(e.d); zamknij(); rysuj(); },
  stoper: () => { m.startStopera(); rysuj(true); }, "stoper-anuluj": () => { m.anulujStoper(); rysuj(); },
  "stoper-koniec": () => { const b = m.ksiazka(m.d.timerBook); if (!b) { m.anulujStoper(); return rysuj(); }
    pokazArkusz(`<h2 id="arkusz-tytul">Na której jesteś stronie?</h2><form class="stos" data-f="stoper">${pole(`Start był na stronie ${m.strona(b)}`, "n", "", cyfry + " required")}<button class="p glowny">Zapisz czytanie</button></form><button class="p" data-a="zamknij">Czytam dalej</button>`); },
  filtr: (e) => { widok.filtr = e.k; rysuj(); },
  ocena: (e) => { const b = m.ksiazka(e.id), n = Number(e.n); m.zmien(b.id, { rating: b.rating === n ? 0 : n }); rysuj(); },
  "krok-gotowy": (e) => { m.punkt(); m.zmien(e.id, { stepDone: true }); rysuj(); powiedz("Krok zrobiony", true); },
  "usun-notatke": (e) => { m.usunNotatke(e.id); rysuj(); powiedz("Notatka usunięta", true); },
  "usun-wpis": (e) => { m.usunWpis(e.id); rysuj(); powiedz("Wpis usunięty", true); },
  "usun-ksiazke": (e) => zapytaj("Usunąć książkę?", `„${m.ksiazka(e.id).title}” zniknie razem z historią i notatkami.`, "usun-na-pewno", "Usuń książkę", e.id),
  "usun-na-pewno": (e) => { m.usunKsiazke(e.id); zamknij(); widok.ksiazka = null; rysuj(true); powiedz("Książka usunięta", true); },
  kolor: (e) => { m.d.settings.accent = e.k; m.zapisz(); rysuj(); },
  kopia: zapiszKopie, "wczytaj-kopie": wybierzKopie,
  "kopia-ok": () => { if (!czekaKopia) return; m.punkt(); m.d = czekaKopia; czekaKopia = null; m.zapisz(); zamknij(); widok.karta = "dzis"; widok.ksiazka = null; rysuj(true); powiedz("Kopia wczytana", true); },
};
document.addEventListener("click", (e) => {
  if (e.target === arkusz) return zamknij();
  const p = e.target.closest("[data-a]");
  if (p) AKCJE[p.dataset.a]?.(p.dataset);
});

// Formularze
const FORMULARZE = {
  strona: (f, n) => {
    const b = m.ksiazka(f.dataset.id), teraz = m.strona(b);
    if (n === null) return powiedz("Wpisz numer strony.");
    if (n > b.totalPages) return powiedz(`Ta książka ma ${stron(b.totalPages)}.`);
    const najmniej = teraz - m.stronyDnia(m.dzis, b);
    if (n < najmniej) return powiedz(`Wcześniejsze dni kończą się na stronie ${najmniej}. Popraw je w historii książki.`);
    m.ustawStrone(b, n); document.activeElement?.blur(); powiedz(`Jesteś na stronie ${n}`, n !== teraz); rysuj();
  },
  "strony-ksiazki": (f, n) => { if (!n) return powiedz("Wpisz liczbę stron."); m.zapiszKsiazke({ ...m.ksiazka(f.dataset.id), totalPages: n }); rysuj(); },
  social: (f, n) => { m.ustawSocial(n ?? 0); rysuj(); },
  dzien: (f, n) => { const b = m.aktywna; if (!n || !b) return; m.dopisz(b, f.dataset.d, b.totalPages ? Math.min(n, b.totalPages - m.strona(b)) : n); zamknij(); powiedz("Dopisane", true); rysuj(); },
  stoper: (f, n) => {
    const b = m.ksiazka(m.d.timerBook);
    if (n === null || n < m.strona(b)) return powiedz(`Wpisz stronę od ${m.strona(b)} wzwyż.`);
    m.zakonczStoper(b.totalPages ? Math.min(n, b.totalPages) : n); zamknij(); rysuj();
  },
  notatka: (f) => { m.dodajNotatke(m.ksiazka(f.dataset.id), f.r.value, f.t.value, liczba(f.s.value)); rysuj(); powiedz("Notatka zapisana", true); },
  isbn: async (f) => {
    const isbn = czystyIsbn(f.isbn.value), wynik = $("#isbn-wynik"), k = $('[data-f="ksiazka"]');
    if (!poprawnyIsbn(isbn)) { wynik.textContent = "Ten numer się nie zgadza. ISBN ma 13 cyfr, starsze książki mają 10."; return; }
    wynik.textContent = "Szukam…";
    const r = await szukaj(isbn);
    if (!k.isConnected) return;
    k.elements.isbn.value = isbn;
    if (!r) { wynik.textContent = "Nie znalazłem tej książki. Wpisz dane poniżej."; return; }
    k.title.value = r.tytul; if (r.autor) k.author.value = r.autor; if (r.strony) k.totalPages.value = r.strony; if (r.okladka) k.okladka.value = r.okladka;
    wynik.textContent = r.strony ? `Znalazłem: ${r.tytul}` : "Znalazłem, ale bez liczby stron. Sprawdź ostatnią stronę książki.";
  },
  ksiazka: async (f) => {
    const p = f.elements, id = f.dataset.id, tytul = p.title.value.trim();
    if (!tytul) return powiedz("Wpisz tytuł.");
    const stara = m.ksiazka(id), stron = liczba(p.totalPages.value) ?? 0, start = liczba(p.startPage.value) ?? 0;
    if (stron && start >= stron && p.status.value !== "done") return powiedz("Strona początkowa musi być mniejsza niż liczba stron.");
    const b = { ...(stara ?? { id }), title: tytul, author: p.author.value.trim(), totalPages: stron, startPage: start, status: p.status.value, missionDays: Math.min(365, Math.max(1, liczba(p.missionDays.value) ?? 7)) };
    if (p.isbn.value) b.isbn = p.isbn.value;
    if (p.missionStart.value) b.missionStart = p.missionStart.value;
    let nowa = p.okladka.value;
    if (p.zdjecie.files[0]) { try { nowa = await zmniejsz(p.zdjecie.files[0]); } catch { return powiedz("Nie udało się odczytać zdjęcia."); } }
    if (nowa) { okladki[id] = nowa; if (!doPamieci(KLUCZ_OKLADEK, okladki)) delete okladki[id]; }
    m.zapiszKsiazke(b); zamknij(); rysuj(); navigator.storage?.persist?.();
  },
};
document.addEventListener("submit", (e) => {
  e.preventDefault();
  const f = e.target;
  FORMULARZE[f.dataset.f]?.(f, f.elements.n ? liczba(f.elements.n.value) : null);
});

// Pola, które zapisują się same
document.addEventListener("input", (e) => {
  const p = e.target, { w, u, id } = p.dataset;
  if (p.id === "szukaj") { widok.szukaj = p.value; $("#polka").innerHTML = polka(); }
  if (w === "lessons") { const l = [...document.querySelectorAll('[data-w="lessons"]')].map((x) => x.value.trim()).filter(Boolean); m.zmien(id, { lessons: l.length ? l : undefined }); }
  else if (w === "step") m.zmien(id, { step: p.value.trim() || undefined, stepDone: undefined });
  else if (w) m.zmien(id, { [w]: p.value || undefined });
  if (u === "habitCue") { const t = p.value.trim(); if (t) m.d.settings.habitCue = t; else delete m.d.settings.habitCue; m.zapisz(); }
  if (u === "yearGoal" && liczba(p.value)) { m.d.settings.yearGoal = liczba(p.value); m.zapisz(); }
});
document.addEventListener("change", (e) => {
  const p = e.target, { z, id } = p.dataset, s = m.d.settings;
  if (p.dataset.w === "step") rysuj();
  if (!z) return;
  if (z === "status") m.ustawStatus(m.ksiazka(id), p.value);
  if (z === "krok") m.zmien(id, { stepDone: p.checked });
  if (z === "weekend") m.ustawWeekend(Number(p.value));
  if (z === "motyw") { s.theme = p.value; if (p.value !== "night") delete s.autoNight; m.zapisz(); }
  if (z === "auto-noc") { if (p.checked) s.autoNight = true; else delete s.autoNight; m.zapisz(); }
  rysuj();
});
document.addEventListener("error", (e) => { if (e.target.tagName === "IMG") e.target.remove(); }, true);

// Nowy dzień, powrót do aplikacji i zmiany w drugim oknie
let ostatni = m.dzis;
const odswiez = () => { motyw(); if (ostatni !== m.dzis && !arkusz.open) { ostatni = m.dzis; rysuj(); } };
setInterval(tik, 1000);
setInterval(odswiez, 30000);
document.addEventListener("visibilitychange", () => { if (!document.hidden) { odswiez(); tik(); } });
ciemnySystem.addEventListener("change", motyw);
addEventListener("storage", (e) => { if (e.key === KLUCZ) { m.d = wczytaj(); if (!arkusz.open) rysuj(); } });

rysuj();
if (popup) powiedz(popup);
// Na podglądzie lokalnym bez pamięci podręcznej, żeby każdą zmianę było widać od razu.
if ("serviceWorker" in navigator && location.hostname !== "localhost") navigator.serviceWorker.register("sw.js").catch(() => {});
