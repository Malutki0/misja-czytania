import SwiftUI
import AppKit
import Charts
import UniformTypeIdentifiers

// MARK: - Półka

final class LibraryUI: ObservableObject {
    @Published var filter: BookStatus? = nil
    @Published var tag: String? = nil
    @Published var query = ""
    @Published var sort = "kolejnosc"
}

struct LibraryView: View {
    @EnvironmentObject var nav: Nav
    var body: some View {
        if let id = nav.openBook {
            ScrollView { BookDetailContent(bookID: id) }.background(Color.tlo)
        } else {
            ScrollView { LibraryContent() }.background(Color.tlo)
        }
    }
}

struct LibraryContent: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var nav: Nav
    @StateObject private var ui = LibraryUI()

    var shown: [Book] {
        var list = store.books
        if let f = ui.filter { list = list.filter { $0.status == f } }
        if let t = ui.tag { list = list.filter { ($0.tags ?? []).contains(t) } }
        let q = ui.query.trimmingCharacters(in: .whitespaces).lowercased()
        if !q.isEmpty { list = list.filter { $0.title.lowercased().contains(q) || $0.author.lowercased().contains(q) || ($0.series ?? "").lowercased().contains(q) } }
        switch ui.sort {
        case "tytul": list.sort { $0.title.localizedCompare($1.title) == .orderedAscending }
        case "autor": list.sort { $0.author.localizedCompare($1.author) == .orderedAscending }
        case "postep": list.sort { store.progress($0) > store.progress($1) }
        case "ocena": list.sort { ($0.rating ?? 0) > ($1.rating ?? 0) }
        case "ostatnio": list.sort { store.lastRead($0) > store.lastRead($1) }
        default: break
        }
        return list
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(alignment: .firstTextBaseline) {
                Text("Biblioteka").font(.serif(30, .bold))
                Text("\(store.books.count) książek").foregroundStyle(.secondary)
                Spacer()
                Button { nav.isbnAdd = true } label: { Label("Dodaj po ISBN", systemImage: "barcode.viewfinder") }
                Button { nav.newBook() } label: { Label("Dodaj książkę", systemImage: "plus") }.buttonStyle(.borderedProminent)
            }
            HStack(spacing: 12) {
                TextField("Szukaj po tytule, autorze, serii", text: $ui.query).textFieldStyle(.roundedBorder).frame(maxWidth: 300)
                Picker("Sortuj", selection: $ui.sort) {
                    Text("Moja kolejność").tag("kolejnosc")
                    Text("Tytuł").tag("tytul")
                    Text("Autor").tag("autor")
                    Text("Postęp").tag("postep")
                    Text("Ocena").tag("ocena")
                    Text("Ostatnio czytane").tag("ostatnio")
                }
                .frame(width: 210)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    filterChip("Wszystkie", ui.filter == nil && ui.tag == nil) { ui.filter = nil; ui.tag = nil }
                    ForEach(BookStatus.allCases, id: \.self) { s in
                        filterChip(s.label, ui.filter == s) { ui.filter = ui.filter == s ? nil : s }
                    }
                    if !store.allTags.isEmpty { Divider().frame(height: 18) }
                    ForEach(store.allTags, id: \.self) { t in
                        filterChip("#\(t)", ui.tag == t) { ui.tag = ui.tag == t ? nil : t }
                    }
                }
            }

            if shown.isEmpty {
                Text("Brak książek w tym widoku.").foregroundStyle(.secondary).padding(.top, 30)
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 150, maximum: 180), spacing: 26, alignment: .top)], alignment: .leading, spacing: 30) {
                ForEach(shown) { b in
                    Button { nav.openBook = b.id } label: { shelfItem(b) }
                        .buttonStyle(.plain)
                        .contextMenu {
                            if b.status != .reading { Button("Czytaj teraz") { store.startNow(b) } }
                            Button("W górę kolejki") { store.move(b, by: -1) }
                            Button("W dół kolejki") { store.move(b, by: 1) }
                            Button("Edytuj") { nav.editing = b }
                            Menu("Status") { ForEach(BookStatus.allCases, id: \.self) { s in Button(s.label) { store.setStatus(b, s) } } }
                        }
                }
            }
        }
        .padding(32)
    }

    func filterChip(_ text: String, _ on: Bool, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(text).font(.callout.weight(on ? .semibold : .regular))
                .padding(.horizontal, 12).padding(.vertical, 5)
                .background(on ? Color.akcent.opacity(0.18) : Color.karta, in: Capsule())
                .foregroundStyle(on ? Color.akcent : .primary)
        }
        .buttonStyle(.plain)
    }

    func shelfItem(_ b: Book) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            ZStack(alignment: .topTrailing) {
                CoverView(book: b, width: 150)
                if b.status == .done { Image(systemName: "checkmark.circle.fill").font(.title2).foregroundStyle(.white, Color.sukces).padding(6) }
                if b.lentTo != nil { Image(systemName: "person.crop.circle.badge.clock").font(.title3).foregroundStyle(.white, Color.akcent).padding(6) }
            }
            Text(b.title).font(.serif(15, .semibold)).lineLimit(2).foregroundStyle(.primary)
            Text(b.author).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            if let r = b.rating, r > 0 { Stars(rating: r, size: 10) }
            if b.status == .wishlist {
                Text(b.price.map { "Lista życzeń · \($0)" } ?? "Lista życzeń").font(.caption2).foregroundStyle(Color.wolny)
            } else if b.totalPages > 0 {
                ProgressBar(value: store.progress(b), height: 5)
                Text(b.status == .done ? "Przeczytana" : "\(Int(store.progress(b) * 100))% · str. \(store.currentPage(b))/\(b.totalPages)")
                    .font(.caption2.monospacedDigit()).foregroundStyle(b.status == .done ? Color.sukces : .secondary)
            } else {
                Text("Uzupełnij liczbę stron").font(.caption2).foregroundStyle(Color.akcent)
            }
        }
        .frame(width: 150, alignment: .leading)
        .contentShape(Rectangle())
    }
}

