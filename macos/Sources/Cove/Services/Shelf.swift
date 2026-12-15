// SPDX-License-Identifier: GPL-3.0-or-later
// The shelf: drop files (or a picture, or some text) on the island and Cove keeps them, to drag out again later,
// even after a restart. With "Keep a copy" on, files are copied into Cove's own folder in the background, so they
// stay when the original moves or was only a download in a temporary place; otherwise Cove keeps a link.
//
// And the mirror: a small look at yourself through the camera, in the island, only while it is shown.

import AppKit
import AVFoundation
import SwiftUI
import UniformTypeIdentifiers

enum Shelf {
    static let folder: URL = {
        let url = Store.url("Shelf")
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }()

    static func load() -> [URL] {
        let paths = Store.load("shelf.json") as? [String] ?? []
        return paths.map { URL(fileURLWithPath: $0) }.filter { FileManager.default.fileExists(atPath: $0.path) }
    }

    static func save(_ urls: [URL]) { Store.save("shelf.json", urls.map(\.path)) }

    /// A free name in the shelf folder for a file called `name`.
    static func place(for name: String) -> URL {
        var url = folder.appendingPathComponent(name)
        let base = url.deletingPathExtension().lastPathComponent, ext = url.pathExtension
        var n = 2
        while FileManager.default.fileExists(atPath: url.path) {
            url = folder.appendingPathComponent(ext.isEmpty ? "\(base) \(n)" : "\(base) \(n).\(ext)")
            n += 1
        }
        return url
    }

    /// Whether Cove made this file (a copy, a dropped picture or text), so removing it may put it in the Trash.
    static func owns(_ url: URL) -> Bool { url.path.hasPrefix(folder.path) }

    static let types: [UTType] = [.fileURL, .image, .plainText, .url]
}

extension IslandModel {
    /// Takes whatever was dropped on the island: files, a picture or text.
    func accept(_ providers: [NSItemProvider]) -> Bool {
        var took = false
        for p in providers {
            if p.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
                took = true
                _ = p.loadObject(ofClass: URL.self) { [weak self] url, _ in
                    if let url { DispatchQueue.main.async { self?.addToTray([url]) } }
                }
            } else if p.hasItemConformingToTypeIdentifier(UTType.image.identifier) {
                took = true
                p.loadDataRepresentation(forTypeIdentifier: UTType.image.identifier) { [weak self] data, _ in
                    guard let data, let image = NSImage(data: data), let tiff = image.tiffRepresentation,
                          let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) else { return }
                    let url = Shelf.place(for: "Picture \(Date().formatted(.dateTime.year().month().day().hour().minute())).png".replacingOccurrences(of: "/", with: "-"))
                    try? png.write(to: url)
                    DispatchQueue.main.async { self?.keep(url) }
                }
            } else if p.canLoadObject(ofClass: String.self) {
                took = true
                _ = p.loadObject(ofClass: String.self) { [weak self] text, _ in
                    guard let text, !text.isEmpty else { return }
                    let first = text.split(separator: "\n").first.map(String.init) ?? "Text"
                    let name = String(first.prefix(40)).replacingOccurrences(of: "/", with: "-").trimmingCharacters(in: .whitespaces)
                    let url = Shelf.place(for: (name.isEmpty ? "Text" : name) + ".txt")
                    try? text.write(to: url, atomically: true, encoding: .utf8)
                    DispatchQueue.main.async { self?.keep(url) }
                }
            }
        }
        if took {
            Sounds.play(.success)
            if settings.haptics { NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now) }
        }
        return took
    }

    func addToTray(_ urls: [URL]) {
        for url in urls where !tray.contains(url) {
            if settings.harbor { harbor.share(file: url) }
            guard settings.shelfCopy, !Shelf.owns(url) else { keep(url); continue }
            // Copied off the main thread, so a big file never stalls the island; shown once it is there.
            DispatchQueue.global(qos: .utility).async { [weak self] in
                let target = Shelf.place(for: url.lastPathComponent)
                let ok = (try? FileManager.default.copyItem(at: url, to: target)) != nil
                DispatchQueue.main.async { self?.keep(ok ? target : url) }
            }
        }
    }

    func keep(_ url: URL) {
        guard !tray.contains(url) else { return }
        tray.insert(url, at: 0)
    }

    /// Off the shelf; Cove's own copies go to the Trash (never deleted outright), originals stay where they are.
    func removeFromTray(_ url: URL) {
        tray.removeAll { $0 == url }
        if Shelf.owns(url) { NSWorkspace.shared.recycle([url]) }
    }
}

