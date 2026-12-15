import Foundation

// Wspólne dla Maca i iPhone'a: wyszukiwanie okładek i danych po ISBN.

// MARK: - Okładki (Apple Books i Open Library)

struct CoverCandidate: Identifiable, Hashable {
    let id = UUID()
    let thumb: URL
    let full: URL
    let title: String
    let source: String
}

enum Net {
    static func get(_ s: String) async -> Data? {
        guard let u = URL(string: s) else { return nil }
        return try? await URLSession.shared.data(from: u).0
    }
    static func json(_ s: String) async -> [String: Any]? {
        guard let d = await get(s) else { return nil }
        return try? JSONSerialization.jsonObject(with: d) as? [String: Any]
    }
    static func q(_ s: String) -> String { s.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? s }
}

final class CoverSearch: ObservableObject {
    @Published var results: [CoverCandidate] = []
    @Published var loading = false
    @Published var message = ""

    func search(title: String, author: String, isbn: String = "") {
        let term = "\(title) \(author)".trimmingCharacters(in: .whitespaces)
        guard !term.isEmpty || !isbn.isEmpty else { return }
        loading = true; message = ""; results = []
        Task {
            let byIsbn = isbn.isEmpty ? [] : CoverSearch.isbnCovers(isbn)
            let fromApple = await CoverSearch.apple(term)
            let fromOL = await CoverSearch.openLibrary(title: title, author: author)
            let found = byIsbn + fromApple + fromOL
            await MainActor.run {
                self.results = found
                self.loading = false
                self.message = found.isEmpty ? "Nie znalazłem okładki. Dodaj ją z pliku albo zrób zdjęcie książki." : ""
            }
        }
    }

    static func isbnCovers(_ isbn: String) -> [CoverCandidate] {
        guard let t = URL(string: "https://covers.openlibrary.org/b/isbn/\(isbn)-M.jpg?default=false"),
              let f = URL(string: "https://covers.openlibrary.org/b/isbn/\(isbn)-L.jpg?default=false") else { return [] }
        return [CoverCandidate(thumb: t, full: f, title: "ISBN \(isbn)", source: "ISBN")]
    }

    static func apple(_ term: String) async -> [CoverCandidate] {
        guard !term.isEmpty, let json = await Net.json("https://itunes.apple.com/search?term=\(Net.q(term))&country=pl&media=ebook&limit=8"),
              let items = json["results"] as? [[String: Any]] else { return [] }
        return items.compactMap { r in
            guard let art = r["artworkUrl100"] as? String,
                  let thumb = URL(string: art.replacingOccurrences(of: "100x100bb", with: "300x300bb")),
                  let full = URL(string: art.replacingOccurrences(of: "100x100bb", with: "1000x1000bb")) else { return nil }
            return CoverCandidate(thumb: thumb, full: full, title: r["trackName"] as? String ?? "", source: "Apple Books")
        }
    }

    static func openLibrary(title: String, author: String) async -> [CoverCandidate] {
        guard !title.isEmpty, let json = await Net.json("https://openlibrary.org/search.json?title=\(Net.q(title))&author=\(Net.q(author))&limit=8&fields=title,cover_i"),
              let docs = json["docs"] as? [[String: Any]] else { return [] }
        return docs.compactMap { d in
            guard let id = d["cover_i"] as? Int,
                  let thumb = URL(string: "https://covers.openlibrary.org/b/id/\(id)-M.jpg"),
                  let full = URL(string: "https://covers.openlibrary.org/b/id/\(id)-L.jpg") else { return nil }
            return CoverCandidate(thumb: thumb, full: full, title: d["title"] as? String ?? "", source: "Open Library")
        }
    }

    func download(_ c: CoverCandidate) async -> Data? {
        guard let d = await Net.get(c.full.absoluteString), PlatformImage(data: d) != nil else { return nil }
        return d
    }
}

// MARK: - Dane książki po ISBN

struct IsbnResult {
    var title = ""
    var author = ""
    var pages = 0
    var coverURL: URL?
}

