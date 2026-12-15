// SPDX-License-Identifier: GPL-3.0-or-later
// Finds Cove's bundled files: in Cove.app/Contents/Resources when packaged, or in SwiftPM's bundle beside the
// executable while developing. (SwiftPM's own Bundle.module stops the app when its bundle is not beside it.)

import Foundation

enum Resources {
    static func url(_ name: String) -> URL? {
        var places: [URL] = []
        if let res = Bundle.main.resourceURL { places.append(res) }
        let exe = Bundle.main.executableURL?.deletingLastPathComponent()
        if let exe { places.append(exe.appendingPathComponent("Cove_Cove.bundle/Resources")) }
        if let exe { places.append(exe.appendingPathComponent("Cove_Cove.bundle/Contents/Resources/Resources")) }
        return places.map { $0.appendingPathComponent(name) }.first { FileManager.default.fileExists(atPath: $0.path) }
    }
}
