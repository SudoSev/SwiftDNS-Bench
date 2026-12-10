import SwiftUI

struct ServersScreen: View {
    @Environment(LibraryStore.self) private var library
    @Environment(\.textScale) private var scale
    @State private var filter = RegionFilter.all
    @State private var status = StatusFilter.all
    @State private var proto: DNSProtocol?
    @State private var query = ""
    @State private var newAddress = ""
    @State private var addError: String?
    @State private var anchor: UUID?
    @State private var scrollTarget: UUID?

    private var visible: [DNSServer] {
        ServerList.visible(library.servers, filter: filter, status: status, proto: proto, query: query)
    }

    var body: some View {
        let visible = visible
        let speeds = ServerSpeed.all(in: library.runs)
        let ranking = SpeedRanking(servers: library.servers, speeds: speeds)
        let visibleIDs = visible.map(\.id)
        let columns = ServerColumns(library.servers, scale: scale)
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                titleRow
                filterRow(ranking).padding(.top, 16)
                addBar.padding(.top, 16)
                if let addError {
                    Text(addError).appFont(.secondary).foregroundStyle(.red).padding(.top, 6)
                }
                
                if visible.isEmpty {
                    Spacer().frame(height: 10)
                    Text("No matching servers")
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    list(visible, visibleIDs: visibleIDs, speeds: speeds, ranking: ranking, columns: columns)
                }
            }
            .padding(.horizontal, 28)
            .padding(.top, 20)
            footer
        }
    }

    private var titleRow: some View {
        HStack {
            Text("DNS Servers").appFont(.pageTitle).accessibilityAddTraits(.isHeader)
            Spacer()
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary).accessibilityHidden(true)
                TextField("Search", text: $query)
                    .textFieldStyle(.plain)
                    .accessibilityLabel("Search servers")
            }
            .padding(.horizontal, 10)
            .frame(width: 280, height: 34 * scale)
            .background(Palette.raised, in: RoundedRectangle(cornerRadius: 8))
            .overlay { RoundedRectangle(cornerRadius: 8).strokeBorder(Color(nsColor: .separatorColor), lineWidth: 1) }
        }
    }

    private func filterRow(_ ranking: SpeedRanking) -> some View {
        let pills = HStack(spacing: 12) {
            PillGroup(label: "Status", options: StatusFilter.allCases, title: \.title, selected: status) { status = $0 }
            PillGroup(label: "Protocol", options: DNSProtocol.allCases, title: \.shortTitle, selected: proto) { proto = proto == $0 ? nil : $0 }
            regionMenu
        }
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: 16) {
                pills
                Spacer(minLength: 16)
                ranking.strip()
            }
            VStack(alignment: .leading, spacing: 10) {
                pills
                ranking.strip()
            }
        }
    }

    private var regionMenu: some View {
        Menu {
            ForEach(RegionFilter.allCases, id: \.self) { option in
                Button(option.title) { filter = option }
            }
        } label: {
            Text(filter.title)
        }
        .menuStyle(.button)
        .fixedSize()
        .accessibilityLabel("Region")
        .accessibilityValue(filter.title)
    }

    private var addBar: some View {
        AddBar(placeholder: "Add a DNS server by IP address", buttonLabel: "Add server", text: $newAddress, add: addServer)
            .onChange(of: newAddress) { addError = nil }
    }

    private func header(_ visible: [DNSServer], columns: ServerColumns) -> some View {
        // SwiftUI sets each source in turn: the first call switches every shown row in one save, the rest change nothing.
        let ids = Set(visible.map(\.id))
        let bindings = visible.map { server in
            Binding(get: { server.isEnabled }, set: { library.setEnabled(ids, to: $0) })
        }
        return HStack(spacing: ServerColumns.spacing) {
            Toggle(sources: bindings, isOn: \.self) { Text("All servers") }
                .toggleStyle(.checkbox)
                .labelsHidden()
                .accessibilityLabel("Switch all shown servers on or off")
            Text("Name").frame(maxWidth: .infinity, alignment: .leading)
            Text("Address").frame(width: columns.address, alignment: .leading)
            Text("Protocol").frame(width: columns.proto, alignment: .leading)
            Text("Provider").frame(width: columns.provider, alignment: .leading)
            Text("Avg Speed").frame(width: columns.speed, alignment: .leading)
            Text("Answered").frame(width: columns.answered, alignment: .leading)
            Color.clear.frame(width: columns.trash, height: 1)
        }
        .appFont(.secondary)
        .fontWeight(.semibold)
        .foregroundStyle(.secondary)
        .frame(height: 36 * scale)
    }

    private func list(_ visible: [DNSServer], visibleIDs: [UUID], speeds: [UUID: ServerSpeed], ranking: SpeedRanking, columns: ServerColumns) -> some View {
        // Lazy, so only the rows on screen get built and laid out; ServerColumns keeps them lined up.
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    header(visible, columns: columns)
                    Divider()
                    ForEach(visible) { server in
                        row(server, speed: speeds[server.id], ranking: ranking, visibleIDs: visibleIDs, columns: columns)
                        Divider()
                    }
                }
            }
            .padding(.top, 10)
            .onChange(of: scrollTarget) { _, id in
                if let id { proxy.scrollTo(id) }
            }
        }
    }

    private func row(_ server: DNSServer, speed: ServerSpeed?, ranking: SpeedRanking, visibleIDs: [UUID], columns: ServerColumns) -> some View {
        let isEnabled = Binding(
            get: { server.isEnabled },
            set: { newValue in
                // Shift as it was on the click that toggled this box.
                let ids = NSApp.currentEvent?.modifierFlags.contains(.shift) == true
                    ? ServerList.rangeIDs(visible: visibleIDs, anchor: anchor, clicked: server.id)
                    : [server.id]
                library.setEnabled(Set(ids), to: newValue)
                anchor = server.id
            }
        )
        return HStack(spacing: ServerColumns.spacing) {
            Toggle(isOn: isEnabled) { Text(server.name) }
                .toggleStyle(.checkbox)
                .labelsHidden()
                .accessibilityLabel(server.name)
            HStack(spacing: 12) {
                Avatar(name: server.avatarName, colorHex: server.colorHex, size: 28)
                Text(server.name).lineLimit(1).truncationMode(.tail)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text(ServerColumns.address(server))
                .appFont(.mono)
                .help(server.displayAddress)
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(width: columns.address, alignment: .leading)
            ProtocolBadge(proto: server.proto).frame(width: columns.proto, alignment: .leading)
            Text(ServerColumns.provider(server)).lineLimit(1).frame(width: columns.provider, alignment: .leading)
            HStack(spacing: 10) {
                if let speed {
                    // A fixed slot for the number keeps the bars lined up.
                    Text("\(Format.ms(speed.average)) ms")
                        .fontWeight(.semibold)
                        .monospacedDigit()
                        .frame(minWidth: 72 * scale, alignment: .trailing)
                    SpeedBar(average: speed.average).accessibilityHidden(true)
                    Group {
                        if server.id == ranking.fastest {
                            Image(systemName: "bolt.fill").foregroundStyle(.green).accessibilityLabel("Fastest")
                        } else if ranking.slowest.contains(server.id) {
                            Image(systemName: "tortoise.fill").foregroundStyle(.red).accessibilityLabel("One of the slowest")
                        }
                    }
                    .font(.system(size: 13 * scale))
                    .frame(width: 20)
                } else {
                    Text("Not tested").foregroundStyle(.tertiary)
                }
            }
            .fixedSize()
            .frame(width: columns.speed, alignment: .leading)
            Group {
                if let speed {
                    Text(Format.answered(speed.answered))
                        .monospacedDigit()
                        .foregroundStyle(speed.answered < 0.9 ? Color.red : Color.primary)
                } else {
                    Text("\u{2013}").foregroundStyle(.secondary)
                }
            }
            .frame(width: columns.answered, alignment: .leading)
            Group {
                if server.isCustom {
                    Button { library.removeServer(server.id) } label: { Image(systemName: "trash") }
                        .buttonStyle(.borderless)
                        .accessibilityLabel("Remove \(server.address)")
                } else {
                    Color.clear.frame(height: 1)
                }
            }
            .frame(width: columns.trash)
        }
        .frame(minHeight: 44 * scale)
        .id(server.id)
    }

    private var footer: some View {
        Text("\(library.servers.count(where: \.isEnabled)) of \(library.servers.count) on · Shift-click a checkbox to switch a whole range")
            .appFont(.secondary)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity)
            .frame(height: 40 * scale)
            .overlay(alignment: .top) { Divider() }
    }

    private func addServer() {
        switch library.addCustomServer(newAddress) {
        case .failure(let error):
            addError = error.message
        case .success(let server):
            newAddress = ""
            // The new row only shows under All regions with no other filter or search.
            filter = .all
            status = .all
            proto = nil
            query = ""
            scrollTarget = server.id
        }
    }
}

