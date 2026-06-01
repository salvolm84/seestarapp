import SwiftUI
import AppKit

struct TargetDetailView: View {
    let target: Target

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .top, spacing: 16) {
                    VStack(spacing: 4) {
                        TargetThumbnail(target: target, size: 120)
                        Text("Image: Wikipedia")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text(target.name)
                            .font(.largeTitle).bold()
                        Text("\(target.totalFrames) frames · total exposure \(Fmt.duration(target.totalExposure)) · \(target.sessions.count) session\(target.sessions.count == 1 ? "" : "s") · \(Fmt.bytes(target.folderBytes)) on disk")
                            .foregroundStyle(.secondary)
                        Text(target.folderURL.path)
                            .font(.caption.monospaced())
                            .foregroundStyle(.tertiary)
                            .textSelection(.enabled)
                    }
                    Spacer(minLength: 0)
                }

                ForEach(target.sessions) { session in
                    SessionCard(target: target, session: session)
                }
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

struct SessionCard: View {
    let target: Target
    let session: Session

    @Environment(Library.self) private var library
    @State private var expanded = true
    @State private var fileListExpanded = false
    @State private var working = false
    @State private var status: String? = nil
    @State private var confirmDelete = false
    @State private var copyProgress: CopyProgress? = nil

    static let lpBorderColor = Color(red: 0.55, green: 0.10, blue: 0.10)

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            header

