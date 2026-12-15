import SwiftUI
import PhotosUI
import VisionKit

struct BibliotekaEkran: View {
    @EnvironmentObject var store: Store
    @Environment(\.colorScheme) private var schemat
    @State private var szukaj = ""
    @State private var filtr: BookStatus?
    @State private var nowa = false

    private var lista: [Book] {
        store.books.filter { b in
            (filtr == nil || b.status == filtr)
                && (szukaj.isEmpty || "\(b.title) \(b.author)".localizedCaseInsensitiveContains(szukaj))
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            chip("Wszystkie", nil)
                            ForEach(BookStatus.allCases, id: \.self) { chip($0.label, $0) }
                        }
                        .padding(.horizontal, 18)
                    }
                    .padding(.horizontal, -18)

                    if lista.isEmpty {
                        ContentUnavailableView(store.books.isEmpty ? "Pusta półka" : "Nic tu nie ma",
                                               systemImage: "books.vertical",
                                               description: Text(store.books.isEmpty ? "Dodaj pierwszą książkę przyciskiem plus." : "Zmień filtr albo wyszukiwanie."))
                            .padding(.top, 40)
                    } else {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 16, alignment: .top)], spacing: 24) {
                            ForEach(lista) { b in
                                NavigationLink(value: b.id) { kafelek(b) }.buttonStyle(.plain)
                            }
                        }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 30)
            }
            .background(Color.tlo)
            .navigationTitle("Biblioteka")
            .searchable(text: $szukaj, prompt: "Tytuł albo autor")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { nowa = true } label: { Image(systemName: "plus") }
                        .accessibilityLabel("Dodaj książkę")
                }
            }
            .navigationDestination(for: UUID.self) { id in SzczegolyKsiazki(id: id) }
            .sheet(isPresented: $nowa) { FormularzKsiazki(edytowana: nil) }
        }
    }

    private func chip(_ nazwa: String, _ s: BookStatus?) -> some View {
        Button(nazwa) { withAnimation(.snappy) { filtr = s } }
            .font(.subheadline.weight(.medium))
            .padding(.horizontal, 15).frame(height: 36)
            .foregroundStyle(filtr == s ? (schemat == .dark ? Color.black.opacity(0.85) : .white) : Color.tekst)
            .background(filtr == s ? Color.akcent : Color.karta, in: Capsule())
            .accessibilityAddTraits(filtr == s ? .isSelected : [])
    }

    private func kafelek(_ b: Book) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            GeometryReader { g in Okladka(book: b, szerokosc: g.size.width) }
                .aspectRatio(2 / 3, contentMode: .fit)
            Text(b.title).font(.footnote.weight(.semibold)).foregroundStyle(Color.tekst).lineLimit(2)
            Text(podpis(b)).font(.caption).foregroundStyle(Color.drugi).lineLimit(1)
        }
    }

    private func podpis(_ b: Book) -> String {
        switch b.status {
        case .wishlist, .paused: return b.status.label
        case .done: return b.rating.map { "Ocena \($0) na 5" } ?? "Przeczytana"
        default:
            if b.totalPages == 0 { return "Uzupełnij strony" }
            return b.status == .reading ? "\(Int(store.progress(b) * 100))%" : Odmiana.stron(b.totalPages)
        }
    }
}

// MARK: - Szczegóły książki

