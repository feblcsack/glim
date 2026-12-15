// SPDX-License-Identifier: GPL-3.0-or-later
// Harbor on macOS: Bonjour (Network.framework) finds Cove on your other computers; cove-core's harbor module does
// the key exchange, the code to compare and the sealing, so a Mac pairs with Windows and Linux exactly as with
// another Mac. See crates/cove-core/src/harbor.rs for the protocol.

import Combine
import Foundation
import Network

struct Peer: Identifiable, Equatable {
    let id: String
    var name: String
    var os: String
    var publicKey: String?
    var code: String?
    var trusted: Bool
    var connected: Bool
}

final class Harbor: ObservableObject {
    @Published private(set) var peers: [Peer] = []
    @Published private(set) var running = false
    /// A peer asking to be paired, with its code.
    @Published private(set) var pairing: Peer?

    var onClip: ((String, String) -> Void)?
    var onFile: ((String, URL) -> Void)?

    private struct Identity: Codable { let secret: String; let `public`: String }
    private struct Session: Decodable { let key: String; let code: String }

    private var identity: Identity?
    private var trusted: [String: String] = Store.load("harbor-peers.json") as? [String: String] ?? [:]
    private var listener: NWListener?
    private var browser: NWBrowser?
    private var links: [String: Link] = [:]
    private let queue = DispatchQueue(label: "cove.harbor")
    private let service = "_cove-harbor._tcp"

    private final class Link {
        let connection: NWConnection
        var peerPublic: String?
        var key: String?
        var name = ""
        var os = ""
        var outgoing = false
        init(_ c: NWConnection) { connection = c }
    }

    // MARK: Start and stop

    func start() {
        guard !running else { return }
        identity = loadIdentity()
        guard let identity else { return }
        do {
            let listener = try NWListener(using: .tcp)
            listener.service = NWListener.Service(name: Host.current().localizedName ?? "Mac", type: service)
            listener.newConnectionHandler = { [weak self] c in self?.accept(c, outgoing: false) }
            listener.start(queue: queue)
            self.listener = listener
        } catch { return }
        let browser = NWBrowser(for: .bonjour(type: service, domain: nil), using: .tcp)
        browser.browseResultsChangedHandler = { [weak self] results, _ in
            guard let self else { return }
            for result in results {
                guard case let .service(name, _, _, _) = result.endpoint, name != (Host.current().localizedName ?? "") else { continue }
                if self.links.values.contains(where: { $0.name == name }) { continue }
                self.accept(NWConnection(to: result.endpoint, using: .tcp), outgoing: true)
            }
        }
        browser.start(queue: queue)
        self.browser = browser
        _ = identity
        DispatchQueue.main.async { self.running = true }
    }

    func stop() {
        listener?.cancel(); browser?.cancel()
        links.values.forEach { $0.connection.cancel() }
        links = [:]
        DispatchQueue.main.async { self.running = false; self.peers = [] }
    }

    private func loadIdentity() -> Identity? {
        if let saved = Store.loadCodable("harbor-identity.json", as: Identity.self) { return saved }
        guard let made = try? Core.call("harbor.identity", as: Identity.self) else { return nil }
        Store.saveCodable("harbor-identity.json", made)
        chmod(Store.url("harbor-identity.json").path, 0o600)
        return made
    }

    // MARK: Connections

    private func accept(_ connection: NWConnection, outgoing: Bool) {
        let link = Link(connection)
        link.outgoing = outgoing
        let id = UUID().uuidString
        links[id] = link
        connection.stateUpdateHandler = { [weak self] state in
            switch state {
            case .ready: self?.sendHello(link)
            case .failed, .cancelled: self?.drop(id)
            default: break
            }
        }
        connection.start(queue: queue)
        receive(id, link)
    }

    private func drop(_ id: String) {
        links.removeValue(forKey: id)
        publish()
    }

    private func sendHello(_ link: Link) {
        guard let identity else { return }
        let hello: [String: Any] = ["version": 1, "name": Host.current().localizedName ?? "Mac", "os": "macos", "public": identity.public]
        guard let data = try? JSONSerialization.data(withJSONObject: hello) else { return }
        send(data, on: link.connection)
    }

    private func send(_ payload: Data, on connection: NWConnection) {
        var length = UInt32(payload.count).bigEndian
        let frame = Data(bytes: &length, count: 4) + payload
        connection.send(content: frame, completion: .contentProcessed { _ in })
    }

    private func receive(_ id: String, _ link: Link) {
        link.connection.receive(minimumIncompleteLength: 4, maximumLength: 4) { [weak self] header, _, done, error in
            guard let self, let header, header.count == 4, error == nil else { return }
            let length = Int(header.withUnsafeBytes { $0.load(as: UInt32.self) }.bigEndian)
            guard length <= 34 * 1024 * 1024 else { link.connection.cancel(); return }
            link.connection.receive(minimumIncompleteLength: length, maximumLength: length) { body, _, _, error in
                guard let body, error == nil else { return }
                self.handle(body, link)
                if !done { self.receive(id, link) }
            }
        }
    }