enum Isbn {
    static func clean(_ s: String) -> String { s.filter { $0.isNumber || $0 == "X" || $0 == "x" }.uppercased() }

    /// Kolejno: Biblioteka Narodowa (najlepsza dla polskich książek), Open Library, Apple Books.
    static func lookup(_ raw: String) async -> IsbnResult? {
        let isbn = clean(raw)
        guard isbn.count == 10 || isbn.count == 13 else { return nil }
        var r = await bn(isbn) ?? IsbnResult()
        if r.title.isEmpty || r.pages == 0, let j = await Net.json("https://openlibrary.org/isbn/\(isbn).json") {
            if r.title.isEmpty {
                r.title = (j["title"] as? String) ?? ""
                if let sub = j["subtitle"] as? String, !sub.isEmpty { r.title += ". " + sub }
            }
            if r.pages == 0 { r.pages = (j["number_of_pages"] as? Int) ?? 0 }
            if r.author.isEmpty, let authors = j["authors"] as? [[String: Any]], let key = authors.first?["key"] as? String,
               let a = await Net.json("https://openlibrary.org\(key).json") { r.author = (a["name"] as? String) ?? "" }
            if let covers = j["covers"] as? [Int], let c = covers.first(where: { $0 > 0 }) {
                r.coverURL = URL(string: "https://covers.openlibrary.org/b/id/\(c)-L.jpg")
            }
        }
        if r.title.isEmpty, let j = await Net.json("https://itunes.apple.com/lookup?isbn=\(isbn)&country=pl"),
           let d = (j["results"] as? [[String: Any]])?.first {
            r.title = (d["trackName"] as? String) ?? ""
            r.author = (d["artistName"] as? String) ?? ""
        }
        guard !r.title.isEmpty else { return nil }
        let shortTitle = r.title.components(separatedBy: ". ").first ?? r.title
        if r.author.isEmpty, let j = await Net.json("https://openlibrary.org/search.json?isbn=\(isbn)&fields=author_name&limit=1"),
           let a = ((j["docs"] as? [[String: Any]])?.first?["author_name"] as? [String])?.first { r.author = a }
        if r.coverURL == nil {
            r.coverURL = await CoverSearch.apple("\(shortTitle) \(r.author)").first?.full
        }
        if r.coverURL == nil {
            r.coverURL = await CoverSearch.openLibrary(title: shortTitle, author: r.author).first?.full
        }
        return r
    }

    /// Katalog Biblioteki Narodowej: tytuł (MARC 245), autor (100), liczba stron (300).
    static func bn(_ isbn: String) async -> IsbnResult? {
        guard let j = await Net.json("https://data.bn.org.pl/api/institutions/bibs.json?isbnIssn=\(isbn)&limit=3"),
              let bibs = j["bibs"] as? [[String: Any]], !bibs.isEmpty else { return nil }
        let bib = bibs.first { ($0["kind"] as? String) == "książka" } ?? bibs[0]
        let fields = (bib["marc"] as? [String: Any])?["fields"] as? [[String: Any]] ?? []
        func sub(_ tag: String, _ code: String) -> String? {
            for f in fields {
                guard let v = f[tag] as? [String: Any], let subs = v["subfields"] as? [[String: String]] else { continue }
                for s in subs { if let x = s[code] { return x } }
            }
            return nil
        }
        func tidy(_ s: String) -> String {
            s.trimmingCharacters(in: CharacterSet(charactersIn: " /:;,.=").union(.whitespaces))
        }
        var r = IsbnResult()
        r.title = tidy(sub("245", "a") ?? (bib["title"] as? String ?? ""))
        if let b = sub("245", "b") { let t = tidy(b); if !t.isEmpty && t.count < 60 { r.title += ". " + t.prefix(1).uppercased() + t.dropFirst() } }
        if let a = sub("100", "a") {
            let parts = tidy(a).components(separatedBy: ", ")
            r.author = parts.count == 2 ? "\(parts[1]) \(parts[0])" : tidy(a)
        }
        if let p = sub("300", "a"), let n = Int(p.prefix { $0.isNumber }) { r.pages = n }
        return r.title.isEmpty ? nil : r
    }
}