struct SzczegolyKsiazki: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var wroc
    let id: UUID
    @State private var edytuj = false
    @State private var usun = false
    @State private var notatka = ""
    @State private var rodzaj: NoteKind = .quote
    @State private var stronaNotatki = ""

    var body: some View {
        if let b = store.book(id) { tresc(b) } else { ContentUnavailableView("Książki już nie ma", systemImage: "book.closed") }
    }

    private func pole(_ wartosc: KeyPath<Book, String?>, _ zapis: @escaping (inout Book, String?) -> Void) -> Binding<String> {
        Binding(get: { store.book(id)?[keyPath: wartosc] ?? "" },
                set: { v in store.update(id) { zapis(&$0, v.isEmpty ? nil : v) } })
    }

    private func lekcja(_ i: Int) -> Binding<String> {
        Binding(get: {
            let l = store.book(id)?.lessons ?? []
            return i < l.count ? l[i] : ""
        }, set: { v in
            store.update(id) { b in
                var l = b.lessons ?? []
                while l.count < 3 { l.append("") }
                l[i] = v
                let pelne = l.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
                b.lessons = pelne.isEmpty ? nil : pelne
            }
        })
    }

    private func tresc(_ b: Book) -> some View {
        List {
            Section {
                HStack(alignment: .top, spacing: 16) {
                    Okladka(book: b, szerokosc: 96)
                    VStack(alignment: .leading, spacing: 6) {
                        Text(b.title).font(.szeryf(.title2))
                        Text(b.author).foregroundStyle(Color.drugi)
                        if b.totalPages > 0 {
                            Text("Strona \(store.currentPage(b)) z \(b.totalPages)").font(.subheadline).padding(.top, 4)
                            Pasek(wartosc: store.progress(b), wysokosc: 6)
                        }
                        if b.status == .done, let k = b.finishedOn {
                            Text("Skończona \(Day.pretty(k, "d MMMM yyyy"))").font(.footnote).foregroundStyle(Color.sukces)
                        }
                    }
                }
                .padding(.vertical, 6)
                .listRowSeparator(.hidden)
                if b.status != .reading && b.status != .done {
                    Button("Czytaj teraz") { store.startNow(b); wroc() }.buttonStyle(.glowny)
                        .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 12, trailing: 16))
                        .listRowSeparator(.hidden)
                }
                Picker("Status", selection: Binding(get: { b.status }, set: { store.setStatus(b, $0) })) {
                    ForEach(BookStatus.allCases, id: \.self) { Text($0.label).tag($0) }
                }
            }

            Section("Ocena") {
                HStack(spacing: 4) {
                    ForEach(1...5, id: \.self) { i in
                        Button {
                            store.update(id) { $0.rating = $0.rating == i ? nil : i }
                        } label: {
                            Image(systemName: i <= (b.rating ?? 0) ? "star.fill" : "star")
                                .font(.title2)
                                .foregroundStyle(i <= (b.rating ?? 0) ? Color.akcent : Color.drugi)
                                .frame(width: 44, height: 40)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Ocena \(i) na 5")
                    }
                }
                TextField("Co myślisz o tej książce?", text: pole(\.review) { $0.review = $1 }, axis: .vertical)
                    .lineLimit(3...8)
            }

            Section("3 lekcje") {
                ForEach(0..<3, id: \.self) { i in TextField("Lekcja \(i + 1)", text: lekcja(i), axis: .vertical) }
            }

            Section {
                TextField("np. Po kolacji odkładam telefon", text: pole(\.step) { b, v in b.step = v; b.stepDone = nil }, axis: .vertical)
                if !(b.step ?? "").isEmpty {
                    Toggle("Zrobione", isOn: Binding(get: { b.stepDone == true }, set: { v in store.update(id) { $0.stepDone = v } }))
                }
            } header: { Text("Jeden krok po lekturze") } footer: {
                Text("Co zmienisz dzięki tej książce? Krok czeka na ekranie Dziś, aż go odhaczysz.")
            }

            Section("Notatki i cytaty") {
                TextField("Cytat albo myśl", text: $notatka, axis: .vertical).lineLimit(2...6)
                HStack {
                    Picker("Rodzaj", selection: $rodzaj) {
                        ForEach(NoteKind.allCases, id: \.self) { Text($0.label).tag($0) }
                    }
                    .labelsHidden()
                    TextField("strona", text: $stronaNotatki).keyboardType(.numberPad).frame(width: 70)
                    Spacer()
                    Button("Zapisz") {
                        store.addNote(b, kind: rodzaj, text: notatka, page: Int(stronaNotatki))
                        notatka = ""; stronaNotatki = ""
                    }
                    .fontWeight(.semibold)
                    .disabled(notatka.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                ForEach(store.notes(for: b)) { n in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(n.text).font(n.kind == .quote ? .system(.body, design: .serif).italic() : .body)
                        Text("\(n.kind.label)\(n.page.map { ", s. \($0)" } ?? ""), \(Day.pretty(n.created))")
                            .font(.caption).foregroundStyle(Color.drugi)
                    }
                    .swipeActions { Button("Usuń", role: .destructive) { store.deleteNote(n) } }
                }
            }

            let wpisy = store.logs(for: b)
            if !wpisy.isEmpty {
                Section("Historia") {
                    ForEach(wpisy) { l in
                        HStack {
                            Text(Day.pretty(l.day, "EEE, d MMMM"))
                            Spacer()
                            Text(Odmiana.stron(l.pages)).fontWeight(.semibold)
                                .foregroundStyle(l.target > 0 && l.pages >= l.target ? Color.sukces : Color.tekst)
                        }
                        .swipeActions { Button("Usuń", role: .destructive) { store.deleteLog(l) } }
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color.tlo)
        .scrollDismissesKeyboard(.interactively)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            Menu {
                Button { edytuj = true } label: { Label("Edytuj", systemImage: "pencil") }
                Button(role: .destructive) { usun = true } label: { Label("Usuń książkę", systemImage: "trash") }
            } label: { Image(systemName: "ellipsis.circle") }
        }
        .sheet(isPresented: $edytuj) { FormularzKsiazki(edytowana: b) }
        .confirmationDialog("Usunąć „\(b.title)”?", isPresented: $usun, titleVisibility: .visible) {
            Button("Usuń razem z historią", role: .destructive) { store.delete(b); wroc() }
        } message: { Text("Znikną też wpisy i notatki tej książki.") }
    }
}

// MARK: - Nowa książka i edycja

struct FormularzKsiazki: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var zamknij
    let edytowana: Book?

    @State private var isbn = ""
    @State private var tytul = ""
    @State private var autor = ""
    @State private var strony = ""
    @State private var odStrony = ""
    @State private var dni = 7
    @State private var status: BookStatus = .queue
    @State private var start = Date()
    @State private var okladkaURL: URL?
    @State private var zdjecie: PhotosPickerItem?
    @State private var daneZdjecia: Data?
    @State private var szukam = false
    @State private var wynik = ""
    @State private var skaner = false
    @State private var zaladowane = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        TextField("ISBN z tyłu okładki", text: $isbn).keyboardType(.numberPad)
                        if szukam { ProgressView() } else {
                            Button("Szukaj") { Task { await szukajIsbn() } }.disabled(isbn.count < 10)
                        }
                    }
                    if DataScannerViewController.isSupported {
                        Button { skaner = true } label: { Label("Zeskanuj kod kreskowy", systemImage: "barcode.viewfinder") }
                    }
                } footer: { if !wynik.isEmpty { Text(wynik) } }

                Section {
                    HStack(alignment: .top, spacing: 14) {
                        podgladOkladki
                        VStack(spacing: 10) {
                            TextField("Tytuł", text: $tytul, axis: .vertical).font(.headline)
                            Divider()
                            TextField("Autor", text: $autor)
                        }
                    }
                    PhotosPicker(selection: $zdjecie, matching: .images) {
                        Label(okladkaURL == nil && daneZdjecia == nil ? "Dodaj okładkę ze zdjęć" : "Zmień okładkę", systemImage: "photo")
                    }
                }

                Section("Misja") {
                    LabeledContent("Liczba stron") {
                        TextField("np. 320", text: $strony).keyboardType(.numberPad).multilineTextAlignment(.trailing)
                    }
                    LabeledContent("Zaczynam od strony") {
                        TextField("0", text: $odStrony).keyboardType(.numberPad).multilineTextAlignment(.trailing)
                    }
                    Stepper("Dni na misję: \(dni)", value: $dni, in: 1...365)
                    Picker("Status", selection: $status) {
                        ForEach(BookStatus.allCases, id: \.self) { Text($0.label).tag($0) }
                    }
                    DatePicker("Początek misji", selection: $start, displayedComponents: .date)
                }
                if let s = Int(strony), s > 0, dni > 0 {
                    Section { Text("Około \(Odmiana.stron((max(0, s - (Int(odStrony) ?? 0)) + dni - 1) / dni)) dziennie.").foregroundStyle(Color.drugi) }
                }
            }
            .navigationTitle(edytowana == nil ? "Nowa książka" : "Edycja")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Anuluj") { zamknij() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Zapisz") { Task { await zapisz() } }
                        .fontWeight(.semibold)
                        .disabled(tytul.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear(perform: wczytaj)
            .onChange(of: zdjecie) { _, z in
                Task { if let d = try? await z?.loadTransferable(type: Data.self) { daneZdjecia = d; okladkaURL = nil } }
            }
            .sheet(isPresented: $skaner) {
                SkanerISBN { kod in
                    skaner = false
                    isbn = kod
                    Task { await szukajIsbn() }
                }
                .ignoresSafeArea()
            }
        }
    }

    @ViewBuilder
    private var podgladOkladki: some View {
        Group {
            if let d = daneZdjecia, let img = UIImage(data: d) {
                Image(uiImage: img).resizable().scaledToFill()
            } else if let u = okladkaURL {
                AsyncImage(url: u) { $0.resizable().scaledToFill() } placeholder: { Color.pusta }
            } else if let b = edytowana, let img = store.coverImage(b) {
                Image(uiImage: img).resizable().scaledToFill()
            } else {
                ZStack { Color.akcent.opacity(0.15); Image(systemName: "book.closed").foregroundStyle(Color.akcent) }
            }
        }
        .frame(width: 60, height: 90)
        .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
    }

    private func wczytaj() {
        guard !zaladowane else { return }
        zaladowane = true
        guard let b = edytowana else {
            status = store.activeBook == nil ? .reading : .queue
            return
        }
        isbn = b.isbn ?? ""; tytul = b.title; autor = b.author
        strony = b.totalPages > 0 ? "\(b.totalPages)" : ""
        odStrony = b.startPage > 0 ? "\(b.startPage)" : ""
        dni = b.missionDays; status = b.status
        start = Day.date(b.missionStart ?? Day.today)
    }

    private func szukajIsbn() async {
        let czysty = Isbn.clean(isbn)
        guard czysty.count == 10 || czysty.count == 13 else { wynik = "ISBN ma 13 cyfr, starsze książki mają 10."; return }
        szukam = true; wynik = ""
        let r = await Isbn.lookup(czysty)
        szukam = false
        guard let r else { wynik = "Nie znalazłem tej książki. Wpisz dane ręcznie."; return }
        isbn = czysty
        tytul = r.title
        if !r.author.isEmpty { autor = r.author }
        if r.pages > 0 { strony = "\(r.pages)" }
        if daneZdjecia == nil { okladkaURL = r.coverURL }
        wynik = r.pages > 0 ? "Znalazłem: \(r.title)" : "Znalazłem, ale bez liczby stron. Sprawdź ostatnią stronę książki."
    }

    private func zapisz() async {
        var b = edytowana ?? Book(title: "", author: "", totalPages: 0, startPage: 0, status: status)
        b.title = tytul.trimmingCharacters(in: .whitespacesAndNewlines)
        b.author = autor.trimmingCharacters(in: .whitespacesAndNewlines)
        b.totalPages = Int(strony) ?? 0
        b.startPage = min(Int(odStrony) ?? 0, max(0, b.totalPages))
        b.missionDays = dni
        b.status = status
        b.missionStart = Day.key(start)
        b.isbn = isbn.isEmpty ? nil : Isbn.clean(isbn)
        if let d = daneZdjecia, let img = UIImage(data: d), let jpg = zmniejsz(img) {
            b.cover = store.saveCover(data: jpg, ext: "jpg") ?? b.cover
        } else if let u = okladkaURL, let d = await Net.get(u.absoluteString), UIImage(data: d) != nil {
            b.cover = store.saveCover(data: d, ext: "jpg") ?? b.cover
        }
        store.upsert(b)
        zamknij()
    }

    private func zmniejsz(_ img: UIImage) -> Data? {
        let w: CGFloat = 600
        guard img.size.width > w else { return img.jpegData(compressionQuality: 0.85) }
        let r = UIGraphicsImageRenderer(size: CGSize(width: w, height: img.size.height * w / img.size.width))
        return r.image { _ in img.draw(in: CGRect(origin: .zero, size: r.format.bounds.size)) }.jpegData(compressionQuality: 0.85)
    }
}

// MARK: - Skaner kodu kreskowego

struct SkanerISBN: UIViewControllerRepresentable {
    let znaleziony: (String) -> Void

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let v = DataScannerViewController(recognizedDataTypes: [.barcode(symbologies: [.ean13])],
                                          qualityLevel: .balanced, isHighlightingEnabled: true)
        v.delegate = context.coordinator
        try? v.startScanning()
        return v
    }

    func updateUIViewController(_ v: DataScannerViewController, context: Context) {}
    func makeCoordinator() -> Koordynator { Koordynator(znaleziony) }

    final class Koordynator: NSObject, DataScannerViewControllerDelegate {
        let znaleziony: (String) -> Void
        var gotowe = false
        init(_ z: @escaping (String) -> Void) { znaleziony = z }

        func dataScanner(_ s: DataScannerViewController, didAdd items: [RecognizedItem], allItems: [RecognizedItem]) {
            for case let .barcode(kod) in items {
                guard !gotowe, let t = kod.payloadStringValue, t.hasPrefix("978") || t.hasPrefix("979") else { continue }
                gotowe = true
                s.stopScanning()
                UINotificationFeedbackGenerator().notificationOccurred(.success)
                znaleziony(t)
            }
        }
    }
}
