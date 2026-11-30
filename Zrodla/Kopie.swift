import Foundation

struct DailyBackup: Identifiable {
    let day: String
    let url: URL
    var id: String { day }
}

extension Store {
    static let backupLimit = 14

    var dailyBackups: [DailyBackup] {
        let files = (try? FileManager.default.contentsOfDirectory(at: backupsFolder, includingPropertiesForKeys: nil)) ?? []
        return files.compactMap { url in
            guard let match = url.lastPathComponent.wholeMatch(of: #/dane-(\d{4}-\d{2}-\d{2})\.json/#) else { return nil }
            return DailyBackup(day: String(match.1), url: url)
        }
        .sorted { $0.day > $1.day }
    }

    /// Zapisuje stan sprzed pierwszej zmiany danego dnia. Uszkodzonego pliku nie kopiuje.
    func backUpToday() {
        let copy = backupsFolder.appendingPathComponent("dane-\(Day.today).json")
        guard !FileManager.default.fileExists(atPath: copy.path),
              let data = try? Data(contentsOf: file),
              (try? JSONDecoder().decode(DataFile.self, from: data)) != nil else { return }
        do {
            try FileManager.default.createDirectory(at: backupsFolder, withIntermediateDirectories: true)
            try data.write(to: copy, options: .atomic)
        } catch { return }
        for old in dailyBackups.dropFirst(Store.backupLimit) { try? FileManager.default.removeItem(at: old.url) }
    }

    func restore(_ backup: DailyBackup) -> Bool {
        guard let data = try? Data(contentsOf: backup.url),
              (try? JSONDecoder().decode(DataFile.self, from: data)) != nil else { return false }
        if loadError == nil {
            let stamp = "\(Int(Date().timeIntervalSince1970))-\(UUID().uuidString.prefix(4))"
            let current = backupsFolder.appendingPathComponent("przed-przywroceniem-\(stamp).json")
            guard let now = encoded(), (try? now.write(to: current, options: .atomic)) != nil else { return false }
        }
        return importBackup(data)
    }
}