// MARK: - Strona książki

final class DetailUI: ObservableObject {
    @Published var date = Date()
    @Published var pages = ""
    @Published var confirmDelete = false
    @Published var noteKind: NoteKind = .quote
    @Published var noteText = ""
    @Published var notePage = ""
    @Published var pickOCR = false
    @Published var ocrBusy = false
    @Published var chapterTitle = ""
    @Published var chapterPage = ""
    @Published var review = ""
    @Published var lessons = ["", "", ""]
    @Published var step = ""
    @Published var loadedFor: UUID?
}

struct BookDetailContent: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var nav: Nav
    let bookID: UUID
    @StateObject private var ui = DetailUI()

    var body: some View {
        if let b = store.book(bookID) {
            content(b).onAppear { load(b) }
        } else {
            Text("Tej książki już nie ma.").padding(32)
        }
    }

    func load(_ b: Book) {
        guard ui.loadedFor != b.id else { return }
        ui.loadedFor = b.id
        ui.review = b.review ?? ""
        ui.step = b.step ?? ""
        let l = b.lessons ?? []
        ui.lessons = (0..<3).map { $0 < l.count ? l[$0] : "" }
    }

    @ViewBuilder
    func content(_ b: Book) -> some View {
        let entries = store.logs(for: b)
        let days = Set(entries.map(\.day)).count
        VStack(alignment: .leading, spacing: 26) {
            Button { nav.openBook = nil } label: { Label("Biblioteka", systemImage: "chevron.left") }
                .buttonStyle(.plain).foregroundStyle(Color.akcent)

            header(b)

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 4), spacing: 12) {
                Tile(title: "Przeczytane w aplikacji", value: "\(store.pagesRead(b))", note: "stron")
                Tile(title: "Dni czytania", value: "\(days)")
                Tile(title: "Średnio na dzień", value: days > 0 ? "\(store.pagesRead(b) / days)" : "0", note: "stron")
                Tile(title: "Zostało", value: b.totalPages > 0 ? "\(max(0, b.totalPages - store.currentPage(b)))" : "?",
                     note: store.timeLeft(b).map { "około \($0)" } ?? "stron")
            }

            Card {
                VStack(alignment: .leading, spacing: 12) {
                    SectionTitle(text: "Dopisz czytanie")
                    HStack(spacing: 12) {
                        DatePicker("Dzień", selection: $ui.date, in: ...Date(), displayedComponents: .date).datePickerStyle(.field).frame(width: 210)
                        TextField("stron", text: $ui.pages).frame(width: 80).textFieldStyle(.roundedBorder).onSubmit { add(b) }
                        Text("stron")
                        Button("Dodaj") { add(b) }.buttonStyle(.borderedProminent).disabled((Int(ui.pages) ?? 0) <= 0)
                    }
                    Text("Strony z tego samego dnia się sumują. Możesz dopisać dowolny dzień wstecz.").font(.caption).foregroundStyle(.secondary)
                }
            }

            if !entries.isEmpty { history(b, entries) }
            notesSection(b)
            HStack(alignment: .top, spacing: 18) {
                ratingSection(b)
                lessonsSection(b)
            }
            HStack(alignment: .top, spacing: 18) {
                stepSection(b)
                chaptersSection(b)
            }
            detailsSection(b)
        }
        .padding(32)
        .confirmationDialog("Usunąć „\(b.title)” razem z historią i notatkami?", isPresented: $ui.confirmDelete) {
            Button("Usuń", role: .destructive) { nav.openBook = nil; store.delete(b) }
        }
        .fileImporter(isPresented: $ui.pickOCR, allowedContentTypes: [.image]) { result in
            guard case .success(let url) = result else { return }
            ui.ocrBusy = true
            Task {
                let text = await OCR.text(from: url)
                await MainActor.run { ui.noteText = text; ui.ocrBusy = false }
            }
        }
    }

    func header(_ b: Book) -> some View {
        HStack(alignment: .top, spacing: 30) {
            CoverView(book: b, width: 190)
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Chip(text: b.status.label, color: b.status.color)
                    if let s = b.series, !s.isEmpty { Chip(text: b.volume.map { "\(s), tom \($0)" } ?? s) }
                    ForEach(b.tags ?? [], id: \.self) { Chip(text: "#\($0)") }
                }
                Text(b.title).font(.serif(34, .bold)).lineLimit(3)
                Text(b.author).font(.title3).foregroundStyle(.secondary)
                Stars(rating: b.rating ?? 0, size: 18) { r in store.update(b.id) { $0.rating = r } }
                if b.totalPages > 0 {
                    HStack(alignment: .firstTextBaseline) {
                        Text("Strona \(store.currentPage(b)) z \(b.totalPages)")
                        Spacer()
                        Text("\(Int(store.progress(b) * 100))%").font(.title3.monospacedDigit().weight(.semibold))
                    }
                    .padding(.top, 4)
                    ProgressBar(value: store.progress(b), height: 12)
                } else {
                    Text("Wpisz liczbę stron w edycji, żeby liczyć postęp.").foregroundStyle(Color.akcent)
                }
                if b.status == .reading, let m = store.mission(for: b) {
                    Text(m.notStarted ? "Misja startuje \(Day.pretty(b.missionStart ?? Day.today)), cel \(m.target) stron \(store.evenDays ? "dziennie" : "pierwszego dnia")."
                         : "Misja: dziś cel \(m.target) stron (do strony \(m.targetPage)), koniec \(Day.pretty(m.endDay)).")
                        .font(.callout).foregroundStyle(.secondary)
                } else if b.status == .done, let f = b.finishedOn {
                    Text("Skończona \(Day.pretty(f, "d MMMM yyyy")).").font(.callout).foregroundStyle(Color.sukces)
                }
                if let who = b.lentTo, !who.isEmpty {
                    Label("Pożyczona: \(who)\(b.lentOn.map { " od \(Day.pretty($0))" } ?? "")", systemImage: "person.crop.circle.badge.clock").font(.callout).foregroundStyle(Color.akcent)
                }
                HStack(spacing: 10) {
                    if b.status != .reading && b.status != .done {
                        Button("Czytaj teraz") { store.startNow(b) }.buttonStyle(.borderedProminent)
                    }
                    Button("Edytuj i okładka") { nav.editing = b }
                    Menu("Status") { ForEach(BookStatus.allCases, id: \.self) { s in Button(s.label) { store.setStatus(b, s) } } }.frame(width: 100)
                    if b.status == .done { Button("Karta do udostępnienia") { Share.save(ShareCard(store: store, book: b), name: b.title) } }
                    Button("Usuń", role: .destructive) { ui.confirmDelete = true }
                }
                .padding(.top, 6)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    func history(_ b: Book, _ entries: [LogEntry]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(text: "Historia")
            Chart(entries.sorted { $0.day < $1.day }) { e in
                BarMark(x: .value("Dzień", Day.pretty(e.day, "d.MM")), y: .value("Strony", e.pages))
                    .foregroundStyle(e.target > 0 && e.pages >= e.target ? Color.sukces : Color.akcent)
                    .cornerRadius(3)
            }
            .frame(height: 150)
            VStack(spacing: 0) {
                ForEach(entries) { e in
                    HStack {
                        Text(Day.capitalized(Day.pretty(e.day, "EEEE, d MMMM"))).frame(width: 220, alignment: .leading)
                        Text("\(e.pages) stron").font(.body.monospacedDigit().weight(.medium))
                        if e.target > 0 {
                            Text("cel \(e.target)").font(.caption).foregroundStyle(.secondary)
                            if e.pages >= e.target { Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.sukces) }
                        }
                        Spacer()
                        Button { store.deleteLog(e) } label: { Image(systemName: "trash") }.buttonStyle(.borderless).foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 9).padding(.horizontal, 14)
                    if e.id != entries.last?.id { Divider() }
                }
            }
            .background(Color.karta, in: RoundedRectangle(cornerRadius: 14))
        }
    }

    // MARK: Notatki, cytaty, słowa

    func notesSection(_ b: Book) -> some View {
        let list = store.notes(for: b)
        return VStack(alignment: .leading, spacing: 12) {
            SectionTitle(text: "Notatki i cytaty")
            Card {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Picker("", selection: $ui.noteKind) { ForEach(NoteKind.allCases, id: \.self) { Text($0.label).tag($0) } }
                            .labelsHidden().pickerStyle(.segmented).frame(width: 240, alignment: .leading)
                        TextField("strona", text: $ui.notePage).frame(width: 70).textFieldStyle(.roundedBorder)
                        Spacer()
                        if ui.ocrBusy { ProgressView().controlSize(.small) }
                        Button { ui.pickOCR = true } label: { Label("Tekst ze zdjęcia strony", systemImage: "text.viewfinder") }
                    }
                    TextEditor(text: $ui.noteText).font(.body).frame(minHeight: 70).scrollContentBackground(.hidden)
                        .padding(6).background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 8))
                    HStack {
                        Text(ui.noteKind == .word ? "Słowo i jego znaczenie, np. „entropia: miara nieuporządkowania”" : "Zapisz myśl albo cytat. Cytaty wracają jako cytat dnia.")
                            .font(.caption).foregroundStyle(.secondary)
                        Spacer()
                        Button("Zapisz notatkę") {
                            store.addNote(b, kind: ui.noteKind, text: ui.noteText, page: Int(ui.notePage))
                            ui.noteText = ""; ui.notePage = ""
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(ui.noteText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
            }
            ForEach(list) { n in
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: n.kind.icon).foregroundStyle(Color.akcent).frame(width: 20)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(n.text).font(n.kind == .quote ? .serif(16, .regular).italic() : .body).textSelection(.enabled)
                        Text("\(n.kind.label)\(n.page.map { " · s. \($0)" } ?? "") · \(Day.pretty(n.created, "d.MM.yyyy"))").font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button { store.deleteNote(n) } label: { Image(systemName: "trash") }.buttonStyle(.borderless).foregroundStyle(.secondary)
                }
                .padding(14)
                .background(Color.karta, in: RoundedRectangle(cornerRadius: 12))
            }
        }
    }

    // MARK: Ocena, lekcje i krok

    func ratingSection(_ b: Book) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(text: "Ocena")
                Stars(rating: b.rating ?? 0, size: 20) { r in store.update(b.id) { $0.rating = r } }
                TextEditor(text: $ui.review).font(.body).frame(minHeight: 84).scrollContentBackground(.hidden)
                    .padding(6).background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 8))
                    .overlay(alignment: .topLeading) {
                        if ui.review.isEmpty {
                            Text("Co myślisz o tej książce?").foregroundStyle(.secondary).padding(.horizontal, 11).padding(.vertical, 6).allowsHitTesting(false)
                        }
                    }
                saveButton("Zapisz opinię", saved: ui.review == (b.review ?? "")) { store.update(b.id) { $0.review = ui.review } }
            }
        }
    }

    func lessonsSection(_ b: Book) -> some View {
        let clean = ui.lessons.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        return Card {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(text: "3 lekcje")
                Text("Trzy rzeczy, które chcesz zapamiętać.").font(.caption).foregroundStyle(.secondary)
                ForEach(0..<3, id: \.self) { i in
                    HStack(spacing: 10) {
                        Text("\(i + 1)").font(.serif(18, .bold)).foregroundStyle(Color.akcent).frame(width: 14)
                        TextField("Lekcja \(i + 1)", text: $ui.lessons[i], axis: .vertical).lineLimit(1...3).textFieldStyle(.roundedBorder)
                    }
                }
                saveButton("Zapisz lekcje", saved: clean == (b.lessons ?? [])) { store.update(b.id) { $0.lessons = clean } }
            }
        }
    }

    func stepSection(_ b: Book) -> some View {
        let clean = ui.step.trimmingCharacters(in: .whitespaces)
        return Card {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(text: "Jeden krok po lekturze")
                Text("Co zmienisz dzięki tej książce? Krok będzie czekał na ekranie Dziś, aż go odhaczysz.").font(.caption).foregroundStyle(.secondary)
                TextField("np. Po kolacji odkładam telefon do szuflady", text: $ui.step, axis: .vertical).lineLimit(1...3).textFieldStyle(.roundedBorder)
                if !(b.step ?? "").isEmpty {
                    Toggle("Zrobione", isOn: Binding(get: { b.stepDone ?? false }, set: { v in store.update(b.id) { $0.stepDone = v } })).toggleStyle(.checkbox)
                }
                saveButton("Zapisz krok", saved: clean == (b.step ?? "")) {
                    store.update(b.id) { $0.step = clean.isEmpty ? nil : clean; $0.stepDone = nil }
                }
            }
        }
    }

    // Przycisk jest aktywny tylko wtedy, gdy jest coś do zapisania.
    func saveButton(_ title: String, saved: Bool, action: @escaping () -> Void) -> some View {
        Button(title, action: action).disabled(saved)
    }

    // MARK: Rozdziały

    func chaptersSection(_ b: Book) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(text: "Rozdziały")
                Text("Dzięki nim misja pokazuje, do którego rozdziału dziś czytasz.").font(.caption).foregroundStyle(.secondary)
                ForEach((b.chapters ?? []).sorted { $0.page < $1.page }) { c in
                    HStack {
                        Text("s. \(c.page)").font(.caption.monospacedDigit()).foregroundStyle(.secondary).frame(width: 50, alignment: .leading)
                        Text(c.title)
                        Spacer()
                        Button { store.update(b.id) { $0.chapters?.removeAll { $0.id == c.id } } } label: { Image(systemName: "xmark") }
                            .buttonStyle(.borderless).foregroundStyle(.secondary)
                    }
                }
                HStack {
                    TextField("Nazwa rozdziału", text: $ui.chapterTitle).textFieldStyle(.roundedBorder)
                    TextField("od strony", text: $ui.chapterPage).frame(width: 80).textFieldStyle(.roundedBorder)
                    Button("Dodaj") {
                        guard let p = Int(ui.chapterPage), !ui.chapterTitle.isEmpty else { return }
                        store.update(b.id) { $0.chapters = ($0.chapters ?? []) + [Chapter(title: ui.chapterTitle, page: p)] }
                        ui.chapterTitle = ""; ui.chapterPage = ""
                    }
                }
            }
        }
    }

    // MARK: Szczegóły

    func detailsSection(_ b: Book) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 8) {
                SectionTitle(text: "Szczegóły")
                Grid(alignment: .leading, horizontalSpacing: 18, verticalSpacing: 6) {
                    row("Format", b.format ?? "papier")
                    row("ISBN", b.isbn ?? "brak")
                    row("Seria", b.series.map { s in b.volume.map { "\(s), tom \($0)" } ?? s } ?? "brak")
                    row("Polecił(a)", b.recommendedBy ?? "brak")
                    row("Pożyczona", b.lentTo.map { who in b.lentOn.map { "\(who), od \(Day.pretty($0))" } ?? who } ?? "nie")
                    row("Dodana", b.addedOn.map { Day.pretty($0, "d MMMM yyyy") } ?? "brak")
                    if b.status == .wishlist {
                        row("Cena", b.price ?? "brak")
                        if let l = b.shopLink, let u = URL(string: l) { GridRow { Text("Sklep").foregroundStyle(.secondary); Link("Otwórz stronę sklepu", destination: u) } }
                    }
                }
                Text("Zmienisz to w „Edytuj i okładka”.").font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    func row(_ k: String, _ v: String) -> some View {
        GridRow { Text(k).foregroundStyle(.secondary); Text(v).textSelection(.enabled) }
    }

    func add(_ b: Book) {
        guard let n = Int(ui.pages), n > 0 else { return }
        store.addLog(b, day: Day.key(ui.date), pages: n)
        ui.pages = ""
    }
}

