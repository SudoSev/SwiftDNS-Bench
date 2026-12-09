# SwiftDNS Bench

A free, open-source macOS app that benchmarks DNS servers and shows which one gets you to websites fastest.

![DNS Benchmark results](docs/screenshots/benchmark-results.png)

## Features

### Two tests
- **DNS Benchmark** asks every server you switch on to look up your websites, over 1, 3, 5 or 10 rounds. Servers
  rank by their average answer time, with failed or timed-out lookups counted at the timeout.
- **Website Response Test** looks up each website on every server, then times a connection to the addresses that
  came back. Big websites run copies around the world, and the DNS answer decides which copy you reach, so a
  server that sends you to nearer copies makes websites respond faster.

### Results
- A leaderboard with average, median, 95th percentile and the share of lookups answered.
- Charts, a per-website heatmap, and a side-by-side comparison of any two servers.
- One click copies the winner's address. One click exports every number from the run as a CSV file.
- History keeps your last 30 runs.

### Libraries
- About 60 well-known DNS servers over plain DNS (UDP), DNS over TLS (DoT) and DNS over HTTPS (DoH), plus your
  Mac's current DNS server and any server you add by IP address.
- Each server shows its average speed across your saved tests. The home screen shows the best server so far and
  your last five runs.
- 100 popular websites to test with. Add your own, or paste a whole list.

### Comfort
- Five text sizes, light and dark appearance, and VoiceOver labels throughout.
- A built-in FAQ that explains DNS, what each test measures, and what DoT and DoH are.

## Screenshots

| | |
|---|---|
| ![DNS Servers](docs/screenshots/servers.png) | ![Website Response Test results](docs/screenshots/website-results.png) |
| ![History](docs/screenshots/history.png) | ![FAQ](docs/screenshots/faq.png) |

## Privacy

SwiftDNS Bench has no accounts, analytics or tracking. Tests contact only the DNS servers and websites in your
lists, and results stay on your Mac in `~/Library/Application Support/SwiftDNS Bench`.

## Requirements

macOS 14 Sonoma or later, on Apple silicon or Intel.

## Build from source

You need the Xcode Command Line Tools (`xcode-select --install`).

```bash
git clone https://github.com/SudoSev/SwiftDNS-Bench.git
cd SwiftDNS-Bench
scripts/build_app.sh
open "build/SwiftDNS Bench.app"
```

`scripts/build_app.sh` builds a universal app (Apple silicon and Intel). `ARCHS=arm64 scripts/build_app.sh` builds
for Apple silicon only, which is faster. Run the tests with `swift test`.

## License

SwiftDNS Bench is released under the GNU General Public License v3.0. See [LICENSE](LICENSE).

It includes code adapted from [DNS Pulse](https://github.com/zivkogodzirov/DNSPulse) by zivkogodzirov, used under
the MIT License. See [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
