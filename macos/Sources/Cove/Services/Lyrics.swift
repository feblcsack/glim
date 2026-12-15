// SPDX-License-Identifier: GPL-3.0-or-later
// Synced lyrics from LRCLIB (lrclib.net), parsed by cove-core's lrc module as on Linux and Windows. First the exact
// song (title, artist, length); if LRCLIB has no such entry, a search, keeping the closest in length with times.

import Combine
import Foundation

struct LyricLine: Decodable, Equatable {
    let time_ms: Int64
    let text: String
}

final class Lyrics: ObservableObject {
    @Published private(set) var lines: [LyricLine] = []
    @Published private(set) var synced = false
    @Published private(set) var loading = false
    private var key = ""
    private var cache: [String: (lines: [LyricLine], synced: Bool)] = [:]
    private let session: URLSession = {
        let c = URLSessionConfiguration.default
        c.timeoutIntervalForRequest = 12
        c.httpAdditionalHeaders = ["User-Agent": "Glim (https://github.com/feblcsack/glim)"]
        return URLSession(configuration: c)
    }()

    func load(for track: Track?) {
        guard let track, !track.title.isEmpty else {
            if !key.isEmpty { lines = []; synced = false; loading = false; key = "" }
            return
        }
        let next = "\(track.title)\u{1f}\(track.artist)"
        guard next != key else { return }
        key = next
        if let hit = cache[next] {
            lines = hit.lines
            synced = hit.synced
            loading = false
            return
        }
        lines = []
        synced = false
        loading = true
        // cove-core cleans a title as Linux and Windows do: "(Official Video)", "feat. …", "Artist - Song".
        let terms = (try? Core.call("track.search_terms", ["title": track.title, "artist": track.artist], as: [String].self))
            ?? [track.title, track.artist]
        let title = terms.first ?? track.title
        let artist = terms.count > 1 ? terms[terms.count - 1] : track.artist
        let duration = track.duration
        Task { [weak self] in
            guard let self else { return }
            var found = await self.exact(title: title, artist: artist, album: track.album, duration: duration)
            if found == nil || found?.synced == false {
                if let searched = await self.search(title: title, artist: artist, duration: duration), searched.synced || found == nil {
                    found = searched
                }
            }
            let result = found ?? (lines: [], synced: false)
            await MainActor.run {
                self.cache[next] = result
                guard self.key == next else { return }
                self.lines = result.lines
                self.synced = result.synced
                self.loading = false
            }
        }
    }

    private func exact(title: String, artist: String, album: String, duration: Double) async -> (lines: [LyricLine], synced: Bool)? {
        var parts = URLComponents(string: "https://lrclib.net/api/get")!
        parts.queryItems = [URLQueryItem(name: "track_name", value: title), URLQueryItem(name: "artist_name", value: artist)]
        if !album.isEmpty { parts.queryItems?.append(URLQueryItem(name: "album_name", value: album)) }
        if duration > 0 { parts.queryItems?.append(URLQueryItem(name: "duration", value: String(Int(duration.rounded())))) }
        guard let url = parts.url, let (data, response) = try? await session.data(from: url),
              (response as? HTTPURLResponse)?.statusCode == 200,
              let body = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        return parse(body)
    }

    private func search(title: String, artist: String, duration: Double) async -> (lines: [LyricLine], synced: Bool)? {
        var parts = URLComponents(string: "https://lrclib.net/api/search")!
        parts.queryItems = [URLQueryItem(name: "track_name", value: title)]
        if !artist.isEmpty { parts.queryItems?.append(URLQueryItem(name: "artist_name", value: artist)) }
        guard let url = parts.url, let (data, _) = try? await session.data(from: url),
              var hits = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else { return nil }
        if hits.isEmpty, !artist.isEmpty {
            // Some players put the artist in the title: one free search with both.
            var free = URLComponents(string: "https://lrclib.net/api/search")!
            free.queryItems = [URLQueryItem(name: "q", value: "\(artist) \(title)")]
            if let url = free.url, let (data, _) = try? await session.data(from: url),
               let more = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] { hits = more }
        }
        let scored = hits.compactMap { hit -> (score: Double, hit: [String: Any])? in
            let hasSynced = !(hit["syncedLyrics"] as? String ?? "").isEmpty
            let hasPlain = !(hit["plainLyrics"] as? String ?? "").isEmpty
            guard hasSynced || hasPlain else { return nil }
            let length = hit["duration"] as? Double ?? 0
            let off = duration > 0 && length > 0 ? abs(length - duration) : 0
            // Too far in length is another recording; synced words count for a lot.
            guard off < 15 else { return nil }
            return (off - (hasSynced ? 20 : 0), hit)
        }
        guard let best = scored.min(by: { $0.score < $1.score })?.hit else { return nil }
        return parse(best)
    }

    private func parse(_ body: [String: Any]) -> (lines: [LyricLine], synced: Bool)? {
        let syncedText = body["syncedLyrics"] as? String ?? ""
        let plainText = body["plainLyrics"] as? String ?? ""
        if !syncedText.isEmpty, let lines = try? Core.call("lrc.parse", ["source": syncedText], as: [LyricLine].self), !lines.isEmpty {
            return (lines, true)
        }
        if !plainText.isEmpty, let lines = try? Core.call("lrc.plain", ["source": plainText], as: [LyricLine].self), !lines.isEmpty {
            return (lines, false)
        }
        return nil
    }

    /// For --snapshot only.
    func preview(_ lines: [LyricLine]) { key = "preview"; self.lines = lines; synced = true; loading = false }

    /// The line being sung at `position` seconds.
    func current(at position: Double) -> Int? {
        guard synced else { return nil }
        let ms = Int64(position * 1000)
        return lines.lastIndex { $0.time_ms <= ms }
    }
}
