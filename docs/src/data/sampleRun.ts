export const AXIS_MAX_MS = 50;

export const sampleRun = [
  { name: "Cloudflare", address: "1.1.1.1", protocol: "UDP", lane: 4, ms: 11.8 },
  { name: "Quad9", address: "9.9.9.9", protocol: "UDP", lane: 5, ms: 14.2 },
  { name: "Google Public DNS", address: "8.8.8.8", protocol: "UDP", lane: 3, ms: 16.9 },
  { name: "Control D", address: "76.76.2.0", protocol: "UDP", lane: 6, ms: 19.4 },
  { name: "AdGuard DNS", address: "94.140.14.14", protocol: "UDP", lane: 2, ms: 24.7 },
  { name: "Cloudflare DoH", address: "cloudflare-dns.com", protocol: "DoH", lane: 7, ms: 27.3 },
  { name: "Current System DNS", address: "192.168.1.1", protocol: "UDP", lane: 1, ms: 38.6 },
  { name: "OpenDNS Home", address: "208.67.222.222", protocol: "UDP", lane: 8, ms: 46.1 },
] as const satisfies readonly {
  name: string;
  address: string;
  protocol: "UDP" | "DoT" | "DoH";
  lane: number;
  ms: number;
}[];
