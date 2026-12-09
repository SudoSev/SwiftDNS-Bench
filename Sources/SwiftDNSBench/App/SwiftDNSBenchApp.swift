import SwiftUI

@main
struct SwiftDNSBenchApp: App {
    @State private var library = LibraryStore()
    @State private var benchmark = DNSBenchmarkEngine()

    init() {
        // Launched unbundled via `swift run`: without this there is no menu bar and the window stays behind.
        NSApplication.shared.setActivationPolicy(.regular)
        NSApplication.shared.activate()
        TextSize.handleBiggerTextKeys()
        Theme.applySaved()
    }

    var body: some Scene {
        WindowGroup("SwiftDNS Bench") {
            AppShell()
                .frame(minWidth: 960, minHeight: 620)
                .environment(library)
                .environment(benchmark)
        }
        .windowToolbarStyle(.unified(showsTitle: false))
        .defaultSize(width: 1280, height: 820)
        .commands { TextSizeCommands() }

        Settings { SettingsView() }
    }
}