            if expanded {
                metadataGrid
                actions
                if let cp = copyProgress { copyProgressView(cp) }
                if let status { statusLine(status) }
                DisclosureGroup(isExpanded: $fileListExpanded) {
                    fileList
                } label: {
                    Text("\(session.frames.count) FITS files")
                        .font(.callout)
                }
                .padding(.top, 4)
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(Color(nsColor: .controlBackgroundColor))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(session.lpEnabled ? SessionCard.lpBorderColor : Color(nsColor: .separatorColor),
                        lineWidth: session.lpEnabled ? 2 : 1)
        )
        .alert("Permanently delete this session?", isPresented: $confirmDelete) {
            Button("Cancel", role: .cancel) {}
            Button("Delete", role: .destructive) { delete() }
        } message: {
            Text("This will permanently remove \(session.frames.count) FITS file\(session.frames.count == 1 ? "" : "s") and their preview JPEGs from the Seestar. This cannot be undone.")
        }
    }

    private var lpBadge: some View {
        Text("LP")
            .font(.caption2.bold())
            .foregroundStyle(.white)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(
                Capsule().fill(Self.lpBorderColor)
            )
            .help("Light-pollution filter was enabled for this session")
    }

    private var header: some View {
        HStack(spacing: 10) {
            Button {
                withAnimation(.easeInOut(duration: 0.15)) { expanded.toggle() }
            } label: {
                Image(systemName: expanded ? "chevron.down" : "chevron.right")
                    .frame(width: 14)
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    Text(session.label).font(.headline)
                    if session.lpEnabled { lpBadge }
                }
                Text("\(session.frames.count) × \(Fmt.exposure(session.dominantExposure)) · \(Fmt.duration(session.totalExposure)) · \(Fmt.bytes(session.totalBytes))")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if working { ProgressView().controlSize(.small) }
        }
        .contentShape(Rectangle())
        .onTapGesture {
            withAnimation(.easeInOut(duration: 0.15)) { expanded.toggle() }
        }
    }

    private var metadataGrid: some View {
        Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 16, verticalSpacing: 4) {
            row("Filter", session.filtersSummary.isEmpty ? "—" : session.filtersSummary)
            row("Image type", session.imageTypesSummary.isEmpty ? "—" : session.imageTypesSummary)
            row("Gain", session.gainSummary)
            row("Disk usage", Fmt.bytes(session.totalBytes))
            if let t = session.avgTemp {
                row("Sensor temp (avg)", String(format: "%.1f °C", t))
            }
            if let inst = session.frames.first?.instrument, !inst.isEmpty {
                row("Camera", inst)
            }
            if let scope = session.frames.first?.telescope, !scope.isEmpty {
                row("Telescope", scope)
            }
        }
        .font(.callout)
    }

    @ViewBuilder
    private func row(_ label: String, _ value: String) -> some View {
        GridRow {
            Text(label).foregroundStyle(.secondary)
            Text(value).textSelection(.enabled)
        }
    }

    private var actions: some View {
        HStack(spacing: 10) {
            Button {
                copy()
            } label: {
                Label("Copy to Mac…", systemImage: "square.and.arrow.down")
            }
            .disabled(working)

            Button(role: .destructive) {
                confirmDelete = true
            } label: {
                Label("Delete session", systemImage: "trash")
            }
            .disabled(working)
            Spacer()
        }
        .padding(.top, 2)
    }

    private func statusLine(_ text: String) -> some View {
        Text(text)
            .font(.caption)
            .foregroundStyle(.secondary)
    }

    private func copyProgressView(_ cp: CopyProgress) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            ProgressView(value: cp.fraction)
                .progressViewStyle(.linear)
            HStack {
                Text("\(cp.filesCompleted) of \(cp.totalFiles) files")
                Spacer()
                Text("\(Fmt.bytes(cp.bytesCompleted)) of \(Fmt.bytes(cp.totalBytes))")
                Text("(\(Int(cp.fraction * 100))%)")
                    .foregroundStyle(.secondary)
            }
            .font(.caption.monospacedDigit())
            .foregroundStyle(.secondary)
            if !cp.currentFile.isEmpty {
                Text(cp.currentFile)
                    .font(.caption.monospaced())
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
        }
        .padding(.top, 2)
    }

    private var fileList: some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(session.frames) { frame in
                HStack {
                    Text(frame.url.lastPathComponent)
                        .font(.caption.monospaced())
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Spacer()
                    Text(Fmt.exposure(frame.exposure))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 1)
            }
        }
        .padding(.leading, 18)
    }

    // MARK: - Actions

    private func copy() {
        let panel = NSOpenPanel()
        panel.title = "Choose destination folder"
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = true
        panel.prompt = "Copy Here"
        guard panel.runModal() == .OK, let dst = panel.url else { return }

        let totalBytes = session.frames.reduce(0) { $0 + $1.fileSize }
        working = true
        status = nil
        copyProgress = CopyProgress(
            totalFiles: session.frames.count,
            filesCompleted: 0,
            totalBytes: totalBytes,
            bytesCompleted: 0,
            currentFile: ""
        )

        let (stream, continuation) = AsyncStream.makeStream(of: CopyProgress.self)
        let session = self.session

        let copyTask = Task { () -> Result<(URL, Int, Int, Int), Error> in
            do {
                let result = try await library.copySession(session, to: dst) { p in
                    continuation.yield(p)
                }
                continuation.finish()
                return .success((result.destination, result.copied, result.skipped, result.failed))
            } catch {
                continuation.finish()
                return .failure(error)
            }
        }

        Task {
            for await p in stream {
                self.copyProgress = p
            }
            let outcome = await copyTask.value
            switch outcome {
            case .success(let (destURL, copied, skipped, failed)):
                var parts = ["Copied \(copied)"]
                if skipped > 0 { parts.append("skipped \(skipped) existing") }
                if failed > 0 { parts.append("\(failed) failed") }
                status = parts.joined(separator: " · ") + " → \(destURL.path)"
            case .failure(let e):
                status = "Copy failed: \(e.localizedDescription)"
            }
            copyProgress = nil
            working = false
        }
    }

    private func delete() {
        working = true
        status = "Deleting…"
        Task {
            do {
                let (deleted, failed) = try await library.deleteSession(session, target: target)
                if failed == 0 {
                    status = "Deleted \(deleted) file\(deleted == 1 ? "" : "s")."
                } else {
                    status = "Deleted \(deleted); \(failed) failed."
                }
            } catch {
                status = "Delete failed: \(error.localizedDescription)"
            }
            working = false
        }
    }
}