/// Column widths: each column's widest text across every server, in the fonts the rows use. A Grid would measure the
/// same, but it builds every row; this lets the list stay lazy and keeps columns still when a filter changes.
struct ServerColumns {
    static let spacing: CGFloat = 14
    let address: CGFloat, proto: CGFloat, provider: CGFloat, speed: CGFloat, answered: CGFloat, trash: CGFloat

    init(_ servers: [DNSServer], scale: CGFloat) {
        func widest(_ texts: [String], _ font: NSFont) -> CGFloat {
            texts.map { ($0 as NSString).size(withAttributes: [.font: font]).width.rounded(.up) }.max() ?? 0
        }
        let header = NSFont.systemFont(ofSize: AppFont.secondary.baseSize * scale, weight: .semibold)
        let body = NSFont.systemFont(ofSize: AppFont.body.baseSize * scale)
        let mono = NSFont.monospacedSystemFont(ofSize: AppFont.mono.baseSize * scale, weight: .regular)
        func column(_ title: String, _ content: CGFloat) -> CGFloat { max(widest([title], header), content) }
        address = column("Address", min(240 * scale, widest(servers.map(Self.address), mono)))
        // The badge pads its text by 10 on each side.
        proto = column("Protocol", widest(DNSProtocol.allCases.map(\.shortTitle), header) + 20)
        provider = column("Provider", widest(servers.map(Self.provider), body))
        // Number slot, bar and icon slot with their gaps; "Not tested" is narrower.
        speed = column("Avg Speed", 72 * scale + 10 + 56 + 10 + 20)
        answered = column("Answered", widest(["100%"], body))
        trash = servers.contains(where: \.isCustom) ? 20 * scale : 1
    }

