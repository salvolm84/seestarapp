import Foundation

struct FitsFrame: Identifiable, Hashable {
    let url: URL
    let dateObs: Date
    let exposure: Double
    let filter: String
    let object: String
    let imageType: String
    let gain: Int?
    let ccdTemp: Double?
    let instrument: String
    let telescope: String
    let sidecarURLs: [URL]   // .jpg / _thn.jpg etc. sharing the same basename
    let fileSize: Int64
    let sidecarBytes: Int64

    var id: URL { url }
    var totalBytes: Int64 { fileSize + sidecarBytes }
}

struct Session: Identifiable, Hashable {
    let id = UUID()
    let frames: [FitsFrame]

    var startDate: Date { frames.first!.dateObs }
    var endDate: Date { frames.last!.dateObs }
    var totalExposure: TimeInterval { frames.reduce(0) { $0 + $1.exposure } }
    var totalBytes: Int64 { frames.reduce(0) { $0 + $1.totalBytes } }

    /// Most common per-frame exposure in this session.
    var dominantExposure: Double {
        let counts = Dictionary(grouping: frames, by: { $0.exposure }).mapValues { $0.count }
        return counts.max(by: { $0.value < $1.value })?.key ?? 0
    }

    var filtersSummary: String {
        let unique = Array(Set(frames.map(\.filter))).filter { !$0.isEmpty }.sorted()
        return unique.joined(separator: ", ")
    }

    /// True when any frame in this session was captured with the LP (light-pollution) filter.
    var lpEnabled: Bool {
        frames.contains { $0.filter.trimmingCharacters(in: .whitespaces).uppercased() == "LP" }
    }

    var imageTypesSummary: String {
        let unique = Array(Set(frames.map(\.imageType))).filter { !$0.isEmpty }.sorted()
        return unique.joined(separator: ", ")
    }

    var gainSummary: String {
        let gains = Array(Set(frames.compactMap(\.gain))).sorted()
        if gains.isEmpty { return "—" }
        return gains.map(String.init).joined(separator: ", ")
    }

    var avgTemp: Double? {
        let temps = frames.compactMap(\.ccdTemp)
        guard !temps.isEmpty else { return nil }
        return temps.reduce(0, +) / Double(temps.count)
    }

    /// Human-readable label using the user's local timezone.
    var label: String {
        let dayFmt = DateFormatter()
        dayFmt.locale = .autoupdatingCurrent
        dayFmt.timeZone = .current
        dayFmt.dateFormat = "MMM d, yyyy"

        let timeFmt = DateFormatter()
        timeFmt.locale = .autoupdatingCurrent
        timeFmt.timeZone = .current
        timeFmt.dateFormat = "HH:mm"

        let startDay = dayFmt.string(from: startDate)
        let endDay = dayFmt.string(from: endDate)
        let startTime = timeFmt.string(from: startDate)
        let endTime = timeFmt.string(from: endDate)

        if startDay == endDay {
            return "\(startDay) · \(startTime) → \(endTime)"
        }
        return "\(startDay) \(startTime) → \(endDay) \(endTime)"
    }

    /// Filesystem-safe folder name for copy destinations.
    var folderSafeLabel: String {
        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.timeZone = .current
        df.dateFormat = "yyyyMMdd_HHmm"
        let start = df.string(from: startDate)
        df.dateFormat = "HHmm"
        let end = df.string(from: endDate)
        return "\(start)-\(end)"
    }
}

struct Target: Identifiable, Hashable {
    let name: String
    let folderURL: URL
    let sessions: [Session]
    /// Total bytes consumed by the *_sub folder on disk (all regular files, including JPEG previews).
    let folderBytes: Int64

    var id: String { folderURL.path }
    var totalFrames: Int { sessions.reduce(0) { $0 + $1.frames.count } }
    var totalExposure: TimeInterval { sessions.reduce(0) { $0 + $1.totalExposure } }
}

// MARK: - Volume / scan progress

struct VolumeInfo: Sendable, Equatable {
    let totalBytes: Int64
    let availableBytes: Int64
    var usedBytes: Int64 { max(0, totalBytes - availableBytes) }
    var usedFraction: Double {
        guard totalBytes > 0 else { return 0 }
        return Double(usedBytes) / Double(totalBytes)
    }

    static func read(volume: URL) -> VolumeInfo? {
        let keys: Set<URLResourceKey> = [.volumeTotalCapacityKey, .volumeAvailableCapacityKey]
        guard let values = try? volume.resourceValues(forKeys: keys),
              let total = values.volumeTotalCapacity,
              let avail = values.volumeAvailableCapacity
        else { return nil }
        return VolumeInfo(totalBytes: Int64(total), availableBytes: Int64(avail))
    }
}

struct CopyProgress: Sendable, Equatable {
    var totalFiles: Int = 0
    var filesCompleted: Int = 0
    var totalBytes: Int64 = 0
    var bytesCompleted: Int64 = 0
    var currentFile: String = ""

    var fraction: Double {
        guard totalBytes > 0 else { return 0 }
        return Double(bytesCompleted) / Double(totalBytes)
    }
}

struct ScanProgress: Sendable, Equatable {
    enum Phase: Sendable, Equatable { case discovering, scanning, done }

    var phase: Phase = .discovering
    var totalTargets: Int = 0
    var completedTargets: Int = 0   // number fully processed
    var currentTargetName: String = ""
    var framesScanned: Int = 0

    var summary: String {
        switch phase {
        case .discovering:
            return "Discovering target folders…"
        case .scanning:
            if !currentTargetName.isEmpty, totalTargets > 0 {
                return "Scanning \(currentTargetName)  ·  target \(min(completedTargets + 1, totalTargets)) of \(totalTargets)  ·  \(framesScanned) frames"
            }
            return "Scanning…"
        case .done:
            return ""
        }
    }
}

// MARK: - Formatting helpers

enum Fmt {
    static func duration(_ seconds: TimeInterval) -> String {
        let s = Int(seconds.rounded())
        let h = s / 3600
        let m = (s % 3600) / 60
        let sec = s % 60
        if h > 0 { return String(format: "%dh %02dm", h, m) }
        if m > 0 { return String(format: "%dm %02ds", m, sec) }
        return "\(sec)s"
    }

    static func exposure(_ seconds: Double) -> String {
        if seconds.rounded() == seconds { return "\(Int(seconds))s" }
        return String(format: "%.1fs", seconds)
    }

    private static let byteFormatter: ByteCountFormatter = {
        let f = ByteCountFormatter()
        f.allowedUnits = [.useGB, .useMB, .useKB, .useBytes]
        f.countStyle = .file
        return f
    }()

    static func bytes(_ b: Int64) -> String {
        byteFormatter.string(fromByteCount: b)
    }
}
