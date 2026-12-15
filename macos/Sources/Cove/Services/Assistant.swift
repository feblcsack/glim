// SPDX-License-Identifier: GPL-3.0-or-later
// The assistant on macOS: ask in a sentence, answered by the AI you already use (Claude Code or Codex, signed in
// on this Mac). A command it suggests is shown whole and runs only when you press Run. Also understands "remind
// me when I open <app>" and "… when I join <Wi-Fi>" as a message in a bottle.

import Combine
import Foundation

final class Assistant: ObservableObject {
    enum Step: Equatable {
        case idle
        case thinking
        case answer(say: String, command: String?)
        case ran(output: String, ok: Bool)
        case failed(String)
    }

    @Published private(set) var step: Step = .idle
    @Published private(set) var provider: String?
    private var process: Process?
    var onBottle: ((String, [String: Any]) -> Void)?

    private static let instructions = """
    You are Cove's assistant on the user's Mac (macOS). Answer in at most three short sentences, plain words, no \
    markdown headings. If a shell command would do what they ask, put exactly one command in a ```sh block after \
    your answer; never run it yourself. Prefer Homebrew for installs. Never suggest sudo unless it is required.
    """

    func detect() {
        DispatchQueue.global(qos: .utility).async {
            let found = ["claude", "codex"].first { Assistant.shell("command -v \($0)").status == 0 }
            DispatchQueue.main.async { self.provider = found }
        }
    }

    func ask(_ question: String) {
        let question = question.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !question.isEmpty else { return }
        if let bottle = Assistant.bottle(from: question) {
            onBottle?(bottle.text, bottle.trigger)
            step = .answer(say: "I'll put that in a bottle. It washes up \(bottle.when).", command: nil)
            return
        }
        guard let provider else {
            step = .failed("Sign in to Claude Code or Codex on this Mac, then ask again")
            return
        }
        step = .thinking
        let prompt = Assistant.instructions + "\n\nThe user asks: " + question
        let quoted = "'" + prompt.replacingOccurrences(of: "'", with: "'\\''") + "'"
        let command = provider == "claude"
            ? "claude -p --output-format json \(quoted)"
            : "codex exec --skip-git-repo-check \(quoted)"
        DispatchQueue.global(qos: .userInitiated).async {
            let result = Assistant.shell(command, timeout: 120)
            var text = result.output
            if provider == "claude", let data = text.data(using: .utf8),
               let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any], let r = json["result"] as? String {
                text = r
            }
            let (say, cmd) = Assistant.split(text)
            DispatchQueue.main.async {
                self.step = result.status == 0 ? .answer(say: say, command: cmd) : .failed("The \(provider == "claude" ? "Claude Code" : "Codex") call didn't finish. Check it works in Terminal")
            }
        }
    }

    func run(_ command: String) {
        step = .thinking
        DispatchQueue.global(qos: .userInitiated).async {
            let result = Assistant.shell(command, timeout: 600)
            let tail = result.output.split(separator: "\n").suffix(6).joined(separator: "\n")
            DispatchQueue.main.async { self.step = .ran(output: tail.isEmpty ? "Done" : tail, ok: result.status == 0) }
        }
    }

    func reset() { step = .idle }

    /// The answer's words, and the command in its ```sh block if any.
    static func split(_ text: String) -> (String, String?) {
        guard let start = text.range(of: "```sh") ?? text.range(of: "```bash") ?? text.range(of: "```zsh"),
              let end = text.range(of: "```", range: start.upperBound..<text.endIndex) else {
            return (text.trimmingCharacters(in: .whitespacesAndNewlines), nil)
        }
        let command = text[start.upperBound..<end.lowerBound].trimmingCharacters(in: .whitespacesAndNewlines)
        let say = (text[..<start.lowerBound] + text[end.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
        return (say, command.isEmpty ? nil : command)
    }

    /// "remind me to X when I open Y" / "… when I join Y" / "… when I'm on Y".
    static func bottle(from text: String) -> (text: String, trigger: [String: Any], when: String)? {
        let ns = text as NSString
        guard ns.range(of: "remind me", options: [.caseInsensitive, .anchored]).location != NSNotFound else { return nil }
        for (marker, kind) in [(" when i open ", "app"), (" when i join ", "wifi"), (" when i'm on ", "wifi"), (" when i am on ", "wifi")] {
            let r = ns.range(of: marker, options: .caseInsensitive)
            guard r.location != NSNotFound else { continue }
            var note = ns.substring(with: NSRange(location: 9, length: max(0, r.location - 9))).trimmingCharacters(in: .whitespaces)
            if note.lowercased().hasPrefix("to ") { note = String(note.dropFirst(3)) }
            let target = ns.substring(from: r.location + r.length).trimmingCharacters(in: CharacterSet(charactersIn: " .?"))
            guard !note.isEmpty, !target.isEmpty else { return nil }
            let trigger: [String: Any] = kind == "app" ? ["kind": "app", "app": target] : ["kind": "wifi", "ssid": target]
            return (note.prefix(1).uppercased() + note.dropFirst(), trigger, kind == "app" ? "when \(target) opens" : "on \(target)")
        }
        return nil
    }

    /// Runs `command` in a login shell, so the PATH is the user's own.
    @discardableResult
    static func shell(_ command: String, timeout: TimeInterval = 10) -> (status: Int32, output: String) {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/zsh")
        p.arguments = ["-lc", command]
        let pipe = Pipe()
        p.standardOutput = pipe
        p.standardError = pipe
        p.standardInput = FileHandle.nullDevice
        do { try p.run() } catch { return (-1, error.localizedDescription) }
        let deadline = DispatchTime.now() + timeout
        DispatchQueue.global().asyncAfter(deadline: deadline) { if p.isRunning { p.terminate() } }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        return (p.terminationStatus, String(data: data, encoding: .utf8) ?? "")
    }
}