    /// DoH shows its host, as the results do; the full URL is in the tooltip.
    static func address(_ server: DNSServer) -> String {
        server.proto == .doh ? URL(string: server.address)?.host ?? server.displayAddress : server.displayAddress
    }

    static func provider(_ server: DNSServer) -> String {
        server.isSystem ? "System" : server.isCustom ? "Custom" : server.provider
    }
}

/// Which switched-on servers get the bolt and the tortoises, and the strip over the list.
private struct SpeedRanking {
    var fastest: UUID?
    /// The three slowest, never the fastest.
    var slowest: Set<UUID> = []
    private var ends: (fastest: (name: String, ms: Double), slowest: (name: String, ms: Double))?

    init(servers: [DNSServer], speeds: [UUID: ServerSpeed]) {
        let ranked = servers.filter(\.isEnabled).compactMap { server in
            speeds[server.id].map { (id: server.id, name: server.name, ms: $0.average) }
        }.sorted { $0.ms < $1.ms }
        guard let first = ranked.first, let last = ranked.last else { return }
        fastest = first.id
        slowest = Set(ranked.dropFirst().suffix(3).map(\.id))
        ends = ((first.name, first.ms), (last.name, last.ms))
    }

    @MainActor @ViewBuilder func strip() -> some View {
        if let ends {
            HStack(spacing: 20) {
                label("bolt.fill", .green, "Fastest", ends.fastest)
                label("tortoise.fill", .red, "Slowest", ends.slowest)
            }
            .appFont(.secondary)
            .lineLimit(1)
            .fixedSize()
        }
    }

    @MainActor private func label(_ symbol: String, _ color: Color, _ title: String, _ end: (name: String, ms: Double)) -> some View {
        HStack(spacing: 6) {
            Image(systemName: symbol).foregroundStyle(color).accessibilityHidden(true)
            Text("\(title): \(end.name) ") + Text("\(Format.ms(end.ms)) ms").fontWeight(.bold)
        }
    }
}

private struct SpeedBar: View {
    let average: Double

    var body: some View {
        RoundedRectangle(cornerRadius: 3)
            .fill(.quaternary)
            .frame(width: 56, height: 6)
            .overlay(alignment: .leading) {
                // A fixed 200 ms scale: one dead server at the timeout would flatten every other bar.
                RoundedRectangle(cornerRadius: 3).fill(color).frame(width: 56 * min(1, average / 200))
            }
    }

    private var color: Color {
        switch average {
        case ..<40: .green
        case ..<80: .yellow
        case ..<130: .orange
        default: .red
        }
    }
}

/// A row of pills; `selected` shows in the accent color. Same look as the Rounds control.
private struct PillGroup<Option: Hashable>: View {
    let label: String
    let options: [Option]
    let title: (Option) -> String
    let selected: Option?
    let select: (Option) -> Void
    @Environment(\.textScale) private var scale

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options, id: \.self) { option in
                let isSelected = option == selected
                Button { select(option) } label: {
                    Text(title(option))
                        .fontWeight(isSelected ? .semibold : .regular)
                        .foregroundStyle(isSelected ? Color.white : Color.primary)
                        .padding(.horizontal, 16)
                        .frame(height: 32 * scale)
                        .background(isSelected ? Color.accentColor : .clear, in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(2)
        .overlay { Capsule().strokeBorder(Color(nsColor: .separatorColor), lineWidth: 1) }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label)
    }
}
