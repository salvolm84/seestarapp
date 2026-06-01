import Foundation
import Observation

@MainActor
@Observable
final class Library {
    var targets: [Target] = []
    var isScanning = false
    var statusMessage: String = ""
    var seestarURL: URL = URL(fileURLWithPath: "/Volumes/Seestar")
    var volumeInfo: VolumeInfo? = nil
    var scanProgress: ScanProgress? = nil

    var seestarAvailable: Bool {
        FileManager.default.fileExists(atPath: seestarURL.path)
    }

    func refresh() async {
        guard !isScanning else { return }
        if !seestarAvailable {
            targets = []
            volumeInfo = nil
            scanProgress = nil
            statusMessage = "Seestar drive not mounted at \(seestarURL.path)"
            return
        }

        isScanning = true
        scanProgress = ScanProgress()
        statusMessage = ""
        volumeInfo = VolumeInfo.read(volume: seestarURL)

        let url = seestarURL
        let (stream, continuation) = AsyncStream.makeStream(of: ScanProgress.self)

        let scanTask = Task.detached(priority: .userInitiated) { () -> [Target] in
            let result = Scanner.scan(volume: url) { p in
                continuation.yield(p)
            }
            continuation.finish()
            return result
        }

        for await p in stream {
            self.scanProgress = p
        }

        let result = await scanTask.value
        self.targets = result
        self.volumeInfo = VolumeInfo.read(volume: seestarURL)
        self.scanProgress = nil
        self.isScanning = false

        let totalFrames = targets.reduce(0) { $0 + $1.totalFrames }
        let totalBytes = targets.reduce(0) { $0 + $1.folderBytes }
        let totalExp = targets.reduce(0.0) { $0 + $1.totalExposure }
        statusMessage = "\(targets.count) targets · \(totalFrames) frames · \(Fmt.duration(totalExp)) · \(Fmt.bytes(totalBytes))"
    }

    /// Copies a session's FITS files into `<destinationRoot>/<session-folder>/`.
    /// Returns (copied, skipped, failed). `progress` is invoked on a background thread.
    func copySession(
        _ session: Session,
        to destinationRoot: URL,
        progress: @escaping @Sendable (CopyProgress) -> Void
    ) async throws -> (destination: URL, copied: Int, skipped: Int, failed: Int) {
        let fm = FileManager.default
        let subdir = destinationRoot.appendingPathComponent(session.folderSafeLabel)
        try fm.createDirectory(at: subdir, withIntermediateDirectories: true)

        let frames = session.frames
        let totalBytes = frames.reduce(0) { $0 + $1.fileSize }

        let result: (Int, Int, Int) = await Task.detached(priority: .userInitiated) {
            var copied = 0, skipped = 0, failed = 0
            var bytesCompleted: Int64 = 0
            var p = CopyProgress(totalFiles: frames.count, filesCompleted: 0,
                                 totalBytes: totalBytes, bytesCompleted: 0,
                                 currentFile: "")
            progress(p)

            for frame in frames {
                p.currentFile = frame.url.lastPathComponent
                progress(p)

                let dst = subdir.appendingPathComponent(frame.url.lastPathComponent)
                if fm.fileExists(atPath: dst.path) {
                    skipped += 1
                } else {
                    do {
                        try fm.copyItem(at: frame.url, to: dst)
                        copied += 1
                    } catch {
                        failed += 1
                    }
                }
                bytesCompleted += frame.fileSize
                p.filesCompleted = copied + skipped + failed
                p.bytesCompleted = bytesCompleted
                progress(p)
            }
            p.currentFile = ""
            progress(p)
            return (copied, skipped, failed)
        }.value

        return (subdir, result.0, result.1, result.2)
    }

    /// Permanently deletes a session's FITS files and their preview sidecars.
    /// Returns (deleted, failed).
    func deleteSession(_ session: Session, target: Target) async throws -> (Int, Int) {
        let fm = FileManager.default
        let urls: [URL] = session.frames.flatMap { [$0.url] + $0.sidecarURLs }
        let result: (Int, Int) = await Task.detached(priority: .userInitiated) {
            var deleted = 0, failed = 0
            for url in urls {
                do {
                    try fm.removeItem(at: url)
                    deleted += 1
                } catch {
                    failed += 1
                }
            }
            return (deleted, failed)
        }.value
        await refresh()
        return result
    }
}
