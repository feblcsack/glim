// SPDX-License-Identifier: GPL-3.0-or-later
// Cove's files: ~/Library/Application Support/Cove. Each part keeps its own JSON file there.

import Foundation

enum Store {
    static let folder: URL = {
        // COVE_HOME points Cove elsewhere (`--snapshot` uses a throwaway folder, so sample data never mixes in).
        let url: URL
        if let home = ProcessInfo.processInfo.environment["COVE_HOME"], !home.isEmpty {
            url = URL(fileURLWithPath: home, isDirectory: true)
        } else {
            // Glim was called Cove: its folder moves over once.
            let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            url = support.appendingPathComponent("Glim", isDirectory: true)
            let old = support.appendingPathComponent("Cove", isDirectory: true)
            if !FileManager.default.fileExists(atPath: url.path), FileManager.default.fileExists(atPath: old.path) {
                try? FileManager.default.moveItem(at: old, to: url)
            }
        }
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }()

    static func url(_ name: String) -> URL { folder.appendingPathComponent(name) }

    /// The JSON value saved as `name`, or nil.
    static func load(_ name: String) -> Any? {
        guard let data = try? Data(contentsOf: url(name)) else { return nil }
        return try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed])
    }

    static func save(_ name: String, _ value: Any) {
        guard let data = try? JSONSerialization.data(withJSONObject: value, options: [.prettyPrinted, .fragmentsAllowed]) else { return }
        try? data.write(to: url(name), options: .atomic)
    }

    static func loadCodable<T: Decodable>(_ name: String, as: T.Type) -> T? {
        guard let data = try? Data(contentsOf: url(name)) else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }

    static func saveCodable<T: Encodable>(_ name: String, _ value: T) {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(value) else { return }
        try? data.write(to: url(name), options: .atomic)
    }
}
