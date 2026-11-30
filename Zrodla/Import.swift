import Foundation

enum CSV {
    static func rows(_ text: String) -> [[String]] {
        // W Swifcie "\r\n" to jeden znak, więc najpierw ujednolicam końce linii.
        var chars = Array(text.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n"))
        var separator = guessSeparator(chars)
        if chars.count > 5, String(chars[0..<4]).lowercased() == "sep=", let end = chars.firstIndex(of: "\n") {
            separator = chars[4]
            chars.removeFirst(end + 1)
        }

        var rows: [[String]] = [], row: [String] = [], field = "", quoted = false, i = 0
        func endRow() {
            row.append(field)
            if row.contains(where: { !$0.isEmpty }) { rows.append(row) }
            row = []
            field = ""
        }
        while i < chars.count {
            let c = chars[i]
            if quoted {
                if c != "\"" {
                    field.append(c)
                } else if i + 1 < chars.count, chars[i + 1] == "\"" {
                    field.append(c)
                    i += 1
                } else {
                    quoted = false
                }
            } else if c == "\"", field.isEmpty {
                quoted = true
            } else if c == separator {
                row.append(field)
                field = ""
            } else if c == "\n" {
                endRow()
            } else {
                field.append(c)
            }
            i += 1
        }
        endRow()
        return rows
    }

    private static func guessSeparator(_ chars: [Character]) -> Character {
        var counts: [Character: Int] = [:], quoted = false
        for c in chars {
            if c == "\"" { quoted.toggle() }
            if quoted { continue }
            if c == "\n" { break }
            if c == "," || c == ";" || c == "\t" { counts[c, default: 0] += 1 }
        }
        return counts.max { $0.value < $1.value }?.key ?? ","
    }
}

struct BookImport {
    enum Failure: Error { case unreadable, noTitle }

    var books: [Book] = []
    var duplicates = 0
    var withoutTitle = 0

    func count(_ status: BookStatus) -> Int { books.filter { $0.status == status }.count }

    init(_ data: Data, existing: [Book]) throws {
        guard let text = BookImport.decode(data) else { throw Failure.unreadable }
        let rows = CSV.rows(text)
        let header = (rows.first ?? []).map(BookImport.key)
        func column(_ names: String...) -> Int? { names.lazy.compactMap { header.firstIndex(of: $0) }.first }
        guard let title = column("title", "tytul") else { throw Failure.noTitle }

        let author = column("author", "autor", "autorzy")
        let pages = column("numberofpages", "pages", "liczbastron", "strony")
        let isbn13 = column("isbn13"), isbn = column("isbn")
        let myRating = column("myrating"), otherRating = column("mojaocena", "ocena", "rating")
        let read = column("dateread", "dataprzeczytania", "przeczytano")
        let added = column("dateadded", "datadodania")
        let shelf = column("exclusiveshelf", "status", "polka")
        let shelves = column("bookshelves", "tagi", "polki")
        let review = column("myreview", "recenzja", "opinia")
        let binding = column("binding", "format")

        func value(_ row: [String], _ i: Int?) -> String {
            guard let i, row.indices.contains(i) else { return "" }
            return row[i].trimmingCharacters(in: .whitespacesAndNewlines)
        }
        let body = rows.dropFirst()
        // Skalę 1 do 10 poznaję po tym, że w pliku jest ocena wyższa niż 5.
        let ratingColumn = myRating ?? otherRating
        let top = body.compactMap { BookImport.number(value($0, ratingColumn)) }.max() ?? 0
        let half = myRating == nil && top > 5

        var seen = Set(existing.flatMap { BookImport.keys($0) })
        for row in body {
            let name = value(row, title)
            guard !name.isEmpty else { withoutTitle += 1; continue }
            let finished = BookImport.day(value(row, read))
            var b = Book(title: name, author: value(row, author), totalPages: 0, startPage: 0,
                         status: BookImport.status(value(row, shelf), finished: finished != nil))
            b.totalPages = min(20_000, max(0, Int(BookImport.number(value(row, pages)) ?? 0)))
            b.isbn = BookImport.isbn(value(row, isbn13)) ?? BookImport.isbn(value(row, isbn))
            b.addedOn = BookImport.day(value(row, added)) ?? Day.today
            if let r = BookImport.number(value(row, ratingColumn)), r > 0 {
                b.rating = min(5, max(1, Int((half ? r / 2 : r).rounded())))
            }
            let text = value(row, review)
            if !text.isEmpty { b.review = text }
            let tags = value(row, shelves).split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty && !BookImport.isStatus($0) }
            if !tags.isEmpty { b.tags = tags }
            b.format = BookImport.format(value(row, binding))
            if b.status == .done {
                b.finishedOn = finished
                b.startPage = b.totalPages
            }

            let keys = BookImport.keys(b)
            guard seen.isDisjoint(with: keys) else { duplicates += 1; continue }
            seen.formUnion(keys)
            books.append(b)
        }
    }