    private func handle(_ body: Data, _ link: Link) {
        guard let identity else { return }
        if link.key == nil {
            guard let hello = try? JSONSerialization.jsonObject(with: body) as? [String: Any],
                  let peerPublic = hello["public"] as? String,
                  let session = try? Core.call("harbor.session", ["identity": ["secret": identity.secret, "public": identity.public], "peer": peerPublic], as: Session.self) else {
                link.connection.cancel(); return
            }
            // Both sides browse, so two computers may connect twice: keep the one the smaller key dialled.
            let keep = link.outgoing == (identity.public < peerPublic)
            if links.values.contains(where: { $0 !== link && $0.peerPublic == peerPublic }), !keep {
                link.connection.cancel(); return
            }
            link.peerPublic = peerPublic
            link.key = session.key
            link.name = hello["name"] as? String ?? "Computer"
            link.os = hello["os"] as? String ?? ""
            if trusted[peerPublic] == nil {
                let peer = Peer(id: peerPublic, name: link.name, os: link.os, publicKey: peerPublic, code: session.code, trusted: false, connected: true)
                DispatchQueue.main.async { self.pairing = peer }
            }
            publish()
            return
        }
        guard let key = link.key, let peer = link.peerPublic,
              let opened = try? Core.call("harbor.open", ["key": key, "data": body.base64EncodedString()], as: String.self),
              let plain = Data(base64Encoded: opened),
              let message = try? JSONSerialization.jsonObject(with: plain) as? [String: Any] else { return }
        switch message["type"] as? String {
        case "paired":
            break
        case "clip" where trusted[peer] != nil:
            if let text = message["text"] as? String { DispatchQueue.main.async { self.onClip?(text, link.name) } }
        case "file" where trusted[peer] != nil:
            guard let name = message["name"] as? String, let b64 = message["data"] as? String, let data = Data(base64Encoded: b64),
                  let safe = try? Core.call("harbor.safe_name", ["name": name], as: String.self) else { return }
            let folder = Store.url("Tray")
            try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let url = folder.appendingPathComponent(safe)
            try? data.write(to: url)
            DispatchQueue.main.async { self.onFile?(link.name, url) }
        default: break
        }
    }

    // MARK: Pairing and sending

    /// The user saw the same code on both computers.
    func confirmPairing(_ accept: Bool) {
        guard let peer = pairing else { return }
        pairing = nil
        guard accept, let key = peer.publicKey else { return }
        trusted[key] = peer.name
        Store.save("harbor-peers.json", trusted)
        queue.async { self.sendSealed(["type": "paired"], to: key) }
        publish()
    }

    func forget(_ peer: Peer) {
        trusted.removeValue(forKey: peer.id)
        Store.save("harbor-peers.json", trusted)
        publish()
    }

    /// Sends copied text to every trusted computer.
    func share(clip text: String) {
        guard running, text.utf8.count < 512 * 1024 else { return }
        queue.async { for key in self.trusted.keys { self.sendSealed(["type": "clip", "text": text], to: key) } }
    }

    func share(file url: URL) {
        guard running, let data = try? Data(contentsOf: url), data.count <= 24 * 1024 * 1024 else { return }
        queue.async {
            for key in self.trusted.keys {
                self.sendSealed(["type": "file", "name": url.lastPathComponent, "data": data.base64EncodedString()], to: key)
            }
        }
    }

    private func sendSealed(_ message: [String: Any], to peer: String) {
        guard let link = links.values.first(where: { $0.peerPublic == peer }), let key = link.key,
              let plain = try? JSONSerialization.data(withJSONObject: message),
              let sealed = try? Core.call("harbor.seal", ["key": key, "data": plain.base64EncodedString()], as: String.self),
              let data = Data(base64Encoded: sealed) else { return }
        send(data, on: link.connection)
    }

    func previewPeers() {
        peers = [Peer(id: "a", name: "Studio PC", os: "windows", publicKey: nil, code: nil, trusted: true, connected: true),
                 Peer(id: "b", name: "ThinkPad", os: "linux", publicKey: nil, code: nil, trusted: true, connected: false)]
        running = true
    }

    private func publish() {
        let list = links.values.compactMap { link -> Peer? in
            guard let key = link.peerPublic else { return nil }
            return Peer(id: key, name: link.name, os: link.os, publicKey: key, code: nil, trusted: trusted[key] != nil, connected: true)
        }
        let offline = trusted.filter { t in !list.contains { $0.id == t.key } }
            .map { Peer(id: $0.key, name: $0.value, os: "", publicKey: $0.key, code: nil, trusted: true, connected: false) }
        DispatchQueue.main.async { self.peers = (list + offline).sorted { $0.name < $1.name } }
    }
}