// MARK: - Edycja, ISBN i okładki

final class EditorUI: ObservableObject {
    @Published var book: Book
    @Published var total = ""
    @Published var start = ""
    @Published var tags = ""
    @Published var volume = ""
    @Published var pickCover = false
    @Published var downloading = false
    @Published var isbnBusy = false
    @Published var isbnMessage = ""
    @Published var lent = false
    @Published var lentDate = Date()
    let search = CoverSearch()
    init(_ b: Book) {
        book = b
        total = b.totalPages > 0 ? "\(b.totalPages)" : ""
        start = b.startPage > 0 ? "\(b.startPage)" : ""
        tags = (b.tags ?? []).joined(separator: ", ")
        volume = b.volume.map { "\($0)" } ?? ""
        lent = b.lentTo != nil
        lentDate = b.lentOn.map { Day.date($0) } ?? Date()
    }
}

struct BookEditor: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) var dismiss
    @StateObject private var ui: EditorUI
    @ObservedObject private var search: CoverSearch
    init(book: Book) {
        let model = EditorUI(book)
        _ui = StateObject(wrappedValue: model)
        search = model.search
    }

    var isNew: Bool { !store.books.contains { $0.id == ui.book.id } }

    func text(_ kp: WritableKeyPath<Book, String?>) -> Binding<String> {
        Binding(get: { ui.book[keyPath: kp] ?? "" }, set: { ui.book[keyPath: kp] = $0.isEmpty ? nil : $0 })
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(isNew ? "Nowa książka" : "Edytuj książkę").font(.serif(24, .bold))

            HStack(spacing: 10) {
                Image(systemName: "barcode.viewfinder").foregroundStyle(Color.akcent)
                TextField("ISBN z tyłu okładki (13 cyfr)", text: text(\.isbn)).textFieldStyle(.roundedBorder).frame(width: 240)
                Button("Pobierz dane") { lookupIsbn() }.disabled((ui.book.isbn ?? "").isEmpty)
                if ui.isbnBusy { ProgressView().controlSize(.small) }
                Text(ui.isbnMessage).font(.caption).foregroundStyle(.secondary)
            }

            HStack(alignment: .top, spacing: 22) {
                VStack(spacing: 10) {
                    CoverView(book: ui.book, width: 120)
                    Button("Z pliku…") { ui.pickCover = true }
                }
                Form {
                    TextField("Tytuł", text: $ui.book.title)
                    TextField("Autor", text: $ui.book.author)
                    HStack {
                        TextField("Liczba stron", text: $ui.total)
                        TextField("Jestem na stronie", text: $ui.start)
                    }
                    Picker("Status", selection: $ui.book.status) { ForEach(BookStatus.allCases, id: \.self) { Text($0.label).tag($0) } }
                    Picker("Format", selection: text(\.format)) {
                        Text("Papier").tag("")
                        Text("E-book").tag("e-book")
                        Text("Audiobook").tag("audiobook")
                    }
                    Stepper("Dni na misję: \(ui.book.missionDays)", value: $ui.book.missionDays, in: 1...60)
                    TextField("Tagi (po przecinku, np. Studia, Kosmos)", text: $ui.tags)
                    HStack {
                        TextField("Seria", text: text(\.series))
                        TextField("Tom", text: $ui.volume).frame(width: 60)
                    }
                    TextField("Kto polecił", text: text(\.recommendedBy))
                    Toggle("Pożyczona komuś", isOn: $ui.lent)
                    if ui.lent {
                        TextField("Komu", text: text(\.lentTo))
                        DatePicker("Od kiedy", selection: $ui.lentDate, displayedComponents: .date)
                    }
                    if ui.book.status == .wishlist {
                        TextField("Link do sklepu", text: text(\.shopLink))
                        TextField("Cena", text: text(\.price))
                    }
                }
                .formStyle(.grouped)
            }

            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Okładka z internetu").font(.headline)
                    Spacer()
                    if search.loading || ui.downloading { ProgressView().controlSize(.small) }
                    Button("Szukaj okładki") { search.search(title: ui.book.title, author: ui.book.author, isbn: Isbn.clean(ui.book.isbn ?? "")) }
                        .disabled(ui.book.title.trimmingCharacters(in: .whitespaces).isEmpty && (ui.book.isbn ?? "").isEmpty)
                }
                if !search.message.isEmpty { Text(search.message).font(.caption).foregroundStyle(.secondary) }
                if !search.results.isEmpty {
                    ScrollView(.horizontal) {
                        HStack(spacing: 12) {
                            ForEach(search.results) { c in
                                Button { pick(c) } label: {
                                    VStack(spacing: 4) {
                                        AsyncImage(url: c.thumb) { img in img.resizable().aspectRatio(contentMode: .fit) }
                                            placeholder: { Color.primary.opacity(0.06) }
                                            .frame(width: 70, height: 105)
                                            .clipShape(RoundedRectangle(cornerRadius: 4))
                                        Text(c.source).font(.system(size: 9)).foregroundStyle(.secondary)
                                    }
                                }
                                .buttonStyle(.plain).help(c.title)
                            }
                        }
                    }
                }
            }
            .padding(14)
            .background(Color.karta, in: RoundedRectangle(cornerRadius: 12))

            HStack {
                Spacer()
                Button("Anuluj") { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Zapisz") { saveBook() }
                    .keyboardShortcut(.defaultAction).buttonStyle(.borderedProminent)
                    .disabled(ui.book.title.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .padding(26)
        .frame(width: 680, height: 820)
        .fileImporter(isPresented: $ui.pickCover, allowedContentTypes: [.image]) { result in
            if case .success(let url) = result, let name = store.importCover(from: url) { ui.book.cover = name }
        }
    }

    func saveBook() {
        ui.book.totalPages = Int(ui.total) ?? 0
        ui.book.startPage = Int(ui.start) ?? 0
        let t = ui.tags.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        ui.book.tags = t.isEmpty ? nil : t
        ui.book.volume = Int(ui.volume)
        if ui.lent { ui.book.lentOn = Day.key(ui.lentDate) } else { ui.book.lentTo = nil; ui.book.lentOn = nil }
        store.upsert(ui.book)
        dismiss()
    }

    func lookupIsbn() {
        ui.isbnBusy = true; ui.isbnMessage = ""
        let raw = ui.book.isbn ?? ""
        Task {
            let r = await Isbn.lookup(raw)
            var coverData: Data?
            if let u = r?.coverURL, let d = await Net.get(u.absoluteString), NSImage(data: d) != nil, d.count > 2000 { coverData = d }
            await MainActor.run {
                ui.isbnBusy = false
                guard let r else { ui.isbnMessage = "Nie znalazłem tego ISBN. Wpisz dane ręcznie."; return }
                if !r.title.isEmpty { ui.book.title = r.title }
                if !r.author.isEmpty { ui.book.author = r.author }
                if r.pages > 0 { ui.total = "\(r.pages)" }
                if let d = coverData, let name = store.saveCover(data: d, ext: "jpg") { ui.book.cover = name }
                ui.isbnMessage = "Gotowe, sprawdź dane."
            }
        }
    }

    func pick(_ c: CoverCandidate) {
        ui.downloading = true
        Task {
            let data = await search.download(c)
            await MainActor.run {
                if let data, let name = store.saveCover(data: data, ext: "jpg") { ui.book.cover = name }
                ui.downloading = false
            }
        }
    }
}

// MARK: - Szybkie dodawanie po ISBN (wpisanie, kamera, zdjęcie kodu)

final class IsbnAddUI: ObservableObject {
    @Published var isbn = ""
    @Published var busy = false
    @Published var message = ""
    @Published var result: IsbnResult?
    @Published var coverData: Data?
    @Published var pages = ""
    @Published var status: BookStatus = .queue
    @Published var pickPhoto = false
    @Published var added: [String] = []
    let scanner = CameraScanner()
}

struct IsbnAddView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) var dismiss
    @StateObject private var ui = IsbnAddUI()

    var body: some View {
        IsbnAddInner(ui: ui, scanner: ui.scanner, close: { ui.scanner.stop(); dismiss() })
    }
}