    private static func decode(_ data: Data) -> String? {
        if data.starts(with: [0xFF, 0xFE]) || data.starts(with: [0xFE, 0xFF]) { return String(data: data, encoding: .utf16) }
        let text = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .windowsCP1250)
        return text.map { $0.hasPrefix("\u{FEFF}") ? String($0.dropFirst()) : $0 }
    }

    static func key(_ s: String) -> String {
        s.lowercased().replacingOccurrences(of: "ł", with: "l")
            .folding(options: .diacriticInsensitive, locale: Locale(identifier: "en_US_POSIX"))
            .filter { $0.isLetter || $0.isNumber }
    }

    private static func keys(_ b: Book) -> [String] {
        var out = ["t:" + key(b.title) + "|" + key(b.author)]
        if let i = isbn(b.isbn ?? "") { out.append("i:" + i) }
        return out
    }

    private static func number(_ s: String) -> Double? { Double(s.replacingOccurrences(of: ",", with: ".")) }

    /// Zwraca ISBN-13. Dziesięciocyfrowy numer zamienia na trzynastocyfrowy.
    static func isbn(_ s: String) -> String? {
        let c = s.uppercased().filter { ("0"..."9").contains($0) || $0 == "X" }
        if c.count == 13, !c.contains("X") { return c }
        guard c.count == 10, !c.dropLast().contains("X") else { return nil }
        let core = "978" + c.dropLast()
        let sum = core.enumerated().reduce(0) { $0 + ($1.element.wholeNumberValue ?? 0) * ($1.offset % 2 == 0 ? 1 : 3) }
        return core + String((10 - sum % 10) % 10)
    }

    private static func day(_ s: String) -> String? {
        var p = s.split(whereSeparator: { "/-. ".contains($0) }).prefix(3).map(String.init)
        guard p.count == 3 else { return nil }
        if p[2].count == 4 { p.reverse() }
        guard p[0].count == 4, let y = Int(p[0]), let m = Int(p[1]), let d = Int(p[2]) else { return nil }
        let k = String(format: "%04d-%02d-%02d", y, m, d)
        guard let date = Day.keyFormatter.date(from: k), Day.key(date) == k, k <= Day.today else { return nil }
        return k
    }

    private static let shelfNames: [BookStatus: Set<String>] = [
        .done: ["read", "przeczytana", "przeczytane", "przeczytano"],
        .queue: ["currentlyreading", "czytam", "terazczytam", "wkolejce"],
        .wishlist: ["toread", "chceprzeczytac", "listazyczen"],
        .paused: ["dnf", "didnotfinish", "abandoned", "odlozona", "odlozone", "porzucona", "porzucone"],
    ]

    private static func isStatus(_ s: String) -> Bool { shelfNames.values.contains { $0.contains(key(s)) } }

    /// Czytane książki trafiają do kolejki, żeby import nie podmienił trwającej misji.
    private static func status(_ s: String, finished: Bool) -> BookStatus {
        shelfNames.first { $0.value.contains(key(s)) }?.key ?? (finished ? .done : .wishlist)
    }

    private static func format(_ s: String) -> String? {
        let k = key(s)
        if k.contains("audio") { return "audiobook" }
        if k.contains("kindle") || k.contains("ebook") { return "e-book" }
        return nil
    }
}

extension Store {
    func add(_ new: BookImport) {
        guard !new.books.isEmpty, loadError == nil else { return }
        checkpoint()
        books += new.books
        checkBadges()
        save()
    }
}
