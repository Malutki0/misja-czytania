import SwiftUI
import AppKit
import Vision
import UserNotifications
import UniformTypeIdentifiers
import AVFoundation

// MARK: - Kod kreskowy (zdjęcie albo kamera)

enum Barcode {
    static func detect(in url: URL) async -> String? {
        let got = url.startAccessingSecurityScopedResource()
        defer { if got { url.stopAccessingSecurityScopedResource() } }
        guard let img = NSImage(contentsOf: url), let cg = img.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
        return await withCheckedContinuation { cont in
            DispatchQueue.global().async {
                let req = VNDetectBarcodesRequest()
                req.symbologies = [.ean13, .ean8]
                try? VNImageRequestHandler(cgImage: cg).perform([req])
                let code = (req.results ?? []).compactMap { $0.payloadStringValue }.first { $0.hasPrefix("97") }
                cont.resume(returning: code)
            }
        }
    }
}

final class CameraScanner: NSObject, ObservableObject, AVCaptureVideoDataOutputSampleBufferDelegate {
    @Published var code: String?
    @Published var error = ""
    @Published var running = false
    let session = AVCaptureSession()
    private let queue = DispatchQueue(label: "pl.piotrbanach.misjaczytania.skaner")
    private var last = Date.distantPast

    func start() {
        code = nil
        AVCaptureDevice.requestAccess(for: .video) { ok in
            DispatchQueue.main.async {
                guard ok else { self.error = "Brak zgody na kamerę: Ustawienia systemowe, Prywatność i ochrona, Kamera."; return }
                self.configure()
            }
        }
    }

    private func configure() {
        if session.inputs.isEmpty {
            guard let dev = AVCaptureDevice.default(for: .video), let input = try? AVCaptureDeviceInput(device: dev) else {
                error = "Ten Mac nie ma kamery. Zrób zdjęcie kodu telefonem i wybierz je z pliku."
                return
            }
            session.beginConfiguration()
            session.sessionPreset = .high
            if session.canAddInput(input) { session.addInput(input) }
            let out = AVCaptureVideoDataOutput()
            out.alwaysDiscardsLateVideoFrames = true
            out.setSampleBufferDelegate(self, queue: queue)
            if session.canAddOutput(out) { session.addOutput(out) }
            session.commitConfiguration()
        }
        running = true
        queue.async { self.session.startRunning() }
    }

    func stop() {
        running = false
        queue.async { if self.session.isRunning { self.session.stopRunning() } }
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard Date().timeIntervalSince(last) > 0.2, let pb = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        last = Date()
        let req = VNDetectBarcodesRequest()
        req.symbologies = [.ean13, .ean8]
        try? VNImageRequestHandler(cvPixelBuffer: pb).perform([req])
        if let s = (req.results ?? []).compactMap({ $0.payloadStringValue }).first(where: { $0.hasPrefix("97") }) {
            DispatchQueue.main.async {
                guard self.code == nil else { return }
                self.code = s
                NSSound(named: "Tink")?.play()
                self.stop()
            }
        }
    }
}

struct CameraPreview: NSViewRepresentable {
    let session: AVCaptureSession
    func makeNSView(context: Context) -> NSView {
        let v = NSView()
        let layer = AVCaptureVideoPreviewLayer(session: session)
        layer.videoGravity = .resizeAspectFill
        v.layer = layer
        v.wantsLayer = true
        return v
    }
    func updateNSView(_ nsView: NSView, context: Context) {}
}

// MARK: - Tekst ze zdjęcia strony

enum OCR {
    static func text(from url: URL) async -> String {
        let got = url.startAccessingSecurityScopedResource()
        defer { if got { url.stopAccessingSecurityScopedResource() } }
        guard let img = NSImage(contentsOf: url), let cg = img.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return "" }
        return await withCheckedContinuation { cont in
            let req = VNRecognizeTextRequest { r, _ in
                let lines = (r.results as? [VNRecognizedTextObservation])?.compactMap { $0.topCandidates(1).first?.string } ?? []
                cont.resume(returning: lines.joined(separator: " "))
            }
            req.recognitionLevel = .accurate
            req.recognitionLanguages = ["pl-PL", "en-US"]
            req.usesLanguageCorrection = true
            DispatchQueue.global().async { try? VNImageRequestHandler(cgImage: cg).perform([req]) }
        }
    }
}

// MARK: - Powiadomienia

enum Notifier {
    static func requestPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    static func reschedule(_ store: Store) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: ["wieczor", "rano", "wieczor-jutro", "rano-jutro"])
        let s = store.settings
        guard let b = store.activeBook else { return }
        let now = Date()

        func add(_ id: String, day: String, hour: Int, minute: Int, title: String, body: String) {
            var c = Day.cal.dateComponents([.year, .month, .day], from: Day.date(day))
            c.hour = hour; c.minute = minute
            guard let when = Day.cal.date(from: c), when > now else { return }
            let content = UNMutableNotificationContent()
            content.title = title
            content.body = body
            content.sound = .default
            center.add(UNNotificationRequest(identifier: id, content: content, trigger: UNCalendarNotificationTrigger(dateMatching: c, repeats: false)))
        }

        for (offset, suffix) in [(0, ""), (1, "-jutro")] {
            let day = Day.add(Day.today, offset)
            guard let m = store.mission(for: b, on: day), !m.isFreeDay, !m.notStarted || day >= (b.missionStart ?? day) else { continue }
            let read = store.pages(on: day, book: b)
            if s.morningReminder {
                add("rano" + suffix, day: day, hour: s.morningHour, minute: s.morningMinute,
                    title: "Misja dnia: \(b.title)", body: "Cel na dziś: \(m.target) stron, do strony \(m.targetPage).")
            }
            if s.eveningReminder, read < m.target {
                add("wieczor" + suffix, day: day, hour: s.eveningHour, minute: s.eveningMinute,
                    title: "Zostało \(m.target - read) stron do misji dnia",
                    body: "\(b.title): seria \(store.streak) dni. Jeszcze dziś możesz ją utrzymać.")
            }
        }
    }
}

// MARK: - Tryb skupienia (skróty macOS „Czytanie start” i „Czytanie stop”)

enum Focus {
    static func run(_ name: String) {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/shortcuts")
        p.arguments = ["run", name]
        try? p.run()
    }
}

// MARK: - Dźwięki

enum Effects {
    enum Kind { case mission, book, badge }
    static func play(_ store: Store, _ k: Kind) {
        guard store.settings.sound else { return }
        switch k {
        case .mission: NSSound(named: "Glass")?.play()
        case .book: NSSound(named: "Hero")?.play()
        case .badge: NSSound(named: "Purr")?.play()
        }
    }
}

// MARK: - Karta do udostępnienia

enum Share {
    @MainActor
    static func save<V: View>(_ view: V, name: String) {
        let r = ImageRenderer(content: view)
        r.scale = 2
        guard let img = r.nsImage, let tiff = img.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff),
              let png = rep.representation(using: .png, properties: [:]) else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        panel.nameFieldStringValue = name + ".png"
        panel.directoryURL = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first
        if panel.runModal() == .OK, let url = panel.url { try? png.write(to: url) }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.writeObjects([img])
    }

    static func saveData(_ data: Data, name: String, type: UTType) {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [type]
        panel.nameFieldStringValue = name
        panel.directoryURL = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first
        if panel.runModal() == .OK, let url = panel.url { try? data.write(to: url) }
    }
}
