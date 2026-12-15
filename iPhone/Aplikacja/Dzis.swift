import SwiftUI
import UserNotifications

struct DzisEkran: View {
    @EnvironmentObject var store: Store
    @Binding var karta: Int
    @State private var strona = ""
    @State private var komunikat: String?
    @State private var nowaKsiazka = false
    @State private var wczytaj = false
    @State private var wybranyDzien: String?
    @State private var dopisz = ""
    @State private var koniecStopera = false
    @State private var stronaStopera = ""
    @State private var zgoda: UNAuthorizationStatus = .authorized
    @FocusState private var pole: Bool

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    if zgoda == .notDetermined || zgoda == .denied { kartaZgody }
                    if let blad = store.loadError { Karta { Text(blad).foregroundStyle(.red) } }
                    if store.books.isEmpty { pustyStart } else {
                        if store.timerStart != nil { kartaStopera }
                        if let b = store.activeBook { kartaMisji(b) } else { brakMisji }
                        lancuch
                        if !store.openSteps.isEmpty { kroki }
                        wyzwania
                        if let (n, b) = store.quoteOfTheDay { cytat(n, b) }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 30)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Color.tlo)
            .navigationTitle(Day.capitalized(Day.pretty(Day.today, "EEEE, d MMMM")))
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { seria }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Gotowe") { pole = false }
                }
            }
            .dymek($komunikat, cofnij: store.canUndo ? { store.undo() } : nil)
            .sheet(isPresented: $nowaKsiazka) { FormularzKsiazki(edytowana: nil) }
            .fileImporter(isPresented: $wczytaj, allowedContentTypes: [.json]) { wynik in
                if case let .success(url) = wynik { komunikat = Kopia.wczytaj(url, store) }
            }
            .alert("Na której jesteś stronie?", isPresented: $koniecStopera) {
                TextField("Strona", text: $stronaStopera).keyboardType(.numberPad)
                Button("Zapisz") { store.stopTimer(atPage: Int(stronaStopera)); stronaStopera = "" }
                Button("Czytam dalej", role: .cancel) {}
            } message: {
                if let b = store.book(store.timerBook ?? UUID()) { Text("Zaczynałeś na stronie \(store.currentPage(b)).") }
            }
            .sheet(item: Binding(get: { wybranyDzien.map(WybranyDzien.init) }, set: { wybranyDzien = $0?.id })) { d in
                arkuszDnia(d.id).presentationDetents([.height(300)])
            }
            .task { await sprawdzZgode() }
            .onChange(of: store.newBadge?.id) { _, id in
                if let b = store.newBadge, id != nil { komunikat = "Nowa odznaka: \(b.title)" }
            }
        }
    }

    // MARK: Części ekranu

    private var seria: some View {
        let n = store.streak
        return HStack(spacing: 4) {
            Image(systemName: "flame.fill")
            Text(Odmiana.dni(n)).monospacedDigit()
        }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(n > 0 ? Color.akcent : Color.drugi)
            .padding(.horizontal, 12).padding(.vertical, 6)
            .background(Color.karta, in: Capsule())
            .accessibilityLabel("Seria: \(Odmiana.dni(n))")
    }

    private var kartaZgody: some View {
        Karta {
            Label("Pytanie wieczorem", systemImage: "bell.badge").font(.headline)
            Text("Wieczorem na ekranie blokady zapytam, ile dziś przeczytałeś. Przytrzymasz powiadomienie i wpiszesz strony bez otwierania aplikacji.")
                .font(.subheadline).foregroundStyle(Color.drugi)
            if zgoda == .denied {
                Button("Otwórz ustawienia iPhone'a") {
                    if let u = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(u) }
                }.buttonStyle(.drugi)
            } else {
                Button("Włącz powiadomienia") { Notifier.requestPermission { _ in Task { await sprawdzZgode() } } }
                    .buttonStyle(.glowny)
            }
        }
    }

    private var pustyStart: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Wybierz pierwszą książkę").font(.szeryf(.title2))
            Text("Podzielę ją na dni i codziennie powiem, do której strony czytać.").foregroundStyle(Color.drugi)
            Button("Dodaj książkę") { nowaKsiazka = true }.buttonStyle(.glowny)
            Button("Wczytaj kopię z Maca") { wczytaj = true }.buttonStyle(.drugi)
        }
        .padding(.top, 8)
    }

    private var brakMisji: some View {
        Karta {
            Text("Nie masz aktywnej misji").font(.szeryf(.title3))
            Text("Dodaj książkę albo wybierz jedną z biblioteki.").foregroundStyle(Color.drugi)
            Button("Dodaj książkę") { nowaKsiazka = true }.buttonStyle(.glowny)
        }
    }

    private func opis(_ b: Book, _ m: Store.Mission) -> String {
        if m.notStarted { return "Start \(Day.pretty(b.missionStart ?? Day.today)), koniec \(Day.pretty(m.endDay))" }
        if m.isFreeDay { return "Dzień wolny. Zostało \(Odmiana.dni(m.readingDaysLeft)) misji" }
        if m.overdue { return "Po terminie, koniec był \(Day.pretty(m.endDay))" }
        return "Dzień \(m.dayIndex + 1) z \(b.missionDays), koniec \(Day.pretty(m.endDay))"
    }

    @ViewBuilder
    private func kartaMisji(_ b: Book) -> some View {
        let m = store.mission(for: b)
        Karta(odstep: 18) {
            NavigationLink(value: b.id) {
                HStack(alignment: .top, spacing: 16) {
                    Okladka(book: b, szerokosc: 76)
                    VStack(alignment: .leading, spacing: 5) {
                        Text(b.title).font(.szeryf(.title3)).foregroundStyle(Color.tekst).multilineTextAlignment(.leading)
                        Text(b.author).font(.subheadline).foregroundStyle(Color.drugi)
                        if let m { Text(opis(b, m)).font(.footnote).foregroundStyle(Color.drugi).padding(.top, 2) }
                    }
                    Spacer(minLength: 0)
                }
            }
            .buttonStyle(.plain)

            if let m {
                let dzis = store.pages(on: Day.today, book: b)
                HStack(spacing: 20) {
                    Pierscien(wartosc: m.notStarted || m.isFreeDay || m.target == 0 ? 0 : Double(dzis) / Double(m.target)) {
                        if m.isFreeDay {
                            Image(systemName: "cup.and.saucer.fill").font(.title).foregroundStyle(Color.drugi)
                        } else if m.notStarted {
                            Text("jutro").font(.headline)
                        } else {
                            VStack(spacing: 0) {
                                Text("\(dzis)").font(.system(size: 36, weight: .bold, design: .rounded)).monospacedDigit()
                                Text("z \(m.target)").font(.footnote).foregroundStyle(Color.drugi)
                            }
                        }
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        if m.isFreeDay {
                            Text("Dziś masz wolne").font(.headline)
                            Button("Cofnij dzień wolny") { store.toggleFreeDay(Day.today) }.font(.subheadline.weight(.semibold))
                        } else if m.notStarted {
                            Text("\(Odmiana.stron(m.target)) dziennie").font(.headline)
                            Button("Zacznij już dziś") { store.startNow(b) }.font(.subheadline.weight(.semibold))
                        } else if dzis >= m.target {
                            Text("Misja dnia na 100%").font(.headline).foregroundStyle(Color.sukces)
                            Text("Jutro kolejna kratka.").font(.subheadline).foregroundStyle(Color.drugi)
                        } else {
                            Text("Dziś do strony \(m.targetPage)").font(.szeryf(.title3))
                            if let r = store.chapter(b, at: m.targetPage) {
                                Text("Rozdział: \(r.title)").font(.subheadline).foregroundStyle(Color.drugi)
                            }
                            Text("Jeszcze \(Odmiana.stron(m.target - dzis))").font(.subheadline).foregroundStyle(Color.drugi)
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Strona \(store.currentPage(b)) z \(b.totalPages)")
                        Spacer()
                        Text("\(Int(store.progress(b) * 100))%").fontWeight(.semibold).monospacedDigit()
                    }
                    .font(.subheadline)
                    Pasek(wartosc: store.progress(b))
                    if let czas = store.timeLeft(b) {
                        Text("Do końca około \(czas) czytania").font(.footnote).foregroundStyle(Color.drugi)
                    }
                }

                HStack(spacing: 10) {
                    TextField("Jestem na stronie \(store.currentPage(b))", text: $strona)
                        .keyboardType(.numberPad)
                        .focused($pole)
                        .padding(.horizontal, 14)
                        .frame(height: 50)
                        .background(Color.pusta, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    Button("Zapisz") { zapiszStrone(b) }
                        .buttonStyle(GlownyStyl(szeroki: false))
                        .disabled(Int(strona) == nil)
                }
                HStack(spacing: 10) {
                    ForEach([5, 10, 20], id: \.self) { n in
                        Button("+\(n)") {
                            store.addLog(b, day: Day.today, pages: n)
                            komunikat = "Dopisane: \(Odmiana.stron(n))"
                        }
                        .buttonStyle(.drugi)
                        .accessibilityLabel("Dodaj \(Odmiana.stron(n))")
                    }
                }
                if store.timerStart == nil {
                    Button { store.startTimer() } label: { Label("Włącz stoper", systemImage: "timer") }
                        .buttonStyle(.drugi)
                }
            } else {
                Text("Uzupełnij liczbę stron, żeby zacząć misję.").foregroundStyle(Color.drugi)
            }
        }
        .navigationDestination(for: UUID.self) { id in SzczegolyKsiazki(id: id) }
    }

    private func zapiszStrone(_ b: Book) {
        guard let n = Int(strona) else { return }
        let teraz = store.currentPage(b)
        let najmniej = teraz - store.pages(on: Day.today, book: b)
        if b.totalPages > 0 && n > b.totalPages {
            komunikat = "Ta książka ma \(Odmiana.stron(b.totalPages))"
        } else if n < najmniej {
            komunikat = "Wcześniejsze dni kończą się na stronie \(najmniej)"
        } else {
            store.setCurrentPage(b, page: n)
            komunikat = "Jesteś na stronie \(n)"
            strona = ""
            pole = false
        }
    }

    private var kartaStopera: some View {
        Karta {
            Text("Czytasz: \(store.book(store.timerBook ?? UUID())?.title ?? "")").font(.subheadline).foregroundStyle(Color.drugi)
            if let start = store.timerStart {
                Text(start, style: .timer)
                    .font(.system(size: 44, weight: .semibold, design: .rounded)).monospacedDigit()
            }
            HStack(spacing: 10) {
                Button("Kończę czytać") { koniecStopera = true }.buttonStyle(.glowny)
                Button("Anuluj") { store.cancelTimer() }.buttonStyle(DrugiStyl(szeroki: false))
            }
        }
    }

    // MARK: Łańcuch

    private var lancuch: some View {
        let dni = (0..<5).reversed().flatMap { Day.weekDays(of: Day.add(Day.today, -7 * $0)) }
        return VStack(alignment: .leading, spacing: 12) {
            Text("Nie przerwij łańcucha").font(.szeryf(.title3))
            if store.missedYesterday {
                Text("Wczoraj była przerwa. Zdarza się, tylko nie opuszczaj drugiego dnia z rzędu.")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Color.akcent)
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.akcent.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            // Zwykła siatka zamiast leniwej: leniwa źle liczyła wysokość i tekst pod nią nachodził na kratki.
            Grid(horizontalSpacing: 6, verticalSpacing: 6) {
                GridRow {
                    ForEach(Day.shortNames, id: \.self) {
                        Text($0).font(.caption.weight(.semibold)).foregroundStyle(Color.drugi).frame(maxWidth: .infinity)
                    }
                }
                ForEach(0..<5, id: \.self) { t in
                    GridRow {
                        ForEach(dni[(t * 7)..<(t * 7 + 7)], id: \.self) { kratka($0).frame(maxWidth: .infinity) }
                    }
                }
            }
            Group {
                if let po = store.settings.habitCue, !po.isEmpty {
                    Text("Po \(po) czytam i od razu odhaczam kratkę.")
                } else {
                    Button("Ustal, po czym czytasz") { karta = 3 }.fontWeight(.semibold)
                }
            }
            .font(.subheadline)
            if store.votes > 0 {
                Text("\(store.votes) \(Odmiana.slowo(store.votes, "głos", "głosy", "głosów")) na to, że czytasz regularnie")
                    .font(.footnote).foregroundStyle(Color.drugi)
            }
        }
    }

    @ViewBuilder
    private func kratka(_ d: String) -> some View {
        if d > Day.today {
            RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Color.pusta.opacity(0.5)).frame(height: 42)
        } else {
            let n = store.pages(on: d), jest = store.dayMet(d), wolny = store.isFree(d)
            Button { wybranyDzien = d } label: {
                ZStack {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(jest ? Color.sukces : n > 0 ? Color.akcent.opacity(0.2) : Color.pusta)
                    if jest {
                        Image(systemName: "xmark").font(.system(size: 15, weight: .heavy)).foregroundStyle(.white)
                    } else if wolny {
                        Image(systemName: "cup.and.saucer").font(.caption).foregroundStyle(Color.drugi)
                    } else {
                        Text(n > 0 ? "\(n)" : "\(Day.cal.component(.day, from: Day.date(d)))")
                            .font(.caption.weight(n > 0 ? .bold : .regular))
                            .foregroundStyle(n > 0 ? Color.akcent : Color.drugi)
                    }
                    if d == Day.today {
                        RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(Color.akcent, lineWidth: 2.5)
                    }
                }
                .frame(height: 42)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(Day.pretty(d)): \(jest ? "misja zrobiona" : wolny ? "dzień wolny" : n > 0 ? Odmiana.stron(n) : "bez czytania")")
        }
    }

    private func arkuszDnia(_ d: String) -> some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 14) {
                let n = store.pages(on: d)
                Text(n > 0 ? "Przeczytane: \(Odmiana.stron(n))." : "Bez czytania.").foregroundStyle(Color.drugi)
                if let b = store.activeBook {
                    HStack(spacing: 10) {
                        TextField("Dopisz strony", text: $dopisz)
                            .keyboardType(.numberPad)
                            .padding(.horizontal, 14).frame(height: 50)
                            .background(Color.pusta, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        Button("Dopisz") {
                            if let x = Int(dopisz), x > 0 { store.addLog(b, day: d, pages: x); komunikat = "Dopisane" }
                            dopisz = ""; wybranyDzien = nil
                        }
                        .buttonStyle(GlownyStyl(szeroki: false))
                    }
                }
                Button(store.isFree(d) ? "Cofnij dzień wolny" : "Ustaw dzień wolny") {
                    store.toggleFreeDay(d); wybranyDzien = nil
                }
                .buttonStyle(.drugi)
                Spacer()
            }
            .padding(18)
            .navigationTitle(Day.capitalized(Day.pretty(d, "EEEE, d MMMM")))
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    // MARK: Reszta

    private var kroki: some View {
        Karta {
            Text("Kroki z książek").font(.szeryf(.title3))
            ForEach(store.openSteps) { b in
                Button {
                    store.checkpoint()
                    store.update(b.id) { $0.stepDone = true }
                    komunikat = "Krok zrobiony"
                } label: {
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: "circle").font(.title3).foregroundStyle(Color.akcent)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(b.step ?? "").foregroundStyle(Color.tekst)
                            Text(b.title).font(.footnote).foregroundStyle(Color.drugi)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var wyzwania: some View {
        Karta {
            Text("Wyzwania tygodnia").font(.szeryf(.title3))
            ForEach(store.quests) { q in
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(q.title).font(.subheadline)
                        Spacer()
                        Text(q.label).font(.footnote).foregroundStyle(Color.drugi).monospacedDigit()
                    }
                    Pasek(wartosc: q.progress, wysokosc: 6)
                }
            }
        }
    }

    private func cytat(_ n: Note, _ b: Book) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Cytat na dziś").font(.szeryf(.title3))
            Text(n.text).font(.system(.title3, design: .serif).italic())
            Text("\(b.title), \(b.author)\(n.page.map { ", s. \($0)" } ?? "")").font(.footnote).foregroundStyle(Color.drugi)
        }
    }

    private func sprawdzZgode() async {
        let s = await UNUserNotificationCenter.current().notificationSettings()
        zgoda = s.authorizationStatus
    }
}

