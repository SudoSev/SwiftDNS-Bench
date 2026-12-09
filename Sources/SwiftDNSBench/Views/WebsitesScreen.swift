import SwiftUI

struct WebsitesScreen: View {
    @Environment(LibraryStore.self) private var library
    @Environment(\.textScale) private var scale
    @State private var newDomain = ""
    @State private var addError: String?
    @State private var anchor: UUID?
    @State private var pasted = ""
    @State private var confirmRestore = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            titleRow
            HStack(alignment: .top, spacing: 24) {
                VStack(alignment: .leading, spacing: 0) {
                    AddBar(placeholder: "example.com", buttonLabel: "Add website", text: $newDomain, add: addWebsite)
                        .onChange(of: newDomain) { addError = nil }
                    if let addError {
                        Text(addError).appFont(.secondary).foregroundStyle(.red).padding(.top, 6)
                    }
                    headerRow.padding(.top, 10)
                    list
                }
                pastePanel
            }
        }
        .padding(.horizontal, 28)
        .padding(.vertical, 20)
        .confirmationDialog("Restore the default websites?", isPresented: $confirmRestore, titleVisibility: .visible) {
            Button("Restore", role: .destructive) { library.restoreDefaultWebsites() }
        }
    }

    private var titleRow: some View {
        HStack(spacing: 16) {
            Text("Websites").appFont(.pageTitle).accessibilityAddTraits(.isHeader)
            Spacer()
            Text("\(library.websites.count(where: \.isEnabled)) of \(library.websites.count) enabled")
                .foregroundStyle(.secondary)
                .monospacedDigit()
            Button("Restore defaults") { confirmRestore = true }
        }
    }

    private var headerRow: some View {
        // SwiftUI sets each source in turn: the first call switches every row in one save, the rest change nothing.
        let ids = Set(library.websites.map(\.id))
        let bindings = library.websites.map { website in
            Binding(get: { website.isEnabled }, set: { library.setWebsitesEnabled(ids, to: $0) })
        }
        return HStack(spacing: 0) {
            Toggle(sources: bindings, isOn: \.self) { Text("All websites") }
                .toggleStyle(.checkbox)
                .labelsHidden()
                .accessibilityLabel("Switch all websites on or off")
                .frame(width: 44 * scale)
            Text("Website")
                .appFont(.secondary)
                .fontWeight(.semibold)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(height: 36 * scale)
        .overlay(alignment: .bottom) { Divider() }
    }

    private var list: some View {
        let ids = library.websites.map(\.id)
        return ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(library.websites) { website in
                    HStack(spacing: 0) {
                        Toggle(isOn: Binding(
                            get: { website.isEnabled },
                            set: { newValue in
                                // Shift as it was on the click that toggled this box.
                                let range = NSApp.currentEvent?.modifierFlags.contains(.shift) == true
                                    ? ServerList.rangeIDs(visible: ids, anchor: anchor, clicked: website.id)
                                    : [website.id]
                                library.setWebsitesEnabled(Set(range), to: newValue)
                                anchor = website.id
                            }
                        )) { Text(website.domain) }
                            .toggleStyle(.checkbox)
                            .labelsHidden()
                            .accessibilityLabel(website.domain)
                            .frame(width: 44 * scale)
                        HStack(spacing: 12) {
                            Avatar(name: String(website.domain.prefix(1)), colorHex: nil, size: 28)
                            Text(website.domain).lineLimit(1).truncationMode(.middle)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        Button { library.removeWebsite(website.id) } label: { Image(systemName: "xmark") }
                            .buttonStyle(.borderless)
                            .accessibilityLabel("Remove \(website.domain)")
                            .frame(width: 40 * scale)
                    }
                    .frame(height: 48 * scale)
                    .overlay(alignment: .bottom) { Divider() }
                }
            }
        }
    }

    private var pastePanel: some View {
        let ready = Website.parseList(pasted, existing: library.websites)
        return VStack(alignment: .leading, spacing: 10) {
            Text("Paste a list").appFont(.headline).accessibilityAddTraits(.isHeader)
            Text("One website per line").foregroundStyle(.secondary)
            TextEditor(text: $pasted)
                .font(.system(size: 13 * scale, design: .monospaced))
                .scrollContentBackground(.hidden)
                .padding(6)
                .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
                .overlay { RoundedRectangle(cornerRadius: 8).strokeBorder(Color(nsColor: .separatorColor), lineWidth: 1) }
                .frame(height: 160 * scale)
                .accessibilityLabel("Websites to add")
            Button {
                library.addWebsites(ready)
                pasted = ""
            } label: {
                Text("Add all").frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(ready.isEmpty)
            Text("\(ready.count) \(ready.count == 1 ? "website" : "websites") ready. Ones already in the list are skipped.")
                .appFont(.secondary)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .frame(width: 320 * scale)
        .background(Palette.raised, in: RoundedRectangle(cornerRadius: 12))
    }

    private func addWebsite() {
        switch library.addWebsite(newDomain) {
        case .failure(let error): addError = error.message
        case .success: newDomain = ""
        }
    }
}
