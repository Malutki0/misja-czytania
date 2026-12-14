// Logika misji. Te same zasady i ten sam format danych co w Model.swift,
// dzięki temu plik kopii z Maca wczytuje się na telefonie i odwrotnie.

const DNI = ["pn", "wt", "śr", "cz", "pt", "sb", "nd"];
const EPOKA_APPLE = 978307200; // Swift zapisuje daty jako sekundy od 1.01.2001

const dwa = (n) => String(n).padStart(2, "0");
const utc = (k) => new Date(k + "T12:00:00Z");

export const Dzien = {
  klucz: (d) => `${d.getFullYear()}-${dwa(d.getMonth() + 1)}-${dwa(d.getDate())}`,
  dzis: () => Dzien.klucz(new Date()),
  dodaj(k, n) {
    const d = utc(k);
    d.setUTCDate(d.getUTCDate() + n);
    return d.toISOString().slice(0, 10);
  },
  miedzy: (a, b) => Math.round((utc(b) - utc(a)) / 86400000),
  nrDnia: (k) => (utc(k).getUTCDay() + 6) % 7, // 0 to poniedziałek
  krotko: (k) => DNI[Dzien.nrDnia(k)],
  tydzien(k) {
    const pn = Dzien.dodaj(k, -Dzien.nrDnia(k));
    return DNI.map((_, i) => Dzien.dodaj(pn, i));
  },
  // Rok i numer tygodnia według ISO: decyduje czwartek.
  kluczTygodnia(k) {
    const cz = Dzien.tydzien(k)[3];
    return `${cz.slice(0, 4)}-${Math.floor(Dzien.miedzy(cz.slice(0, 4) + "-01-01", cz) / 7) + 1}`;
  },
  ladnie: (k, opcje = { day: "numeric", month: "long" }) =>
    new Intl.DateTimeFormat("pl-PL", { ...opcje, timeZone: "UTC" }).format(utc(k)),
  rok: (k) => Number((k || "").slice(0, 4)) || 0,
};

export const swiftTeraz = () => Date.now() / 1000 - EPOKA_APPLE;
export const zeSwifta = (s) => new Date((s + EPOKA_APPLE) * 1000);
export const noweId = () => crypto.randomUUID().toUpperCase();
const suma = (t, f) => t.reduce((s, x) => s + f(x), 0);
const minuty = (s) => Math.max(1, Math.trunc((s.end - s.start) / 60));

export const STATUSY = {
  reading: "Czytam", queue: "W kolejce", done: "Przeczytana", paused: "Odłożona", wishlist: "Lista życzeń",
};

const USTAWIENIA = {
  eveningReminder: true, eveningHour: 20, eveningMinute: 30, morningReminder: true, morningHour: 7, morningMinute: 30,
  yearGoal: 24, sound: true, theme: "system", accent: "pomarancz", focusShortcut: false, seenBadges: [],
};

export function pusteDane() {
  return { books: [], logs: [], notes: [], sessions: [], social: {}, freeDays: [], settings: { ...USTAWIENIA, seenBadges: [] } };
}

const calkowita = (x) => Number.isInteger(x);
const tekst = (x) => typeof x === "string";
const dzienOk = (x) => tekst(x) && /^\d{4}-\d{2}-\d{2}$/.test(x) && !isNaN(utc(x));

