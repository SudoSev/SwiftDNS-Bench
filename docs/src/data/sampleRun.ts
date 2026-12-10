// The app fills a bar at 3x the fastest score.
export const BAR_SCALE_MS = 78.6;

export const sampleRun = [
  { name: "Google DoT", initials: "G", color: "#4285F4", address: "dns.google", protocol: "DoT", score: 26.2, median: 22.8, p95: 52.5, answered: 100 },
  { name: "OpenDNS DoT", initials: "O", color: "#00A3E0", address: "dns.opendns.com", protocol: "DoT", score: 26.3, median: 20.8, p95: 55.1, answered: 100 },
  { name: "Cloudflare DoT", initials: "C", color: "#F38020", address: "one.one.one.one", protocol: "DoT", score: 26.9, median: 23.2, p95: 53.9, answered: 100 },
  { name: "AdGuard DoT", initials: "A", color: "#68BC71", address: "dns.adgu…d-dns.com", protocol: "DoT", score: 29.5, median: 22.9, p95: 56.1, answered: 100 },
  { name: "Level3 / Lumen", initials: "L3", color: "#0072CE", address: "4.2.2.1", protocol: "UDP", score: 30.3, median: 27.1, p95: 50.0, answered: 100 },
  { name: "AdGuard DoH", initials: "A", color: "#68BC71", address: "dns.adgu…d-dns.com", protocol: "DoH", score: 30.6, median: 25.8, p95: 59.9, answered: 100 },
  { name: "OpenDNS DoH", initials: "O", color: "#00A3E0", address: "doh.opendns.com", protocol: "DoH", score: 30.8, median: 25.7, p95: 66.3, answered: 100 },
  { name: "Google Secondary", initials: "G", color: "#4285F4", address: "8.8.4.4", protocol: "UDP", score: 30.9, median: 29.1, p95: 48.0, answered: 100 },
] as const satisfies readonly {
  name: string;
  initials: string;
  color: `#${string}`;
  address: string;
  protocol: "UDP" | "DoT" | "DoH";
  score: number;
  median: number;
  p95: number;
  answered: number;
}[];
