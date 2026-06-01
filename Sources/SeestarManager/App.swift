import SwiftUI

@main
struct SeestarManagerApp: App {
    @State private var library = Library()

    var body: some Scene {
        WindowGroup("Seestar Manager") {
            ContentView()
                .environment(library)
                .frame(minWidth: 900, minHeight: 600)
                .task { await library.refresh() }
        }
        .commands {
            CommandGroup(after: .newItem) {
                Button("Rescan Seestar") {
                    Task { await library.refresh() }
                }
                .keyboardShortcut("r", modifiers: [.command])
            }
        }
    }
}
