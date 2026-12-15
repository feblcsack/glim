// swift-tools-version:5.9
// SPDX-License-Identifier: GPL-3.0-or-later
// Cove for macOS. Build with scripts/package-macos.sh, which first builds the Rust core (cove-ffi) for both
// architectures into ../target/universal/libcove_ffi.a, then this package for each and merges them.

import PackageDescription

let package = Package(
    name: "Cove",
    platforms: [.macOS(.v13)],
    targets: [
        .target(
            name: "CCove",
            path: "Sources/CCove",
            publicHeadersPath: "include",
            linkerSettings: [
                .unsafeFlags(["-L", "../target/universal"]),
                .linkedLibrary("cove_ffi"),
            ]
        ),
        .executableTarget(
            name: "Cove",
            dependencies: ["CCove"],
            path: "Sources/Cove",
            resources: [.copy("Resources")],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("EventKit"),
                .linkedFramework("IOKit"),
                .linkedFramework("CoreAudio"),
                .linkedFramework("CoreWLAN"),
                .linkedFramework("Network"),
                .linkedFramework("ServiceManagement"),
            ]
        ),
    ]
)
