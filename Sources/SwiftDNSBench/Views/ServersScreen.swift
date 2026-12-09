import SwiftUI

struct ServersScreen: View {
    @Environment(LibraryStore.self) private var library
    @Environment(\.textScale) private var scale
    @State private var filter = RegionFilter.all
    @State private var query = ""
    @State private var newAddress = ""
    @State private var addError: String?
    @State private var anchor: UUID?
    @State private var scrollTarget: UUID?

    private var visible: [DNSServer] { ServerList.visible(library.servers, filter: filter, query: query) }

    var body: some View {
        let visible = visible
        let visibleIDs = visible.map(\.id)
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                titleRow
                regionPills.padding(.top, 16)
                addBar.padding(.top, 16)
                if let addError {
                    Text(addError).appFont(.secondary).foregroundStyle(.red).padding(.top, 6)
                }
                headerRow(visible).padding(.top, 10)
                if visible.isEmpty {
                    Text("No matching servers")
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    list(visible, visibleIDs: visibleIDs)
                }
            }
            .padding(.horizontal, 28)
            .padding(.top, 20)
            footer
        }
    }

    private var titleRow: some View {
        HStack {
            Text("DNS Servers").appFont(.pageTitle)
            Spacer()
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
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

    private var regionPills: some View {
        HStack(spacing: 2) {
            ForEach(RegionFilter.allCases, id: \.self) { option in
                let isSelected = option == filter
                Button { filter = option } label: {
                    Text(option.title)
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
    }

    private var addBar: some View {
        let canAdd = !newAddress.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        return HStack(spacing: 10) {
            TextField("Add a DNS server by IP address", text: $newAddress)
                .accessibilityLabel("Add a DNS server by IP address")
                .textFieldStyle(.plain)
                .padding(.horizontal, 12)
                .frame(height: 34 * scale)
                .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
                .overlay { RoundedRectangle(cornerRadius: 8).strokeBorder(Color(nsColor: .separatorColor), lineWidth: 1) }
                .onSubmit(addServer)
                .onChange(of: newAddress) { addError = nil }
            Button(action: addServer) {
                Image(systemName: "plus")
                    .fontWeight(.semibold)
                    .foregroundStyle(.white)
                    .frame(width: 36 * scale, height: 34 * scale)
                    .background(Color.accentColor, in: RoundedRectangle(cornerRadius: 8))
                    .contentShape(RoundedRectangle(cornerRadius: 8))
            }
            .buttonStyle(.plain)
            .disabled(!canAdd)
            .opacity(canAdd ? 1 : 0.5)
            .accessibilityLabel("Add server")
        }
        .padding(.vertical, 10)
        .padding(.leading, 16)
        .padding(.trailing, 10)
        .background(Palette.raised, in: RoundedRectangle(cornerRadius: 12))
    }

    private func headerRow(_ visible: [DNSServer]) -> some View {
        // SwiftUI sets each source in turn: the first call switches every shown row in one save, the rest change nothing.
        let ids = Set(visible.map(\.id))
        let bindings = visible.map { server in
            Binding(get: { server.isEnabled }, set: { library.setEnabled(ids, to: $0) })
        }
        return HStack(spacing: 0) {
            Toggle(sources: bindings, isOn: \.self) { Text("All servers") }
                .toggleStyle(.checkbox)
                .labelsHidden()
                .accessibilityLabel("Switch all shown servers on or off")
                .frame(width: 44 * scale)
            Group {
                Text("Name").frame(maxWidth: .infinity, alignment: .leading)
                Text("Address").frame(width: 360 * scale, alignment: .leading)
                Text("Protocol").frame(width: 90 * scale, alignment: .leading)
                Text("Region").frame(width: 140 * scale, alignment: .leading)
            }
            .appFont(.secondary)
            .fontWeight(.semibold)
            .foregroundStyle(.secondary)
            Color.clear.frame(width: 40 * scale, height: 1)
        }
        .frame(height: 36 * scale)
        .overlay(alignment: .bottom) { Divider() }
    }

    private func list(_ visible: [DNSServer], visibleIDs: [UUID]) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(visible) { server in
                        ServerRow(
                            server: server,
                            isEnabled: Binding(
                                get: { server.isEnabled },
                                set: { newValue in
                                    // Shift as it was on the click that toggled this box.
                                    let ids = NSApp.currentEvent?.modifierFlags.contains(.shift) == true
                                        ? ServerList.rangeIDs(visible: visibleIDs, anchor: anchor, clicked: server.id)
                                        : [server.id]
                                    library.setEnabled(Set(ids), to: newValue)
                                    anchor = server.id
                                }
                            ),
                            remove: { library.removeServer(server.id) }
                        )
                        .id(server.id)
                    }
                }
            }
            .onChange(of: scrollTarget) { _, id in
                if let id { proxy.scrollTo(id) }
            }
        }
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
            // The new row only shows under All with no search.
            filter = .all
            query = ""
            scrollTarget = server.id
        }
    }
}

private struct ServerRow: View {
    let server: DNSServer
    @Binding var isEnabled: Bool
    let remove: () -> Void
    @Environment(\.textScale) private var scale

    var body: some View {
        HStack(spacing: 0) {
            Toggle(isOn: $isEnabled) { Text(server.name) }
                .toggleStyle(.checkbox)
                .labelsHidden()
                .accessibilityLabel(server.name)
                .frame(width: 44 * scale)
            HStack(spacing: 12) {
                Text(ServerList.avatarInitials(server.avatarName))
                    .font(.system(size: 11.2 * scale, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 28, height: 28)
                    .background(Color(hex: server.colorHex ?? "#636366"), in: Circle())
                Text(server.name).lineLimit(1).truncationMode(.tail)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text(server.displayAddress)
                .appFont(.mono)
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(width: 360 * scale, alignment: .leading)
            Text(server.proto.shortTitle)
                .appFont(.secondary)
                .fontWeight(.semibold)
                .padding(.vertical, 3)
                .padding(.horizontal, 10)
                .background(.quaternary, in: RoundedRectangle(cornerRadius: 6))
                .frame(width: 90 * scale, alignment: .leading)
            Text(server.isSystem ? "System" : server.isCustom ? "Custom" : server.region.title)
                .frame(width: 140 * scale, alignment: .leading)
            ZStack { // a ZStack keeps its width when empty, so the columns stay aligned with the header
                if server.isCustom {
                    Button(action: remove) { Image(systemName: "trash") }
                        .buttonStyle(.borderless)
                        .accessibilityLabel("Remove \(server.address)")
                }
            }
            .frame(width: 40 * scale)
        }
        .frame(height: 48 * scale)
        .overlay(alignment: .bottom) { Divider() }
    }
}