// MARK: Mirror

/// The camera, running only while a mirror is on screen, at a small size, so it costs little battery.
final class Mirror {
    static let shared = Mirror()
    let session = AVCaptureSession()
    private let queue = DispatchQueue(label: "cove.mirror")
    private var configured = false

    func start(_ ready: @escaping (Bool) -> Void) {
        let go = { [self] in
            queue.async { [self] in
                if !configured {
                    session.beginConfiguration()
                    session.sessionPreset = .medium
                    if let device = AVCaptureDevice.default(for: .video), let input = try? AVCaptureDeviceInput(device: device),
                       session.canAddInput(input) {
                        session.addInput(input)
                        configured = true
                    }
                    session.commitConfiguration()
                }
                if self.configured, !session.isRunning { session.startRunning() }
                DispatchQueue.main.async { ready(self.configured) }
            }
        }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: go()
        case .notDetermined: AVCaptureDevice.requestAccess(for: .video) { ok in if ok { go() } else { DispatchQueue.main.async { ready(false) } } }
        default: ready(false)
        }
    }

    func stop() { queue.async { [self] in if session.isRunning { session.stopRunning() } } }

    /// Whether the camera is already allowed: then the mirror starts at once, with no prompt.
    static var allowed: Bool { AVCaptureDevice.authorizationStatus(for: .video) == .authorized }
}

struct MirrorPreview: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        let v = NSView()
        v.wantsLayer = true
        let preview = AVCaptureVideoPreviewLayer(session: Mirror.shared.session)
        preview.videoGravity = .resizeAspectFill
        preview.autoresizingMask = [.layerWidthSizable, .layerHeightSizable]
        if let c = preview.connection, c.isVideoMirroringSupported {
            c.automaticallyAdjustsVideoMirroring = false
            c.isVideoMirrored = true
        }
        v.layer?.addSublayer(preview)
        preview.frame = v.bounds
        return v
    }

    func updateNSView(_ v: NSView, context: Context) {
        v.layer?.sublayers?.first?.frame = v.bounds
    }
}

/// The mirror in the island: a small rounded window onto you, closed with a tap.
struct MirrorBubble: View {
    @EnvironmentObject var model: IslandModel
    @State private var state: Bool?

    var body: some View {
        ZStack {
            Color.black
            if state == true {
                MirrorPreview()
            } else if state == false {
                VStack(spacing: 8) {
                    Image(systemName: "video.slash").font(.system(size: 18)).mutedText()
                    Text("Glim needs the camera").font(CoveType.ui(Tokens.Size.sm, .medium)).primaryText()
                    QuietButton(title: "Allow in Settings") {
                        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Camera")!)
                    }
                }
                .padding(12)
            }
        }
        .frame(width: 228, height: 160)
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Color.white.opacity(0.14)))
        .overlay(alignment: .bottomLeading) {
            Text("Mirror").font(CoveType.ui(Tokens.Size.xs, .medium)).foregroundStyle(.white.opacity(0.85))
                .padding(.horizontal, 8).frame(height: 20).background(Capsule().fill(.black.opacity(0.5))).padding(8)
        }
        .overlay(alignment: .topTrailing) {
            Button { Sounds.play(.close); withAnimation(.spring(response: 0.3, dampingFraction: 0.86)) { model.mirror = false } } label: {
                Image(systemName: "xmark").font(.system(size: 9, weight: .semibold)).foregroundStyle(.white)
                    .frame(width: 22, height: 22).background(Circle().fill(.black.opacity(0.55)))
            }
            .buttonStyle(.plain).padding(8).accessibilityLabel("Turn the mirror off")
        }
        .shadow(color: .black.opacity(0.45), radius: 12, y: 6)
        // It is on the moment it shows: the camera starts at once, and stops the moment it goes.
        .onAppear { Mirror.shared.start { state = $0 } }
        .onDisappear { Mirror.shared.stop() }
        .transition(.scale(scale: 0.9, anchor: .topTrailing).combined(with: .opacity))
    }
}
