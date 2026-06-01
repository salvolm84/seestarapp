import Foundation

enum Scanner {

    /// Time gap that starts a new session. User-selected: 2 hours.
    static let sessionGap: TimeInterval = 2 * 3600

    static func scan(
        volume: URL,
        progress: @escaping @Sendable (ScanProgress) -> Void
    ) -> [Target] {
        let fm = FileManager.default
        guard fm.fileExists(atPath: volume.path) else { return [] }

        var p = ScanProgress(phase: .discovering)
        progress(p)

        // Phase 1: locate every "*_sub" directory under the volume.
        var subDirs: [URL] = []
        if let enumerator = fm.enumerator(
            at: volume,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles, .skipsPackageDescendants]
        ) {
            for case let url as URL in enumerator {
                let isDir = (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
                if isDir && url.lastPathComponent.hasSuffix("_sub") {
                    subDirs.append(url)
                    enumerator.skipDescendants()
                }
            }
        }

        p.totalTargets = subDirs.count
        p.phase = .scanning
        progress(p)

        // Phase 2: per-target scan.
        var targets: [Target] = []
        for (idx, dir) in subDirs.enumerated() {
            p.completedTargets = idx
            p.currentTargetName = String(dir.lastPathComponent.dropLast("_sub".count))
            progress(p)

            if let target = scanTarget(dir: dir, framesScanned: &p.framesScanned, progress: progress, snapshot: p) {
                targets.append(target)
            }
        }

        p.completedTargets = subDirs.count
        p.currentTargetName = ""
        p.phase = .done
        progress(p)

        targets.sort { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        return targets
    }

    private static func scanTarget(
        dir: URL,
        framesScanned: inout Int,
        progress: @escaping @Sendable (ScanProgress) -> Void,
        snapshot: ScanProgress
    ) -> Target? {
        let fm = FileManager.default
        let name = String(dir.lastPathComponent.dropLast("_sub".count))
        guard let entries = try? fm.contentsOfDirectory(
            at: dir,
            includingPropertiesForKeys: [.fileSizeKey, .isRegularFileKey],
            options: [.skipsHiddenFiles]
        ) else { return nil }

        // Tally folder size and build a quick size lookup for sidecar accounting.
        var sizes: [URL: Int64] = [:]
        var folderBytes: Int64 = 0
        for url in entries {
            guard let r = try? url.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey]),
                  r.isRegularFile == true,
                  let size = r.fileSize else { continue }
            let s = Int64(size)
            sizes[url] = s
            folderBytes += s
        }

        let fitsURLs = entries.filter(isFits)
        if fitsURLs.isEmpty { return nil }

        var frames: [FitsFrame] = []
        frames.reserveCapacity(fitsURLs.count)
        var localSnapshot = snapshot
        for url in fitsURLs {
            if let frame = parseFrame(url: url, siblings: entries, sizes: sizes) {
                frames.append(frame)
            }
            framesScanned += 1
            // Throttle progress updates to roughly every 5 frames to avoid hammering the UI.
            if framesScanned % 5 == 0 {
                localSnapshot.framesScanned = framesScanned
                progress(localSnapshot)
            }
        }
        // Final flush for this target.
        localSnapshot.framesScanned = framesScanned
        progress(localSnapshot)

        if frames.isEmpty { return nil }
        frames.sort { $0.dateObs < $1.dateObs }
        let sessions = groupSessions(frames: frames)
        return Target(name: name, folderURL: dir, sessions: sessions, folderBytes: folderBytes)
    }

    private static func isFits(_ url: URL) -> Bool {
        let ext = url.pathExtension.lowercased()
        return ext == "fit" || ext == "fits"
    }

    private static func parseFrame(url: URL, siblings: [URL], sizes: [URL: Int64]) -> FitsFrame? {
        guard let header = FitsHeader.parse(url: url),
              let date = header.dateObs
        else { return nil }

        let base = url.deletingPathExtension().lastPathComponent
        let sidecars = siblings.filter { sc in
            guard !isFits(sc) else { return false }
            let n = sc.deletingPathExtension().lastPathComponent
            return n == base || n == base + "_thn"
        }

        let frameBytes = sizes[url] ?? 0
        let sidecarBytes = sidecars.reduce(0 as Int64) { $0 + (sizes[$1] ?? 0) }

        return FitsFrame(
            url: url,
            dateObs: date,
            exposure: header.exposure,
            filter: header.filter,
            object: header.object.isEmpty ? url.deletingLastPathComponent().lastPathComponent : header.object,
            imageType: header.imageType,
            gain: header.gain,
            ccdTemp: header.ccdTemp,
            instrument: header.instrument,
            telescope: header.telescope,
            sidecarURLs: sidecars,
            fileSize: frameBytes,
            sidecarBytes: sidecarBytes
        )
    }

    static func groupSessions(frames: [FitsFrame]) -> [Session] {
        guard !frames.isEmpty else { return [] }
        var buckets: [[FitsFrame]] = [[frames[0]]]
        for i in 1..<frames.count {
            let prev = frames[i - 1].dateObs
            let curr = frames[i].dateObs
            if curr.timeIntervalSince(prev) > sessionGap {
                buckets.append([frames[i]])
            } else {
                buckets[buckets.count - 1].append(frames[i])
            }
        }
        return buckets.map { Session(frames: $0) }
    }
}