// Zwraca dane gotowe do użycia albo null, gdy plik nie jest kopią Misji Czytaj.
export function sprawdzDane(d) {
  if (!d || typeof d !== "object" || !Array.isArray(d.books) || !Array.isArray(d.logs)) return null;
  const ksiazkaOk = (b) => b && tekst(b.id) && tekst(b.title) && tekst(b.author) && calkowita(b.totalPages) && calkowita(b.startPage)
    && calkowita(b.missionDays) && b.status in STATUSY && (b.missionStart == null || dzienOk(b.missionStart));
  const wpisOk = (l) => l && tekst(l.id) && tekst(l.bookID) && dzienOk(l.day) && calkowita(l.pages) && calkowita(l.target);
  if (!d.books.every(ksiazkaOk) || !d.logs.every(wpisOk)) return null;
  const notatkaOk = (n) => n && tekst(n.id) && tekst(n.bookID) && tekst(n.text) && dzienOk(n.created);
  const sesjaOk = (s) => s && tekst(s.bookID) && Number.isFinite(s.start) && Number.isFinite(s.end) && calkowita(s.pages);
  if (!(d.notes ?? []).every(notatkaOk) || !(d.sessions ?? []).every(sesjaOk)) return null;
  const s = { ...USTAWIENIA, ...(d.settings ?? {}) };
  return {
    ...d, notes: d.notes ?? [], sessions: d.sessions ?? [], social: d.social ?? {},
    freeDays: (d.freeDays ?? []).filter(dzienOk), settings: { ...s, seenBadges: [...(s.seenBadges ?? [])] },
  };
}

export class Misja {
  // `zdarzenie` dostaje: "misja", "ksiazka" (z książką), "odznaka" (z odznaką)
  constructor(dane, { dzis = Dzien.dzis, zapisz = () => {}, zdarzenie = () => {} } = {}) {
    Object.assign(this, { d: dane, dzisFn: dzis, zapiszFn: zapisz, zdarzenie, cofanie: [] });
  }
  get dzis() { return this.dzisFn(); }
  zapisz() { this.zapiszFn(this.d); }
  punkt() {
    this.cofanie.push(JSON.stringify(this.d));
    if (this.cofanie.length > 30) this.cofanie.shift();
  }
  cofnij() {
    if (!this.cofanie.length) return;
    this.d = JSON.parse(this.cofanie.pop());
    this.zapisz();
  }

  // Postęp
  ksiazka(id) { return this.d.books.find((b) => b.id === id); }
  get aktywna() { return this.d.books.find((b) => b.status === "reading"); }
  get kolejka() { return this.d.books.filter((b) => b.status === "queue"); }
  wpisy(b) { return this.d.logs.filter((l) => l.bookID === b.id).sort((x, y) => (x.day < y.day ? 1 : -1)); }
  notatki(b) { return this.d.notes.filter((n) => n.bookID === b.id).sort((x, y) => (x.created < y.created ? 1 : -1)); }
  przeczytane(b) { return suma(this.d.logs.filter((l) => l.bookID === b.id), (l) => l.pages); }
  strona(b) {
    const p = b.startPage + this.przeczytane(b);
    return b.totalPages > 0 ? Math.min(b.totalPages, p) : p;
  }
  postep(b) { return b.totalPages > 0 ? this.strona(b) / b.totalPages : 0; }
  stronyDnia(dzien, b) { return suma(this.d.logs.filter((l) => l.day === dzien && (!b || l.bookID === b.id)), (l) => l.pages); }

  // Misja
  wolny(k) { return this.d.freeDays.includes(k); }
  get rowneDni() { return (this.d.settings.weekendPercent ?? 100) === 100; }
  waga(k) { return Dzien.nrDnia(k) >= 5 ? Math.max(1, this.d.settings.weekendPercent ?? 100) : 100; }
  cel(strony, k, dni) {
    const razem = suma(dni, (x) => this.waga(x));
    return razem > 0 ? Math.floor((strony * this.waga(k) + razem - 1) / razem) : strony;
  }
  dniMisji(b) {
    const out = [];
    let k = b.missionStart ?? this.dzis;
    for (let i = 0; out.length < b.missionDays && i < 400; i++) {
      if (!this.wolny(k)) out.push(k);
      k = Dzien.dodaj(k, 1);
    }
    return out;
  }
  misja(b, k = this.dzis) {
    if (!(b.totalPages > 0)) return null;
    const start = b.missionStart ?? k;
    const dni = this.dniMisji(b);
    const koniec = dni.at(-1) ?? start;
    const granica = k > start ? k : start;
    const przedtem = suma(this.d.logs.filter((l) => l.bookID === b.id && l.day < granica), (l) => l.pages);
    const zostalo = Math.max(0, b.totalPages - b.startPage - przedtem);
    const odStrony = Math.min(b.totalPages, b.startPage + przedtem);
    const m = { koniec, przedStartem: false, poTerminie: false, dzienWolny: false };
    if (k < start) {
      const cel = this.cel(zostalo, dni[0] ?? start, dni);
      return { ...m, nr: -1, zostaloDni: b.missionDays, cel, przedStartem: true, doStrony: Math.min(b.totalPages, odStrony + cel) };
    }
    if (this.wolny(k)) {
      return { ...m, nr: Dzien.miedzy(start, k), zostaloDni: dni.filter((x) => x > k).length, cel: 0, dzienWolny: true, doStrony: odStrony };
    }
    const przed = dni.filter((x) => x >= k);
    const cel = this.cel(zostalo, k, przed);
    const i = dni.indexOf(k);
    return { ...m, nr: i < 0 ? dni.length : i, zostaloDni: Math.max(1, przed.length), cel, poTerminie: k > koniec, doStrony: Math.min(b.totalPages, odStrony + cel) };
  }
  rozdzial(b, strona) {
    return (b.chapters ?? []).filter((c) => c.page <= strona).sort((x, y) => y.page - x.page)[0];
  }