private struct WybranyDzien: Identifiable { let id: String }

struct Pierscien<Srodek: View>: View {
    let wartosc: Double
    @ViewBuilder var srodek: Srodek
    var body: some View {
        ZStack {
            Circle().stroke(Color.pusta, lineWidth: 11)
            Circle()
                .trim(from: 0, to: min(1, wartosc))
                .stroke(wartosc >= 1 ? AnyShapeStyle(Color.sukces) : AnyShapeStyle(.tint), style: StrokeStyle(lineWidth: 11, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.spring(duration: 0.6), value: wartosc)
            srodek
        }
        .frame(width: 118, height: 118)
    }
}

struct KoniecKsiazki: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var zamknij
    let book: Book
    var body: some View {
        NavigationStack {
            VStack(spacing: 18) {
                Spacer()
                Okladka(book: book, szerokosc: 150)
                Text("Misja ukończona").font(.szeryf(.largeTitle))
                Text("\(book.title), \(Odmiana.stron(book.totalPages))").foregroundStyle(Color.drugi).multilineTextAlignment(.center)
                Spacer()
                NavigationLink("Oceń i zapisz 3 lekcje") { SzczegolyKsiazki(id: book.id) }.buttonStyle(.glowny)
                Button("Zamknij") { zamknij() }.buttonStyle(.drugi)
            }
            .padding(24)
            .background(Color.tlo)
        }
    }
}
