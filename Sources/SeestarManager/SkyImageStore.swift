import Foundation

/// Fetches reference thumbnails of sky objects from Wikipedia's REST summary API,
/// caches them under ~/Library/Caches/SeestarManager/thumbs and serves the file URL.
actor SkyImageStore {
    static let shared = SkyImageStore()

    private let cacheDir: URL
    private let session: URLSession
    private var inflight: [String: Task<URL?, Never>] = [:]

    private init() {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first!
        cacheDir = caches.appendingPathComponent("SeestarManager/thumbs", isDirectory: true)
        try? FileManager.default.createDirectory(at: cacheDir, withIntermediateDirectories: true)

        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 15
        cfg.timeoutIntervalForResource = 30
        cfg.httpAdditionalHeaders = [
            // Wikipedia API policy: send a descriptive User-Agent.
            "User-Agent": "SeestarManager/1.0 (macOS; +https://github.com/salvolm84/seestarapp)"
        ]
        session = URLSession(configuration: cfg)
    }

    /// Returns a file URL to a JPEG/PNG thumbnail for the given target name, or nil
    /// if no reference image could be found. Disk-cached.
    func image(for targetName: String) async -> URL? {
        let key = Self.cacheKey(for: targetName)
        let candidates = [
            cacheDir.appendingPathComponent("\(key).jpg"),
            cacheDir.appendingPathComponent("\(key).png"),
        ]
        for c in candidates where FileManager.default.fileExists(atPath: c.path) {
            return c
        }

        if let existing = inflight[key] { return await existing.value }

        let session = self.session
        let cacheDir = self.cacheDir
        let task = Task<URL?, Never> {
            await Self.download(targetName: targetName, key: key, cacheDir: cacheDir, session: session)
        }
        inflight[key] = task
        let result = await task.value
        inflight[key] = nil
        return result
    }

    // MARK: - Network

    private static func download(targetName: String, key: String, cacheDir: URL, session: URLSession) async -> URL? {
        for title in wikipediaCandidates(for: targetName) {
            guard let thumbURL = await fetchThumbnailURL(title: title, session: session),
                  let imgURL = URL(string: thumbURL)
            else { continue }
            do {
                let (data, _) = try await session.data(from: imgURL)
                let ext = (imgURL.pathExtension.lowercased() == "png") ? "png" : "jpg"
                let dst = cacheDir.appendingPathComponent("\(key).\(ext)")
                try data.write(to: dst)
                return dst
            } catch { continue }
        }
        return nil
    }

    private static func fetchThumbnailURL(title: String, session: URLSession) async -> String? {
        guard let encoded = title.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed),
              let url = URL(string: "https://en.wikipedia.org/api/rest_v1/page/summary/\(encoded)")
        else { return nil }
        do {
            let (data, response) = try await session.data(from: url)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else { return nil }
            guard let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
            // The summary endpoint returns a 320-wide "thumbnail" and a full-size
            // "originalimage". Prefer the thumbnail.
            if let thumb = obj["thumbnail"] as? [String: Any],
               let src = thumb["source"] as? String { return src }
            if let original = obj["originalimage"] as? [String: Any],
               let src = original["source"] as? String { return src }
            return nil
        } catch { return nil }
    }

    // MARK: - Title resolution

    private static func wikipediaCandidates(for name: String) -> [String] {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        var candidates: [String] = []

        if let (prefix, number) = catalogParts(trimmed) {
            switch prefix {
            case "M":   candidates.append("Messier_\(number)")
            case "C":   candidates.append("Caldwell_\(number)")
            case "NGC": candidates.append("NGC_\(number)")
            case "IC":  candidates.append("IC_\(number)")
            default: break
            }
        }

        // Always try the verbatim target name (handles things like "Pleiades",
        // "Andromeda Galaxy", or non-standard Seestar labels).
        candidates.append(trimmed.replacingOccurrences(of: " ", with: "_"))
        return candidates
    }

    private static func catalogParts(_ name: String) -> (prefix: String, number: String)? {
        let pattern = #"^([A-Za-z]+)\s*(\d+)$"#
        guard let re = try? NSRegularExpression(pattern: pattern) else { return nil }
        let ns = name as NSString
        guard let match = re.firstMatch(in: name, range: NSRange(location: 0, length: ns.length)),
              match.numberOfRanges == 3 else { return nil }
        let prefix = ns.substring(with: match.range(at: 1)).uppercased()
        let number = ns.substring(with: match.range(at: 2))
        return (prefix, number)
    }

    private static func cacheKey(for name: String) -> String {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "_-"))
        let mapped: String = String(name.unicodeScalars.map { scalar in
            allowed.contains(scalar) ? Character(scalar) : "_"
        })
        return mapped.lowercased()
    }
}