  // Seria, z jednym darmowym zamrożeniem na tydzień
  zaliczony(k) {
    const w = this.d.logs.filter((l) => l.day === k);
    if (!w.length) return false;
    const cel = Math.max(...w.map((l) => l.target));
    return cel > 0 && suma(w, (l) => l.pages) >= cel;
  }
  get pierwszyDzien() { return this.d.logs.reduce((m, l) => (m === null || l.day < m ? l.day : m), null); }
  get dniZWpisami() { return [...new Set(this.d.logs.map((l) => l.day))].sort(); }
  seria() {
    const pierwszy = this.pierwszyDzien;
    let k = this.zaliczony(this.dzis) ? this.dzis : Dzien.dodaj(this.dzis, -1);
    let dni = 0;
    const zamrozone = [];
    const tygodnie = new Set();
    for (let i = 0; i < 3000; i++) {
      const t = Dzien.kluczTygodnia(k);
      if (this.zaliczony(k)) dni++;
      else if (this.wolny(k)) { /* dzień wolny nie przerywa serii */ }
      else if (!tygodnie.has(t) && (dni > 0 || this.zaliczony(Dzien.dodaj(k, -1)))) { tygodnie.add(t); zamrozone.push(k); }
      else break;
      k = Dzien.dodaj(k, -1);
      if (pierwszy === null || k < pierwszy) break;
    }
    return { dni, zamrozone };
  }
  get najdluzszaSeria() {
    let best = 0, ciag = 0, prev = null;
    for (const k of this.dniZWpisami) {
      if (!this.zaliczony(k)) continue;
      ciag = prev !== null && Dzien.miedzy(prev, k) <= 2 ? ciag + 1 : 1;
      best = Math.max(best, ciag);
      prev = k;
    }
    return Math.max(best, this.seria().dni);
  }
  get glosy() { return this.dniZWpisami.filter((k) => this.zaliczony(k)).length; }
  get wczorajPrzerwa() {
    const w = Dzien.dodaj(this.dzis, -1), p = this.pierwszyDzien;
    return p !== null && w >= p && !this.zaliczony(w) && !this.wolny(w) && !this.zaliczony(this.dzis) && !this.wolny(this.dzis) && !!this.aktywna;
  }
  get kroki() { return this.d.books.filter((b) => b.step && b.stepDone !== true); }

