import SwiftUI

enum Screen: String, CaseIterable, Identifiable {
    case benchmark, webTest, servers, websites, history, faq

    var id: Self { self }

    var railTitle: String {
        switch self {
        case .benchmark: "Benchmark"
        case .webTest: "Web Test"
        case .servers: "Servers"
        case .websites: "Websites"
        case .history: "History"
        case .faq: "FAQ"
        }
    }

    var title: String {
        switch self {
        case .benchmark: "DNS Benchmark"
        case .webTest: "Website Response Test"
        case .servers: "DNS Servers"
        case .websites: "Websites"
        case .history: "History"
        case .faq: "FAQ"
        }
    }

    var symbol: String {
        switch self {
        case .benchmark: "gauge.with.needle"
        case .webTest: "globe"
        case .servers: "server.rack"
        case .websites: "macwindow"
        case .history: "clock"
        case .faq: "questionmark.circle"
        }
    }
}

struct AppShell: View {
    @SceneStorage("screen") private var screen = Screen.benchmark
    @AppStorage("textSize") private var textSize = TextSize.standard

    var body: some View {
        HStack(spacing: 0) {
            IconRail(selection: $screen)
            Rectangle().fill(Color(nsColor: .separatorColor)).frame(width: 1)
            ScreenContent(screen: $screen)
        }
        .ignoresSafeArea(.container, edges: .top)
        .appFont(.body) // inside the scale below, so it reads the chosen size
        .controlSize(textSize.controlSize)
        .environment(\.textScale, textSize.scale)
        // An empty, see-through toolbar makes the title bar 52 pt tall, which centers the traffic lights over the rail.
        .toolbar { ToolbarItem(placement: .principal) { Color.clear.frame(width: 1, height: 1) } }
        .toolbarBackground(.hidden, for: .windowToolbar)
    }
}

private struct IconRail: View {
    @Binding var selection: Screen
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        // Tight enough that all seven tiles fit a 620 pt window at Extra Large text.
        VStack(spacing: 6) {
            Color.clear.frame(height: 46) // 52 pt top area minus the 6 pt gap; traffic lights sit here
            item(.benchmark)
            item(.webTest)
            Color.clear.frame(height: 12) // separates the tests from the libraries
            item(.servers)
            item(.websites)
            item(.history)
            Spacer(minLength: 0)
            item(.faq)
            RailItem(title: "Settings", symbol: "gearshape", isActive: false) { openSettings() }
        }
        .padding(.top, 12)
        .padding(.bottom, 16)
        .padding(.horizontal, 4)
        .frame(minWidth: 84)
        .fixedSize(horizontal: true, vertical: false)
        .background(Palette.railBackground)
    }

    private func item(_ screen: Screen) -> some View {
        RailItem(title: screen.railTitle, symbol: screen.symbol, isActive: selection == screen) {
            selection = screen
        }
    }
}

private struct RailItem: View {
    let title: String
    let symbol: String
    let isActive: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 5) {
                Image(systemName: symbol)
                    .font(.system(size: 22))
                    .foregroundStyle(isActive ? Color.white : Color.secondary)
                    .frame(width: 44, height: 44)
                    .background {
                        if isActive {
                            RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.accentColor)
                        }
                    }
                Text(title)
                    .appFont(.secondary)
                    .fontWeight(isActive ? .semibold : .regular)
                    .foregroundStyle(isActive ? Color.primary : Color.secondary)
                    .fixedSize()
            }
            .frame(minWidth: 76)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(title)
        .accessibilityLabel(title)
        .accessibilityAddTraits(isActive ? .isSelected : [])
    }
}

private struct ScreenContent: View {
    @Binding var screen: Screen

    var body: some View {
        VStack(spacing: 0) {
            Text("SwiftDNS Bench")
                .appFont(.headline)
                .frame(maxWidth: .infinity)
                .frame(height: 52)
            Rectangle().fill(Color(nsColor: .separatorColor)).frame(height: 1)
            if screen == .benchmark {
                BenchmarkScreen(show: { screen = $0 })
            } else if screen == .webTest {
                WebTestScreen(show: { screen = $0 })
            } else if screen == .servers {
                ServersScreen()
            } else if screen == .websites {
                WebsitesScreen()
            } else if screen == .history {
                HistoryScreen(show: { screen = $0 })
            } else if screen == .faq {
                FAQScreen()
            }
        }
        .background(Color(nsColor: .textBackgroundColor))
    }
}
