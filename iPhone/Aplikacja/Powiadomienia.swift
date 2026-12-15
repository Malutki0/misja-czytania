import SwiftUI
import UIKit
import UserNotifications

// MARK: - Pytanie na ekranie blokady

/// Wieczorem przychodzi pytanie „Ile dziś przeczytałeś?”. Przytrzymanie powiadomienia
/// pokazuje pole do wpisania liczby stron. Odpowiedź trafia od razu do misji, bez otwierania aplikacji.
enum Notifier {
    static let pytanie = "PYTANIE_STRONY"
    static let wpisz = "WPISZ_STRONY"
    static let wolne = "DZIEN_WOLNY"

    static func registerCategories() {
        let wpiszAkcja = UNTextInputNotificationAction(identifier: wpisz, title: "Wpisz strony",
                                                       options: [], textInputButtonTitle: "Zapisz",
                                                       textInputPlaceholder: "Ile stron dziś?")
        let wolneAkcja = UNNotificationAction(identifier: wolne, title: "Dziś dzień wolny", options: [])
        let kategoria = UNNotificationCategory(identifier: pytanie, actions: [wpiszAkcja, wolneAkcja],
                                               intentIdentifiers: [], options: [])
        UNUserNotificationCenter.current().setNotificationCategories([kategoria])
    }

    static func requestPermission(_ gotowe: @escaping (Bool) -> Void = { _ in }) {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { ok, _ in
            DispatchQueue.main.async {
                if ok { reschedule(.shared) }
                gotowe(ok)
            }
        }
    }

    static func reschedule(_ store: Store) {
        let center = UNUserNotificationCenter.current()
        center.getPendingNotificationRequests { stare in
            let id = stare.map(\.identifier).filter { $0.hasPrefix("misja-") }
            center.removePendingNotificationRequests(withIdentifiers: id)
            DispatchQueue.main.async { zaplanuj(store, center) }
        }
    }

    private static func zaplanuj(_ store: Store, _ center: UNUserNotificationCenter) {
        let s = store.settings
        guard let b = store.activeBook else { return }
        let teraz = Date()

        func dodaj(_ id: String, dzien: String, godzina: Int, minuta: Int, tytul: String, tresc: String, pytanie: Bool) {
            var c = Day.cal.dateComponents([.year, .month, .day], from: Day.date(dzien))
            c.hour = godzina; c.minute = minuta
            guard let kiedy = Day.cal.date(from: c), kiedy > teraz else { return }
            let t = UNMutableNotificationContent()
            t.title = tytul
            t.body = tresc
            t.sound = .default
            t.threadIdentifier = "misja"
            if pytanie { t.categoryIdentifier = Notifier.pytanie }
            center.add(UNNotificationRequest(identifier: id, content: t,
                                             trigger: UNCalendarNotificationTrigger(dateMatching: c, repeats: false)))
        }

        // Tydzień naprzód, żeby pytanie przychodziło także wtedy, gdy aplikacja długo jest zamknięta.
        for przesuniecie in 0..<7 {
            let dzien = Day.add(Day.today, przesuniecie)
            guard let m = store.mission(for: b, on: dzien), !m.isFreeDay, dzien >= (b.missionStart ?? dzien) else { continue }
            let przeczytane = store.pages(on: dzien, book: b)
            let dokladnie = przesuniecie == 0
            if s.morningReminder {
                dodaj("misja-rano-\(dzien)", dzien: dzien, godzina: s.morningHour, minuta: s.morningMinute,
                      tytul: "Misja dnia: \(b.title)",
                      tresc: dokladnie ? "Cel na dziś: \(Odmiana.stron(m.target)), do strony \(m.targetPage)."
                                       : "Otwórz aplikację, żeby zobaczyć dzisiejszy cel.",
                      pytanie: false)
            }
            if s.eveningReminder, !(dokladnie && przeczytane >= m.target) {
                let zostalo = max(0, m.target - przeczytane)
                dodaj("misja-wieczor-\(dzien)", dzien: dzien, godzina: s.eveningHour, minuta: s.eveningMinute,
                      tytul: "Ile dziś przeczytałeś?",
                      tresc: dokladnie && przeczytane > 0
                          ? "\(b.title): do misji brakuje \(Odmiana.stron(zostalo)). Przytrzymaj, żeby wpisać strony."
                          : "\(b.title). Przytrzymaj powiadomienie i wpisz liczbę stron.",
                      pytanie: true)
            }
        }
    }

    /// Odpowiedź z ekranu blokady.
    static func handle(_ odp: UNNotificationResponse, store: Store) {
        let dzien = Day.key(odp.notification.date)
        guard let b = store.activeBook else { return }
        switch odp.actionIdentifier {
        case wpisz:
            let tekst = (odp as? UNTextInputNotificationResponse)?.userText ?? ""
            guard var strony = Int(tekst.filter(\.isNumber).prefix(5)), strony > 0 else {
                potwierdz("Nie zapisałem", "Wpisz samą liczbę stron, na przykład 25.")
                return
            }
            if b.totalPages > 0 { strony = min(strony, max(0, b.totalPages - store.currentPage(b))) }
            guard strony > 0 else { return }
            store.addLog(b, day: dzien, pages: strony)
            let cel = store.logs.filter { $0.day == dzien }.map(\.target).max() ?? 0
            let razem = store.pages(on: dzien)
            if store.dayMet(dzien) {
                potwierdz("Misja dnia na 100%", "Zapisane: \(Odmiana.stron(strony)). Seria: \(Odmiana.dni(store.streak)).")
            } else {
                potwierdz("Zapisane: \(Odmiana.stron(strony))", "Do misji dnia brakuje jeszcze \(Odmiana.stron(max(0, cel - razem))).")
            }
        case wolne:
            if !store.isFree(dzien) { store.toggleFreeDay(dzien) }
            potwierdz("Dzień wolny zapisany", "Seria się nie przerwie. Cel rozłoży się na pozostałe dni.")
        default:
            break
        }
    }

    static func potwierdz(_ tytul: String, _ tresc: String) {
        let t = UNMutableNotificationContent()
        t.title = tytul
        t.body = tresc
        t.threadIdentifier = "misja"
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "potwierdzenie-\(UUID().uuidString)", content: t, trigger: nil))
    }

    /// Próbne pytanie po kilku sekundach, żeby sprawdzić, jak wygląda na ekranie blokady.
    static func probne() {
        let t = UNMutableNotificationContent()
        t.title = "Ile dziś przeczytałeś?"
        t.body = "Przytrzymaj powiadomienie i wpisz liczbę stron."
        t.sound = .default
        t.categoryIdentifier = pytanie
        t.threadIdentifier = "misja"
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "probne-pytanie", content: t,
                                                                     trigger: UNTimeIntervalNotificationTrigger(timeInterval: 5, repeats: false)))
    }
}

// MARK: - Wibracje zamiast dźwięków z Maca

enum Effects {
    enum Kind { case mission, book, badge }
    static func play(_ store: Store, _ k: Kind) {
        guard store.settings.sound else { return }
        switch k {
        case .mission, .book: UINotificationFeedbackGenerator().notificationOccurred(.success)
        case .badge: UIImpactFeedbackGenerator(style: .soft).impactOccurred()
        }
    }
}

// Na Macu skróty „Czytanie start” i „Czytanie stop”. Na iPhonie tryb skupienia włącza się w Centrum sterowania.
enum Focus {
    static func run(_ name: String) {}
}