  // Statystyki
  stronyZ(dni) {
    const od = Dzien.dodaj(this.dzis, -(dni - 1));
    return suma(this.d.logs.filter((l) => l.day >= od && l.day <= this.dzis), (l) => l.pages);
  }
  get tempo() {
    const s = this.d.sessions.filter((x) => x.pages > 0);
    return s.length ? suma(s, (x) => x.pages) / (suma(s, minuty) / 60) : null;
  }
  ileZostalo(b) {
    const t = this.tempo;
    if (!t || !(b.totalPages > 0)) return null;
    const m = Math.trunc(((b.totalPages - this.strona(b)) / t) * 60);
    return m >= 60 ? `${Math.trunc(m / 60)} h ${m % 60} min` : `${m} min`;
  }
  get wTymRoku() { return this.d.books.filter((b) => b.status === "done" && Dzien.rok(b.finishedOn) === Dzien.rok(this.dzis)); }
  get prognozaRoku() {
    const g = this.d.books.filter((b) => b.status === "done" && b.totalPages > 0);
    const srednia = g.length ? suma(g, (b) => b.totalPages) / g.length : 300;
    return Math.round(((this.stronyZ(30) / 30) * 365) / srednia);
  }
  get odznaki() {
    const { books, logs, sessions, notes, settings } = this.d;
    const gotowe = books.filter((b) => b.status === "done");
    const naDzien = {};
    for (const l of logs) naDzien[l.day] = (naDzien[l.day] ?? 0) + l.pages;
    const mies = this.dzis.slice(0, 7), seria = this.najdluzszaSeria;
    const przed = gotowe.some((b) => b.missionStart && b.finishedOn && b.finishedOn < (this.dniMisji(b).at(-1) ?? ""));
    const o = (id, nazwa, opis, jest) => ({ id, nazwa, opis, jest });
    return [
      o("pierwsza", "Pierwsza misja", "Ukończ pierwszą książkę", gotowe.length > 0),
      o("seria7", "Tydzień ognia", "7 dni z rzędu z misją na 100%", seria >= 7),
      o("seria30", "Miesiąc ognia", "30 dni z rzędu", seria >= 30),
      o("sto", "Setka", "100 stron jednego dnia", Math.max(0, ...Object.values(naDzien)) >= 100),
      o("tysiac", "Tysiąc stron", "Przeczytaj w aplikacji 1000 stron", suma(logs, (l) => l.pages) >= 1000),
      o("piec", "Pięć w miesiąc", "5 książek w jednym miesiącu", gotowe.filter((b) => (b.finishedOn ?? "").startsWith(mies)).length >= 5),
      o("przed", "Przed czasem", "Skończ misję przed terminem", przed),
      o("ranny", "Ranny ptaszek", "Czytaj przed 7:00 (stoper)", sessions.some((s) => zeSwifta(s.start).getHours() < 7)),
      o("nocny", "Nocny marek", "Czytaj po 23:00 (stoper)", sessions.some((s) => zeSwifta(s.end).getHours() >= 23)),
      o("cytaty", "Kolekcjoner", "Zapisz 10 cytatów", notes.filter((n) => n.kind === "quote").length >= 10),
      o("piecksiazek", "Półka pięciu", "5 przeczytanych książek", gotowe.length >= 5),
      o("rok", "Cel roku", "Zrealizuj roczny cel książek", settings.yearGoal > 0 && this.wTymRoku.length >= settings.yearGoal),
    ];
  }
  sprawdzOdznaki() {
    for (const o of this.odznaki) {
      if (o.jest && !this.d.settings.seenBadges.includes(o.id)) {
        this.d.settings.seenBadges.push(o.id);
        this.zdarzenie("odznaka", o);
      }
    }
  }
  get wyzwania() {
    const tydz = Dzien.tydzien(this.dzis);
    const w = this.d.logs.filter((l) => tydz.includes(l.day));
    let ciag = 0, maks = 0;
    for (const k of tydz) { ciag = this.zaliczony(k) ? ciag + 1 : 0; maks = Math.max(maks, ciag); }
    const ses = this.d.sessions.filter((s) => tydz.includes(Dzien.klucz(zeSwifta(s.start))));
    const q = (id, nazwa, jest, cel, jedn = "") => ({ id, nazwa, postep: jest / cel, opis: `${jest}/${cel}${jedn}` });
    const pula = [
      q("150", "Przeczytaj 150 stron w tym tygodniu", suma(w, (l) => l.pages), 150),
      q("5dni", "Czytaj 5 dni w tym tygodniu", new Set(w.map((l) => l.day)).size, 5),
      q("3zrzedu", "3 dni z rzędu z misją na 100%", maks, 3),
      q("rano", "20 stron przed 9:00 (stoper)", suma(ses.filter((s) => zeSwifta(s.start).getHours() < 9), (s) => s.pages), 20),
      q("sesja", "Jedna sesja dłuższa niż 45 minut", Math.max(0, ...ses.map(minuty)), 45, " min"),
      q("notatki", "Zapisz 3 cytaty albo myśli", this.d.notes.filter((n) => tydz.includes(n.created)).length, 3),
      q("social", "3 dni z social mediami do 60 minut", tydz.filter((k) => (this.d.social[k] ?? 999) <= 60).length, 3),
      q("misje", "Misja dnia na 100% przez 4 dni", tydz.filter((k) => this.zaliczony(k)).length, 4),
    ];
    const nr = Number(Dzien.kluczTygodnia(this.dzis).split("-")[1]);
    return [0, 3, 6].map((i) => pula[(nr + i) % pula.length]);
  }
  get cytatDnia() {
    const c = this.d.notes.filter((n) => n.kind === "quote");
    if (!c.length) return null;
    const n = c[((Dzien.miedzy("2026-01-01", this.dzis) % c.length) + c.length) % c.length];
    const b = this.ksiazka(n.bookID);
    return b ? { n, b } : null;
  }

