import SwiftUI

struct ContentView: View {
    @Environment(Library.self) private var library
    @State private var selectedTargetID: Target.ID? = nil

    var body: some View {
        NavigationSplitView {
            sidebar
                .navigationSplitViewColumnWidth(min: 240, ideal: 300, max: 380)
        } detail: {
            detail
        }
        .toolbar {
            ToolbarItem(placement: .navigation) {
                if library.isScanning {
                    ProgressView().controlSize(.small)
                }
            }
            ToolbarItem(placement: .primaryAction) {
                Button {
                    Task { await library.refresh() }
                } label: {
                    Label("Rescan", systemImage: "arrow.clockwise")
                }
                .disabled(library.isScanning)
                .help("Rescan the Seestar drive")
            }
        }
        .navigationTitle("Seestar Manager")
        .onChange(of: library.targets) { _, new in
            if let id = selectedTargetID, !new.contains(where: { $0.id == id }) {
                selectedTargetID = nil
            }
            if selectedTargetID == nil { selectedTargetID = new.first?.id }
        }
    }

    private var sidebar: some View {
        VStack(spacing: 0) {
            List(library.targets, selection: $selectedTargetID) { target in
                HStack(spacing: 10) {
                    TargetThumbnail(target: target, size: 44)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(target.name).font(.headline)
                        Text("\(target.totalFrames) frames · \(Fmt.duration(target.totalExposure))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(Fmt.bytes(target.folderBytes))
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                    }
                }
                .tag(target.id)
            }
            Divider()
            footer
        }
    }

    @ViewBuilder
    private var footer: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let info = library.volumeInfo {
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Image(systemName: "externaldrive")
                            .foregroundStyle(.secondary)
                        Text("Seestar drive")
                            .font(.caption.bold())
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("\(Int(info.usedFraction * 100))% used")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                    ProgressView(value: Double(info.usedBytes),
                                 total: max(Double(info.totalBytes), 1))
                        .progressViewStyle(.linear)
                    HStack {
                        Text("\(Fmt.bytes(info.availableBytes)) free")
                        Spacer()
                        Text("of \(Fmt.bytes(info.totalBytes))")
                    }
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                }
            } else if !library.seestarAvailable {
                Label("Seestar not mounted", systemImage: "externaldrive.badge.xmark")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if let progress = library.scanProgress {
                Divider()
                VStack(alignment: .leading, spacing: 4) {
                    Text(progress.summary)
                        .font(.caption)
                        .lineLimit(2)
                    if progress.totalTargets > 0 {
                        ProgressView(value: Double(progress.completedTargets),
                                     total: Double(progress.totalTargets))
                            .progressViewStyle(.linear)
                    } else {
                        ProgressView().progressViewStyle(.linear)
                    }
                }
            } else if !library.statusMessage.isEmpty {
                Divider()
                Text(library.statusMessage)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(10)
    }

    @ViewBuilder
    private var detail: some View {
        if !library.seestarAvailable {
            ContentUnavailableView(
                "Seestar not connected",
                systemImage: "externaldrive.badge.xmark",
                description: Text("Connect your Seestar S30 Pro. The drive should appear at \(library.seestarURL.path). Then choose Rescan.")
            )
        } else if library.targets.isEmpty && library.isScanning {
            VStack(spacing: 12) {
                ProgressView().controlSize(.large)
                if let p = library.scanProgress {
                    Text(p.summary)
                        .foregroundStyle(.secondary)
                    if p.totalTargets > 0 {
                        ProgressView(value: Double(p.completedTargets),
                                     total: Double(p.totalTargets))
                            .frame(maxWidth: 280)
                    }
                } else {
                    Text("Scanning Seestar…").foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if library.targets.isEmpty {
            ContentUnavailableView(
                "No targets found",
                systemImage: "moon.stars",
                description: Text("No *_sub folders with FITS frames were found on the Seestar.")
            )
        } else if let id = selectedTargetID,
                  let target = library.targets.first(where: { $0.id == id }) {
            TargetDetailView(target: target)
        } else {
            Text("Select a target")
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}
