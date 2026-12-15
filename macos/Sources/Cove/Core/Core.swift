// SPDX-License-Identifier: GPL-3.0-or-later
// The Rust core, called with JSON (crates/cove-ffi). Every rule shared with Linux and Windows goes through here.

import CCove
import Foundation

struct CoreError: Error, CustomStringConvertible {
    let description: String
}

enum Core {
    /// Calls `method` with `args` and decodes the `ok` value as `T`.
    static func call<T: Decodable>(_ method: String, _ args: [String: Any] = [:], as: T.Type = T.self) throws -> T {
        let data = try callData(method, args)
        return try JSONDecoder().decode(T.self, from: data)
    }

    /// Calls `method` and gives back the raw `ok` value.
    static func callAny(_ method: String, _ args: [String: Any] = [:]) throws -> Any {
        let data = try callData(method, args)
        return try JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed])
    }

    private static func callData(_ method: String, _ args: [String: Any]) throws -> Data {
        let argData = try JSONSerialization.data(withJSONObject: args, options: [.fragmentsAllowed])
        let argText = String(data: argData, encoding: .utf8) ?? "{}"
        guard let raw = method.withCString({ m in argText.withCString { a in cove_call(m, a) } }) else {
            throw CoreError(description: "no answer")
        }
        defer { cove_free(raw) }
        let answer = Data(bytes: raw, count: strlen(raw))
        guard let object = try JSONSerialization.jsonObject(with: answer) as? [String: Any] else {
            throw CoreError(description: "not an object")
        }
        if let error = object["error"] as? String {
            throw CoreError(description: "\(method): \(error)")
        }
        return try JSONSerialization.data(withJSONObject: object["ok"] ?? NSNull(), options: [.fragmentsAllowed])
    }

    /// Encodes a Codable value as the JSON object the core takes.
    static func json<T: Encodable>(_ value: T) -> Any {
        guard let data = try? JSONEncoder().encode(value),
              let object = try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed]) else { return NSNull() }
        return object
    }

    static var nowMs: Int64 { Int64(Date().timeIntervalSince1970 * 1000) }
}

/// A JSON value kept as it is, for state the core owns (task lists, bottles, the timer's state).
struct Blob: Codable, Equatable {
    var value: Any

    init(_ value: Any) { self.value = value }

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() { value = NSNull(); return }
        let data = try container.decode(AnyCodable.self)
        value = data.value
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(AnyCodable(value))
    }

    static func == (a: Blob, b: Blob) -> Bool {
        NSDictionary(dictionary: ["v": a.value]).isEqual(to: ["v": b.value])
    }
}

private struct AnyCodable: Codable {
    let value: Any
    init(_ value: Any) { self.value = value }
    init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if c.decodeNil() { value = NSNull() }
        else if let b = try? c.decode(Bool.self) { value = b }
        else if let i = try? c.decode(Int64.self) { value = i }
        else if let d = try? c.decode(Double.self) { value = d }
        else if let s = try? c.decode(String.self) { value = s }
        else if let a = try? c.decode([AnyCodable].self) { value = a.map(\.value) }
        else { value = try c.decode([String: AnyCodable].self).mapValues(\.value) }
    }
    func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        switch value {
        case let b as Bool: try c.encode(b)
        case let i as Int64: try c.encode(i)
        case let i as Int: try c.encode(i)
        case let d as Double: try c.encode(d)
        case let s as String: try c.encode(s)
        case let a as [Any]: try c.encode(a.map(AnyCodable.init))
        case let o as [String: Any]: try c.encode(o.mapValues(AnyCodable.init))
        default: try c.encodeNil()
        }
    }
}
