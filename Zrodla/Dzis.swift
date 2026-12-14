import SwiftUI
import AppKit

final class TodayUI: ObservableObject {
    @Published var input = ""
    @Published var byPage = true
    @Published var showStop = false
    @Published var stopPage = ""
    @Published var socialInput = ""
}

struct TodayView: View {
    var body: some View { ScrollView { TodayContent() }.background(Color.tlo) }
}

struct TodayContent: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var nav: Nav
    @StateObject private var ui = TodayUI()

    var body: some View {
        VStack(alignment: .leading, spacing: 26) {
            header
            if let b = store.activeBook {
                hero(b)
                if store.timerStart != nil { timerCard(b) }
                week
                HStack(alignment: .top, spacing: 18) {
                    questsCard
                    socialCard
                }
                if let (n, qb) = store.quoteOfTheDay { quoteCard(n, qb) }
            } else {
                Card {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(store.books.isEmpty ? "Nie masz jeszcze książek." : "Wszystkie misje ukończone.").font(.serif(22))
                        Text("Dodaj książkę w Bibliotece, a kolejna misja zacznie się sama.").foregroundStyle(.secondary)
                        Button("Dodaj książkę") { nav.newBook() }
                    }
                }
            }
            if !store.openSteps.isEmpty { stepsCard }
            nextMissions
        }
        .padding(32)
        .onAppear(perform: sync)
        .onChange(of: store.activeBook?.id) { _ in sync() }
        .onChange(of: ui.byPage) { _ in sync() }
        .sheet(isPresented: $ui.showStop) { stopSheet }
    }

    func sync() {
        guard let b = store.activeBook else { return }
        if ui.byPage { ui.input = "\(store.currentPage(b))" } else {
            let p = store.pages(on: Day.today, book: b)
            ui.input = p > 0 ? "\(p)" : ""
        }
        ui.socialInput = store.social[Day.today].map { "\($0)" } ?? ""
    }

    func save(_ b: Book) {
        guard let n = Int(ui.input) else { return }
        if ui.byPage { store.setCurrentPage(b, page: min(max(0, n), b.totalPages > 0 ? b.totalPages : n)) } else { store.setToday(max(0, n)) }
        sync()
    }

    // MARK: Nagłówek

    var header: some View {
        let info = store.streakInfo()
        return HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text(Day.capitalized(Day.pretty(Day.today, "EEEE, d MMMM"))).font(.serif(30, .bold))
                Text(store.isFree(Day.today) ? "Dzień wolny od misji" : "Misja dnia").foregroundStyle(.secondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 4) {
                HStack(spacing: 6) {
                    Image(systemName: "flame.fill")
                    Text("\(info.count) \(info.count == 1 ? "dzień" : "dni") z rzędu")
                }
                .font(.headline)
                .foregroundStyle(info.count > 0 ? Color.akcent : .secondary)
                .padding(.horizontal, 12).padding(.vertical, 6)
                .background((info.count > 0 ? Color.akcent : Color.secondary).opacity(0.12), in: Capsule())
                if let f = info.frozen.first {
                    Label("Seria uratowana zamrożeniem \(Day.pretty(f, "d.MM"))", systemImage: "snowflake").font(.caption).foregroundStyle(Color.wolny)
                }
            }
        }
    }

    // MARK: Karta misji

    @ViewBuilder
    func hero(_ b: Book) -> some View {
        let m = store.mission(for: b)
        let today = store.pages(on: Day.today, book: b)
        let value: Double = {
            guard let m, !m.notStarted, !m.isFreeDay else { return 0 }
            return m.target > 0 ? Double(today) / Double(m.target) : 1
        }()
        Card {
            VStack(alignment: .leading, spacing: 20) {
                HStack(alignment: .top, spacing: 26) {
                    Button { nav.show(b) } label: { CoverView(book: b, width: 130) }.buttonStyle(.plain)

                    VStack(alignment: .leading, spacing: 9) {
                        Chip(text: "Misja 1 · \(b.format ?? "papier")", color: .akcent)
                        Text(b.title).font(.serif(28, .bold)).lineLimit(2)
                        Text(b.author).font(.title3).foregroundStyle(.secondary).padding(.bottom, 10)
                        if b.totalPages > 0 {
                            HStack(alignment: .firstTextBaseline) {
                                Text("Strona \(store.currentPage(b)) z \(b.totalPages)").font(.callout)
                                Spacer()
                                Text("\(Int(store.progress(b) * 100))%").font(.callout.monospacedDigit().weight(.semibold))
                            }
                            ProgressBar(value: store.progress(b), height: 10)
                        }
                        if let m {
                            Text(missionLine(b, m)).font(.callout).foregroundStyle(.secondary)
                            if !m.notStarted, !m.isFreeDay, m.target > 0 {
                                let ch = store.chapter(b, at: m.targetPage)
                                Text("Dziś do strony \(m.targetPage)\(ch.map { ", rozdział: \($0.title)" } ?? "")")
                                    .font(.callout.weight(.medium))
                            }
                        }
                        if let t = store.timeLeft(b) {
                            Text("Do końca książki zostało około \(t) czytania").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    VStack(spacing: 8) {
                        ZStack {
                            Ring(value: value, size: 150)
                            VStack(spacing: 0) {
                                if let m, m.notStarted {
                                    Text("start").font(.caption).foregroundStyle(.secondary)
                                    Text(Day.pretty(b.missionStart ?? Day.today, "d.MM")).font(.system(size: 34, weight: .bold, design: .rounded))
                                } else if let m, m.isFreeDay {
                                    Image(systemName: "cup.and.saucer.fill").font(.system(size: 34)).foregroundStyle(.secondary)
                                    Text("dzień wolny").font(.caption).foregroundStyle(.secondary)
                                } else {
                                    Text("\(today)").font(.system(size: 42, weight: .bold, design: .rounded)).contentTransition(.numericText())
                                    Text("z \(m?.target ?? 0) stron").font(.caption).foregroundStyle(.secondary)
                                }
                            }
                        }
                        if let m, m.notStarted {
                            Text(store.evenDays ? "\(m.target) stron dziennie" : "\(m.target) stron pierwszego dnia").font(.subheadline).foregroundStyle(.secondary)
                        } else if let m, !m.isFreeDay, m.target > 0, today >= m.target {
                            Label("Misja dnia 100%", systemImage: "checkmark.circle.fill").font(.subheadline.weight(.semibold)).foregroundStyle(Color.sukces)
                        } else if let m, !m.isFreeDay {
                            Text("brakuje \(max(0, m.target - today)) stron").font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                }

                Divider()
                if b.totalPages == 0 {
                    HStack {
                        Text("Ile stron ma książka?")
                        TextField("np. 320", text: $ui.input).frame(width: 90).textFieldStyle(.roundedBorder)
                        Button("Zapisz") {
                            if let n = Int(ui.input), n > 0 { store.update(b.id) { $0.totalPages = n }; ui.input = "" }
                        }
                    }
                } else {
                    HStack(spacing: 10) {
                        Picker("", selection: $ui.byPage) {
                            Text("Jestem na stronie").tag(true)
                            Text("Dziś przeczytałem").tag(false)
                        }
                        .labelsHidden().pickerStyle(.segmented).frame(width: 290)
                        TextField("0", text: $ui.input).frame(width: 70).textFieldStyle(.roundedBorder).onSubmit { save(b) }
                        if !ui.byPage { Text("stron") }
                        Button("Zapisz") { save(b) }.keyboardShortcut(.defaultAction).buttonStyle(.borderedProminent)
                        Spacer()
                        if !ui.byPage {
                            ForEach([5, 10, 20], id: \.self) { n in
                                Button("+\(n)") { ui.input = "\((Int(ui.input) ?? 0) + n)"; save(b) }
                            }
                        }
                        Button {
                            if store.timerStart == nil { store.startTimer() } else { ui.stopPage = "\(store.currentPage(b))"; ui.showStop = true }
                        } label: {
                            Label(store.timerStart == nil ? "Stoper" : "Zakończ", systemImage: store.timerStart == nil ? "timer" : "stop.fill")
                        }
                        Menu {
                            Button(store.isFree(Day.today) ? "Cofnij dzień wolny" : "Dziś dzień wolny") { store.toggleFreeDay(Day.today) }
                            Button("Cofnij ostatni wpis") { store.undo() }.disabled(!store.canUndo)
                        } label: { Image(systemName: "ellipsis.circle") }
                        .menuStyle(.borderlessButton).frame(width: 28)
                    }
                }
            }
        }
    }

    func missionLine(_ b: Book, _ m: Store.Mission) -> String {
        if m.notStarted { return "Start \(Day.pretty(b.missionStart ?? Day.today)), koniec \(Day.pretty(m.endDay))" }
        if m.isFreeDay { return "Dzień wolny, cel rozłożony na \(m.readingDaysLeft) kolejne dni" }
        if m.overdue { return "Po terminie, misja miała się skończyć \(Day.pretty(m.endDay))" }
        return "Dzień \(m.dayIndex + 1) z \(b.missionDays) · koniec \(Day.pretty(m.endDay))"
    }

    // MARK: Stoper

    func timerCard(_ b: Book) -> some View {
        Card {
            HStack(spacing: 16) {
                Image(systemName: "timer").font(.title).foregroundStyle(Color.akcent)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Czytasz").font(.headline)
                    if let s = store.timerStart {
                        TimelineView(.periodic(from: s, by: 1)) { tl in
                            let sec = Int(tl.date.timeIntervalSince(s))
                            Text(String(format: "%02d:%02d:%02d", sec / 3600, sec % 3600 / 60, sec % 60))
                                .font(.system(size: 30, weight: .semibold, design: .monospaced))
                        }
                    }
                }
                Spacer()
                Button("Anuluj") { store.cancelTimer() }
                Button("Zakończ czytanie") { ui.stopPage = "\(store.currentPage(b))"; ui.showStop = true }.buttonStyle(.borderedProminent)
            }
        }
    }

    var stopSheet: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Na której jesteś stronie?").font(.serif(22, .bold))
            if let id = store.timerBook, let b = store.book(id) {
                Text("Zaczynałeś na stronie \(store.currentPage(b)).").foregroundStyle(.secondary)
            }
            TextField("strona", text: $ui.stopPage).textFieldStyle(.roundedBorder).frame(width: 140)
            HStack {
                Spacer()
                Button("Wróć") { ui.showStop = false }.keyboardShortcut(.cancelAction)
                Button("Zapisz sesję") {
                    store.stopTimer(atPage: Int(ui.stopPage))
                    ui.showStop = false
                    sync()
                }
                .keyboardShortcut(.defaultAction).buttonStyle(.borderedProminent)
            }
        }
        .padding(26).frame(width: 380)
    }

    // MARK: Tydzień

    // Diagram nawyków: łańcuch kratek z ostatnich 5 tygodni, iks za dzień z misją na 100%.
    var week: some View {
        let weeks = (0..<5).reversed().map { Day.weekDays(of: Day.add(Day.today, -7 * $0)) }
        let cue = store.settings.habitCue ?? ""
        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                SectionTitle(text: "Nie przerwij łańcucha")
                Spacer()
                Text("Prawy klik na dniu: dzień wolny").font(.caption).foregroundStyle(.secondary)
            }
            if store.missedYesterday {
                Label("Wczoraj była przerwa. To nic, ale nie opuszczaj dwa razy z rzędu. Dziś wystarczy kilka stron.", systemImage: "arrow.uturn.forward")
                    .font(.callout).foregroundStyle(Color.akcent)
                    .padding(10).frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.akcent.opacity(0.1), in: RoundedRectangle(cornerRadius: 10))
            }
            VStack(spacing: 6) {
                HStack(spacing: 6) {
                    ForEach(Day.shortNames, id: \.self) { n in
                        Text(n).font(.caption.weight(.semibold)).foregroundStyle(.secondary).frame(maxWidth: .infinity)
                    }
                }
                ForEach(weeks, id: \.self) { w in
                    HStack(spacing: 6) { ForEach(w, id: \.self) { d in chainCell(d) } }
                }
            }
            .padding(14)
            .background(Color.karta, in: RoundedRectangle(cornerRadius: 16))
            HStack(alignment: .firstTextBaseline) {
                Text(cue.isEmpty ? "Ustaw w Ustawieniach, po czym czytasz, np. „Po kolacji”." : "Po \(cue) czytam i od razu odhaczam kratkę.")
                    .font(.callout).foregroundStyle(cue.isEmpty ? .secondary : .primary)
                Spacer()
                Text("\(store.votes) \(store.votes == 1 ? "głos" : (2...4).contains(store.votes % 10) && !(12...14).contains(store.votes % 100) ? "głosy" : "głosów") na to, że jesteś czytelnikiem")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    func chainCell(_ d: String) -> some View {
        let pages = store.pages(on: d)
        let met = store.dayMet(d)
        let free = store.isFree(d)
        let future = d > Day.today
        return ZStack {
            RoundedRectangle(cornerRadius: 6)
                .fill(met ? Color.sukces : free ? Color.wolny.opacity(0.15) : (pages > 0 ? Color.akcent.opacity(0.18) : Color.primary.opacity(future ? 0.02 : 0.06)))
            if met { Image(systemName: "xmark").font(.headline.weight(.heavy)).foregroundStyle(.white) }
            else if free { Image(systemName: "cup.and.saucer.fill").font(.caption).foregroundStyle(Color.wolny) }
            else if pages > 0 { Text("\(pages)").font(.caption.weight(.bold)).foregroundStyle(Color.akcent) }
            else if !future { Text(Day.pretty(d, "d")).font(.caption2).foregroundStyle(.tertiary) }
        }
        .frame(maxWidth: .infinity).frame(height: 34)
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(d == Day.today ? Color.akcent : .clear, lineWidth: 2))
        .opacity(future ? 0.5 : 1)
        .contentShape(Rectangle())
        .contextMenu { Button(free ? "Cofnij dzień wolny" : "Ustaw dzień wolny") { store.toggleFreeDay(d) } }
        .help(Day.pretty(d, "d MMMM") + (pages > 0 ? ": \(pages) stron" : ""))
    }

    // MARK: Wyzwania i social media

    var questsCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                SectionTitle(text: "Wyzwania tygodnia")
                ForEach(store.quests) { q in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Image(systemName: q.progress >= 1 ? "checkmark.seal.fill" : "seal").foregroundStyle(q.progress >= 1 ? Color.sukces : .secondary)
                            Text(q.title).font(.callout)
                            Spacer()
                            Text(q.label).font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                        }
                        ProgressBar(value: q.progress, height: 5)
                    }
                }
            }
        }
    }

    var socialCard: some View {
        let pph = store.pagesPerHour ?? 30
        let minutes = store.social[Day.today] ?? 0
        return Card {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(text: "Social media dziś")
                HStack {
                    TextField("minut", text: $ui.socialInput).frame(width: 70).textFieldStyle(.roundedBorder)
                        .onSubmit { store.setSocial(Day.today, minutes: Int(ui.socialInput) ?? 0) }
                    Text("minut")
                    Button("Zapisz") { store.setSocial(Day.today, minutes: Int(ui.socialInput) ?? 0) }
                }
                Text("Wpisz czas z Ustawień iPhone'a: Czas przed ekranem.").font(.caption).foregroundStyle(.secondary)
                if minutes > 0 {
                    Text("To \(Int(Double(minutes) / 60 * pph)) stron, które mógłbyś przeczytać.")
                        .font(.callout.weight(.medium)).foregroundStyle(Color.akcent)
                }
                Text("30 minut TikToka to około \(Int(pph / 2)) stron.").font(.caption).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: 340)
    }

    func quoteCard(_ n: Note, _ b: Book) -> some View {
        Card {
            HStack(alignment: .top, spacing: 14) {
                Image(systemName: "quote.opening").font(.title).foregroundStyle(Color.akcent)
                VStack(alignment: .leading, spacing: 6) {
                    Text(n.text).font(.serif(18, .regular)).italic()
                    Text("\(b.title), \(b.author)\(n.page.map { ", s. \($0)" } ?? "")").font(.caption).foregroundStyle(.secondary)
                }
            }
        }
    }

    // MARK: Kroki z książek

    var stepsCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                SectionTitle(text: "Kroki z książek")
                ForEach(store.openSteps) { b in
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Button { store.update(b.id) { $0.stepDone = true } } label: { Image(systemName: "circle").foregroundStyle(Color.akcent) }
                            .buttonStyle(.plain).help("Odhacz krok").accessibilityLabel("Odhacz krok")
                        VStack(alignment: .leading, spacing: 2) {
                            Text(b.step ?? "")
                            Text(b.title).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
    }

    // MARK: Kolejne misje

    @ViewBuilder
    var nextMissions: some View {
        if !store.queue.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                SectionTitle(text: "Kolejne misje")
                HStack(alignment: .top, spacing: 18) {
                    ForEach(Array(store.queue.prefix(6).enumerated()), id: \.element.id) { i, b in
                        Button { nav.show(b) } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                CoverView(book: b, width: 92)
                                Text("Misja \(i + 2)").font(.caption2.weight(.semibold)).foregroundStyle(Color.akcent)
                                Text(b.title).font(.caption.weight(.medium)).lineLimit(2).frame(width: 92, alignment: .leading)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }
}
