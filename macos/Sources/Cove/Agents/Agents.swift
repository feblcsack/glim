// SPDX-License-Identifier: GPL-3.0-or-later
// Claude Code and Codex in the notch. Cove puts its hooks in their settings (cove-core's agents::hooks, the same
// edit as on Linux and Windows); each hook runs `Cove --agent-hook <ai>`, which hands the payload to the running
// Cove over a Unix socket and prints the user's answer. With Cove not running, the hook says nothing and the AI
// asks in its terminal as usual.

import Combine
import Darwin
import Foundation

struct AgentRequest: Decodable, Identifiable, Equatable {
    var id: String { session + tool + input }
    let provider: String
    let cwd: String
    let session: String
    let tool: String
    let input: String
    let always: Bool
    var project: String { (cwd as NSString).lastPathComponent }
}

struct AgentEvent: Decodable, Equatable {
    let provider: String
    let kind: String
    let project: String
    let message: String
}

enum AgentSocket {
    static var path: String { Store.url("agents.sock").path }

    static func address() -> sockaddr_un {
        var addr = sockaddr_un()
        addr.sun_family = sa_family_t(AF_UNIX)
        let bytes = Array(path.utf8CString)
        withUnsafeMutableBytes(of: &addr.sun_path) { raw in
            for (i, b) in bytes.prefix(raw.count - 1).enumerated() { raw[i] = UInt8(bitPattern: b) }
        }
        return addr
    }
}

final class Agents: ObservableObject {
    @Published private(set) var asking: [AgentRequest] = []
    @Published private(set) var last: AgentEvent?
    /// When an agent last finished, for Pip's cheer.
    @Published private(set) var finishedAt: Date?

    private var waiting: [String: (answer: String?, semaphore: DispatchSemaphore)] = [:]
    private let lock = NSLock()

    // MARK: Hooks in the AIs' settings

    static let files: [(ai: String, url: URL)] = [
        ("claude", FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".claude/settings.json")),
        ("codex", FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".codex/hooks.json")),
    ]

    static func hooked(_ ai: String) -> Bool {
        guard let file = files.first(where: { $0.ai == ai }) else { return false }
        let text = try? String(contentsOf: file.url, encoding: .utf8)
        return (try? Core.call("agents.hooked_in", ["ai": ai, "text": text ?? NSNull()], as: Bool.self)) ?? false
    }

    /// Puts Cove's hooks in (or takes them out of) the AI's settings, keeping everything else in the file.
    static func setHooks(_ ai: String, on: Bool) throws {
        guard let file = files.first(where: { $0.ai == ai }), let exe = Bundle.main.executableURL?.path else { return }
        let old = try? String(contentsOf: file.url, encoding: .utf8)
        struct Out: Decodable { let changed: Bool; let text: String }
        let out = try Core.call(on ? "agents.install" : "agents.uninstall",
                                ["ai": ai, "text": old ?? NSNull(), "command": exe, "args": ["--agent-hook", ai]], as: Out.self)
        guard out.changed else { return }
        try FileManager.default.createDirectory(at: file.url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try out.text.write(to: file.url, atomically: true, encoding: .utf8)
    }

    // MARK: The socket

    func start() {
        let path = AgentSocket.path
        unlink(path)
        let fd = socket(AF_UNIX, SOCK_STREAM, 0)
        guard fd >= 0 else { return }
        var addr = AgentSocket.address()
        let bound = withUnsafePointer(to: &addr) { $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { bind(fd, $0, socklen_t(MemoryLayout<sockaddr_un>.size)) } }
        guard bound == 0, listen(fd, 8) == 0 else { close(fd); return }
        chmod(path, 0o600)
        Thread.detachNewThread { [weak self] in
            while true {
                let client = accept(fd, nil, nil)
                guard client >= 0 else { continue }
                Thread.detachNewThread { self?.serve(client) }
            }
        }
    }

    private func serve(_ client: Int32) {
        defer { close(client) }
        guard let line = Agents.readLine(client),
              let message = try? JSONSerialization.jsonObject(with: line) as? [String: Any],
              let ai = message["ai"] as? String, let payload = message["payload"] else { return }
        let pids = message["pids"] ?? []
        let args: [String: Any] = ["ai": ai, "payload": payload, "pids": pids]
        var reply: String?
        if (try? Core.call("agents.asks", args, as: Bool.self)) == true,
           let request = (try? Core.call("agents.request", args, as: AgentRequest?.self)) ?? nil {
            let answer = ask(request)
            if let answer {
                var decide = args
                decide["answer"] = answer
                reply = (try? Core.call("agents.decision", decide, as: String?.self)) ?? nil
            }
        } else if let event = (try? Core.call("agents.event", args, as: AgentEvent?.self)) ?? nil {
            DispatchQueue.main.async {
                self.last = event
                if event.kind == "done" || event.kind == "stop" { self.finishedAt = .now }
            }
        }
        let out = (try? JSONSerialization.data(withJSONObject: ["output": (reply as Any?) ?? NSNull()])) ?? Data()
        _ = (out + Data([0x0a])).withUnsafeBytes { write(client, $0.baseAddress, $0.count) }
    }

    /// Shows the request and waits up to ten minutes for the user's answer.
    private func ask(_ request: AgentRequest) -> String? {
        let semaphore = DispatchSemaphore(value: 0)
        lock.lock(); waiting[request.id] = (nil, semaphore); lock.unlock()
        DispatchQueue.main.async { self.asking.append(request) }
        _ = semaphore.wait(timeout: .now() + 600)
        lock.lock(); let answer = waiting.removeValue(forKey: request.id)?.answer; lock.unlock()
        DispatchQueue.main.async { self.asking.removeAll { $0.id == request.id } }
        return answer
    }

    /// "allow", "always" or "deny".
    func answer(_ request: AgentRequest, _ answer: String) {
        lock.lock()
        waiting[request.id]?.answer = answer
        let semaphore = waiting[request.id]?.semaphore
        lock.unlock()
        semaphore?.signal()
    }

    static func readLine(_ fd: Int32) -> Data? {
        var data = Data()
        var byte: UInt8 = 0
        while read(fd, &byte, 1) == 1 {
            if byte == 0x0a { return data }
            data.append(byte)
            if data.count > 8 * 1024 * 1024 { return nil }
        }
        return data.isEmpty ? nil : data
    }
}

/// `Cove --agent-hook <ai>`: run by Claude Code or Codex as their hook.
enum HookClient {
    static func run(ai: String) -> Never {
        let input = FileHandle.standardInput.readDataToEndOfFile()
        let payload = (try? JSONSerialization.jsonObject(with: input)) ?? [:]
        let fd = socket(AF_UNIX, SOCK_STREAM, 0)
        var addr = AgentSocket.address()
        let connected = withUnsafePointer(to: &addr) { $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { connect(fd, $0, socklen_t(MemoryLayout<sockaddr_un>.size)) } }
        guard fd >= 0, connected == 0 else { exit(0) }
        let message: [String: Any] = ["ai": ai, "payload": payload, "pids": [Int(getppid())]]
        guard let data = try? JSONSerialization.data(withJSONObject: message) else { exit(0) }
        _ = (data + Data([0x0a])).withUnsafeBytes { write(fd, $0.baseAddress, $0.count) }
        if let line = Agents.readLine(fd),
           let reply = try? JSONSerialization.jsonObject(with: line) as? [String: Any],
           let output = reply["output"] as? String {
            FileHandle.standardOutput.write(Data(output.utf8))
        }
        close(fd)
        exit(0)
    }
}