  // Akcje
  ustawStrone(b, strona) {
    const roznica = strona - this.strona(b);
    if (roznica > 0) return this.dopisz(b, this.dzis, roznica);
    if (roznica === 0) return;
    const bylo = this.zaliczony(this.dzis);
    this.punkt();
    const i = this.d.logs.findIndex((l) => l.bookID === b.id && l.day === this.dzis);
    if (i >= 0) {
      this.d.logs[i].pages = Math.max(0, this.d.logs[i].pages + roznica);
      if (this.d.logs[i].pages === 0) this.d.logs.splice(i, 1);
    }
    this.poZmianie(b.id, bylo);
  }
  dopisz(b, dzien, strony) {
    if (!(strony > 0)) return;
    this.punkt();
    const bylo = this.zaliczony(dzien);
    const cel = this.misja(b, dzien)?.cel ?? 0;
    const w = this.d.logs.find((l) => l.bookID === b.id && l.day === dzien);
    if (w) w.pages += strony;
    else this.d.logs.push({ id: noweId(), day: dzien, bookID: b.id, pages: strony, target: cel });
    this.poZmianie(b.id, bylo, dzien);
  }
  usunWpis(id) {
    const w = this.d.logs.find((l) => l.id === id);
    if (!w) return;
    this.punkt();
    this.d.logs = this.d.logs.filter((l) => l.id !== id);
    this.poZmianie(w.bookID, true);
  }
  poZmianie(id, bylo, dzien = this.dzis) {
    this.odswiezStatus(id);
    if (!bylo && dzien === this.dzis && this.zaliczony(dzien)) this.zdarzenie("misja");
    this.sprawdzOdznaki();
    this.zapisz();
  }
  nastepna() {
    const n = this.d.books.find((b) => b.status === "queue");
    if (n) { n.status = "reading"; n.missionStart = Dzien.dodaj(this.dzis, 1); }
  }
  odswiezStatus(id) {
    const b = this.ksiazka(id);
    if (!b || !(b.totalPages > 0)) return;
    const koniec = this.strona(b) >= b.totalPages;
    if (koniec && b.status !== "done") {
      const czytana = b.status === "reading";
      b.status = "done";
      b.finishedOn = this.dzis;
      this.zdarzenie("ksiazka", b);
      if (czytana) this.nastepna();
    } else if (!koniec && b.status === "done") {
      b.status = this.aktywna ? "queue" : "reading";
      delete b.finishedOn;
    }
  }
  czytajTeraz(b) {
    this.punkt();
    for (const x of this.d.books) if (x.status === "reading") x.status = "queue";
    b.status = "reading";
    b.missionStart = this.dzis;
    this.d.books = [b, ...this.d.books.filter((x) => x !== b)];
    this.zapisz();
  }
  ustawStatus(b, s) {
    if (s === "reading") return this.czytajTeraz(b);
    this.punkt();
    b.status = s;
    if (s === "done" && !b.finishedOn) b.finishedOn = this.dzis;
    if (!this.aktywna) this.nastepna();
    this.zapisz();
  }
  // Nowa książka albo zmieniona kopia istniejącej
  zapiszKsiazke(nowa) {
    this.punkt();
    const b = { ...nowa };
    b.addedOn ??= this.dzis;
    if (b.status === "done" && this.przeczytane(b) === 0) b.startPage = b.totalPages;
    if (b.status === "reading") {
      for (const x of this.d.books) if (x.status === "reading" && x.id !== b.id) x.status = "queue";
      b.missionStart ??= this.dzis;
    }
    const i = this.d.books.findIndex((x) => x.id === b.id);
    if (i >= 0) this.d.books[i] = b;
    else {
      if (!this.aktywna && b.status === "queue") { b.status = "reading"; b.missionStart = this.dzis; }
      this.d.books.push(b);
    }
    this.odswiezStatus(b.id);
    this.sprawdzOdznaki();
    this.zapisz();
  }
  zmien(id, zmiany) {
    const b = this.ksiazka(id);
    if (!b) return;
    for (const [k, v] of Object.entries(zmiany)) if (v === undefined) delete b[k]; else b[k] = v;
    this.zapisz();
  }
  usunKsiazke(id) {
    this.punkt();
    this.d.books = this.d.books.filter((b) => b.id !== id);
    for (const t of ["logs", "notes", "sessions"]) this.d[t] = this.d[t].filter((x) => x.bookID !== id);
    if (this.d.timerBook === id) { delete this.d.timerStart; delete this.d.timerBook; }
    this.zapisz();
  }
  dodajNotatke(b, rodzaj, tresc, strona) {
    const t = tresc.trim();
    if (!t) return;
    this.punkt();
    const n = { id: noweId(), bookID: b.id, kind: rodzaj, text: t, created: this.dzis };
    if (strona > 0) n.page = strona;
    this.d.notes.push(n);
    this.sprawdzOdznaki();
    this.zapisz();
  }
  usunNotatke(id) { this.punkt(); this.d.notes = this.d.notes.filter((n) => n.id !== id); this.zapisz(); }
  przelaczWolny(k) {
    this.punkt();
    this.d.freeDays = this.wolny(k) ? this.d.freeDays.filter((x) => x !== k) : [...this.d.freeDays, k];
    this.zapisz();
  }
  ustawSocial(min) {
    if (min > 0) this.d.social[this.dzis] = min; else delete this.d.social[this.dzis];
    this.zapisz();
  }
  ustawWeekend(p) {
    if (p === 100) delete this.d.settings.weekendPercent; else this.d.settings.weekendPercent = p;
    const b = this.aktywna, m = b && this.misja(b);
    const w = b && this.d.logs.find((l) => l.bookID === b.id && l.day === this.dzis);
    if (m && w) w.target = m.cel;
    this.zapisz();
  }
  startStopera() {
    if (!this.aktywna) return;
    this.d.timerStart = swiftTeraz();
    this.d.timerBook = this.aktywna.id;
    this.zapisz();
  }
  anulujStoper() { delete this.d.timerStart; delete this.d.timerBook; this.zapisz(); }
  zakonczStoper(strona) {
    const { timerStart: start, timerBook: id } = this.d;
    const b = this.ksiazka(id);
    delete this.d.timerStart;
    delete this.d.timerBook;
    if (!b || start == null) return this.zapisz();
    const strony = Math.max(0, strona - this.strona(b));
    this.d.sessions.push({ id: noweId(), bookID: id, start, end: swiftTeraz(), pages: strony });
    if (strony > 0) this.dopisz(b, this.dzis, strony);
    else { this.sprawdzOdznaki(); this.zapisz(); }
  }
}
