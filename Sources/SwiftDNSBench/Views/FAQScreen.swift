import SwiftUI

private struct Question: Identifiable {
    let question: String
    let answer: Answer
    var id: String { question }

    enum Answer {
        case text(String)
        /// Bold term and text rows, then a closing sentence.
        case terms([(term: String, text: String)], closing: String)
    }

    static let all = [
        Question(question: "What is DNS?", answer: .text(
            "DNS turns a website name like apple.com into the address your Mac connects to. Every new website you open starts with a DNS lookup, so a slow DNS server makes pages slower to start."
        )),
        Question(question: "What does the DNS Benchmark measure?", answer: .text(
            "It asks each server to look up your websites and times every answer. Servers rank by a score: their average answer time, with failed or timed-out lookups counted at the timeout. More rounds give steadier results."
        )),
        Question(question: "What does the Website Response Test measure?", answer: .text(
            "Big websites run copies of themselves around the world, and the DNS answer decides which copy you reach. The test looks up each website on every server, then times a connection to each address it got back. A server that sends you to nearer copies makes websites respond faster, even if its own answers are a little slower."
        )),
        Question(question: "What are UDP, DoT and DoH?", answer: .terms([
            ("UDP", "is classic DNS: fast and supported everywhere, but not encrypted, so your network and internet provider can see and change your lookups."),
            ("DoT", "(DNS over TLS) sends the same lookups through an encrypted connection on port 853. Some networks block that port."),
            ("DoH", "(DNS over HTTPS) sends lookups as ordinary encrypted web traffic on port 443, which is hard to block."),
        ], closing: "Encryption adds a little time to the first lookup; after that the difference is usually small.")),
        Question(question: "Why do results change between runs?", answer: .text(
            "Server load, your network and caching all vary from minute to minute. Run 3 or more rounds, and compare tests from the same network."
        )),
        Question(question: "How do I switch my Mac's DNS?", answer: .text(
            "Open System Settings, choose Network, select your connection, click Details, then DNS. Add the server's address and drag it to the top. DoT and DoH need a configuration profile or an app that supports encrypted DNS."
        )),
        Question(question: "Does SwiftDNS Bench send my data anywhere?", answer: .text(
            "No. Tests contact only the DNS servers and websites in your lists, and results stay on your Mac."
        )),
    ]
}

struct FAQScreen: View {
    @Environment(\.textScale) private var scale
    @State private var open: Set<String> = [Question.all[0].id]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text("FAQ").appFont(.pageTitle).accessibilityAddTraits(.isHeader).padding(.bottom, 12)
                ForEach(Question.all) { item in
                    let isOpen = open.contains(item.id)
                    Button {
                        if isOpen { open.remove(item.id) } else { open.insert(item.id) }
                    } label: {
                        HStack {
                            Text(item.question).appFont(.headline)
                            Spacer(minLength: 12)
                            Image(systemName: isOpen ? "chevron.down" : "chevron.right").foregroundStyle(.secondary).accessibilityHidden(true)
                        }
                        .padding(.vertical, 14)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityValue(isOpen ? "Expanded" : "Collapsed")
                    if isOpen {
                        answer(item.answer).padding(.bottom, 16)
                    }
                    Divider()
                }
            }
            .frame(maxWidth: 760 * scale, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 28)
            .padding(.top, 20)
            .padding(.bottom, 28)
        }
    }

    @ViewBuilder private func answer(_ answer: Question.Answer) -> some View {
        switch answer {
        case .text(let text):
            Text(text).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
        case .terms(let terms, let closing):
            VStack(alignment: .leading, spacing: 10) {
                ForEach(terms, id: \.term) { item in
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text("\u{2022}")
                        Text("**\(item.term)** \(item.text)")
                    }
                }
                Text(closing)
            }
            .textSelection(.enabled)
            .fixedSize(horizontal: false, vertical: true)
        }
    }
}