struct IsbnAddInner: View {
    @EnvironmentObject var store: Store
    @ObservedObject var ui: IsbnAddUI
    @ObservedObject var scanner: CameraScanner
    let close: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Dodaj po ISBN").font(.serif(24, .bold))
                Spacer()
                Button("Gotowe") { close() }.keyboardShortcut(.cancelAction)
            }
            Text("ISBN to 13 cyfr pod kodem kreskowym z tyłu książki (zaczyna się od 978). Polskie książki szukam w katalogu Biblioteki Narodowej.")
                .font(.callout).foregroundStyle(.secondary)

            HStack(spacing: 10) {
                TextField("978…", text: $ui.isbn).textFieldStyle(.roundedBorder).font(.title3.monospacedDigit()).frame(width: 220)
                    .onSubmit { lookup() }
                Button("Szukaj") { lookup() }.buttonStyle(.borderedProminent).disabled(Isbn.clean(ui.isbn).count < 10)
                Button { scanner.running ? scanner.stop() : scanner.start() } label: {
                    Label(scanner.running ? "Zatrzymaj kamerę" : "Skanuj kamerą", systemImage: "barcode.viewfinder")
                }
                Button { ui.pickPhoto = true } label: { Label("Zdjęcie kodu", systemImage: "photo") }
                if ui.busy { ProgressView().controlSize(.small) }
            }
            if !scanner.error.isEmpty { Text(scanner.error).font(.caption).foregroundStyle(Color.akcent) }

            if scanner.running {
                ZStack {
                    CameraPreview(session: scanner.session)
                    RoundedRectangle(cornerRadius: 8).stroke(Color.akcent, lineWidth: 3).frame(width: 260, height: 120)
                    Text("Trzymaj kod kreskowy w ramce, 15 do 20 cm od kamery").font(.caption.weight(.semibold))
                        .padding(6).background(.regularMaterial, in: Capsule()).frame(maxHeight: .infinity, alignment: .bottom).padding(10)
                }
                .frame(height: 240)
                .clipShape(RoundedRectangle(cornerRadius: 12))
            }

            if !ui.message.isEmpty { Text(ui.message).foregroundStyle(.secondary) }

            if let r = ui.result {
                HStack(alignment: .top, spacing: 18) {
                    Group {
                        if let d = ui.coverData, let img = NSImage(data: d) {
                            Image(nsImage: img).resizable().aspectRatio(contentMode: .fill)
                        } else {
                            ZStack { Color.akcent.opacity(0.14); Image(systemName: "book.closed").font(.largeTitle).foregroundStyle(Color.akcent) }
                        }
                    }
                    .frame(width: 100, height: 150).clipShape(RoundedRectangle(cornerRadius: 4)).shadow(radius: 5, y: 3)
                    VStack(alignment: .leading, spacing: 8) {
                        Text(r.title).font(.serif(20, .bold))
                        Text(r.author).foregroundStyle(.secondary)
                        HStack {
                            Text("Stron:")
                            TextField("liczba", text: $ui.pages).frame(width: 70).textFieldStyle(.roundedBorder)
                        }
                        Picker("Dodaj jako", selection: $ui.status) {
                            Text("W kolejce").tag(BookStatus.queue)
                            Text("Lista życzeń").tag(BookStatus.wishlist)
                            Text("Przeczytana").tag(BookStatus.done)
                            Text("Czytam teraz").tag(BookStatus.reading)
                        }
                        .frame(width: 260)
                        Button("Dodaj do biblioteki") { add(r) }.buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction)
                    }
                }
                .padding(16)
                .background(Color.karta, in: RoundedRectangle(cornerRadius: 14))
            }

            if !ui.added.isEmpty {
                Text("Dodane: " + ui.added.joined(separator: ", ")).font(.caption).foregroundStyle(Color.sukces)
            }
            Spacer(minLength: 0)
        }
        .padding(26)
        .frame(width: 640, height: scanner.running ? 680 : 470)
        .onReceive(scanner.$code) { c in if let c { ui.isbn = c; lookup() } }
        .onDisappear { scanner.stop() }
        .fileImporter(isPresented: $ui.pickPhoto, allowedContentTypes: [.image]) { r in
            guard case .success(let url) = r else { return }
            ui.busy = true
            Task {
                let code = await Barcode.detect(in: url)
                await MainActor.run {
                    ui.busy = false
                    if let code { ui.isbn = code; lookup() } else { ui.message = "Nie widzę kodu na zdjęciu. Zrób zdjęcie bliżej i prosto." }
                }
            }
        }
    }

    func lookup() {
        let isbn = Isbn.clean(ui.isbn)
        guard isbn.count >= 10 else { return }
        if store.books.contains(where: { Isbn.clean($0.isbn ?? "") == isbn }) { ui.message = "Ta książka już jest w bibliotece."; return }
        ui.busy = true; ui.message = ""; ui.result = nil; ui.coverData = nil
        Task {
            let r = await Isbn.lookup(isbn)
            var data: Data?
            if let u = r?.coverURL, let d = await Net.get(u.absoluteString), NSImage(data: d) != nil, d.count > 2000 { data = d }
            await MainActor.run {
                ui.busy = false
                ui.result = r
                ui.coverData = data
                ui.pages = (r?.pages ?? 0) > 0 ? "\(r!.pages)" : ""
                if r == nil { ui.message = "Nie znalazłem książki o ISBN \(isbn). Dodaj ją ręcznie przyciskiem „Dodaj książkę”." }
            }
        }
    }

    func add(_ r: IsbnResult) {
        var b = Book(title: r.title, author: r.author, totalPages: Int(ui.pages) ?? 0, startPage: 0, status: ui.status)
        b.isbn = Isbn.clean(ui.isbn)
        if ui.status == .done { b.finishedOn = Day.today; b.startPage = b.totalPages }
        if let d = ui.coverData { b.cover = store.saveCover(data: d, ext: "jpg") }
        store.upsert(b)
        ui.added.append(r.title)
        ui.result = nil; ui.coverData = nil; ui.isbn = ""; ui.pages = ""
        ui.message = "Dodane. Możesz skanować następną książkę."
    }
}
