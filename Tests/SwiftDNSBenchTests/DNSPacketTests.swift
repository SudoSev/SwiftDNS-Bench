import Foundation
import Testing
@testable import SwiftDNSBench

@Suite struct DNSPacketTests {
    @Test func queryHeaderAndName() throws {
        let packet = try #require(DNSPacket.makeQuery(id: 0x1234, name: "www.example.com", type: .a))
        #expect(Array(packet[0..<12]) == [0x12, 0x34, 0x01, 0x00, 0, 1, 0, 0, 0, 0, 0, 1])
        let name = Array("\u{3}www\u{7}example\u{3}com\u{0}".utf8)
        #expect(Array(packet[12..<(12 + name.count)]) == name)
        // QTYPE A, QCLASS IN, then the OPT record (type 41) to the end.
        #expect(Array(packet[(12 + name.count)...].prefix(4)) == [0, 1, 0, 1])
        #expect(Array(packet.suffix(11)) == [0x00, 0x00, 0x29, 0x04, 0xD0, 0, 0, 0, 0, 0, 0])
    }

    @Test func trailingDotAccepted() {
        #expect(DNSPacket.makeQuery(id: 1, name: "example.com.", type: .a) == DNSPacket.makeQuery(id: 1, name: "example.com", type: .a))
    }

    @Test func invalidNamesRejected() {
        #expect(DNSPacket.makeQuery(id: 1, name: "", type: .a) == nil)
        #expect(DNSPacket.makeQuery(id: 1, name: String(repeating: "a", count: 64) + ".com", type: .a) == nil)
        #expect(DNSPacket.makeQuery(id: 1, name: String(repeating: "abcdefgh.", count: 28) + "com", type: .a) == nil) // 255 bytes
    }

    @Test func parseHeaderReadsFlags() throws {
        let bytes: [UInt8] = [0xAB, 0xCD, 0x81, 0x83, 0, 1, 0, 0, 0, 0, 0, 0]
        let header = try #require(DNSPacket.parseHeader(Data(bytes)))
        #expect(header.id == 0xABCD)
        #expect(header.isResponse)
        #expect(header.rcode == 3)
    }

    @Test func parseResponseFollowsCompressionPointer() throws {
        var bytes: [UInt8] = [0x00, 0x01, 0x81, 0x80, 0, 1, 0, 1, 0, 0, 0, 0]
        bytes += Array("\u{7}example\u{3}com\u{0}".utf8)
        bytes += [0, 1, 0, 1]
        bytes += [0xC0, 12, 0, 1, 0, 1, 0, 0, 0, 60, 0, 4, 93, 184, 216, 34]
        let response = try #require(DNSPacket.parseResponse(bytes))
        #expect(response.answers.count == 1)
        #expect(response.answers[0].name == "example.com")
        #expect(response.answers[0].value == .address("93.184.216.34"))
    }

    @Test func probeStatusFromRcode() {
        #expect(ProbeStatus(rcode: 0) == .ok)
        #expect(ProbeStatus(rcode: 3) == .nxdomain)
        #expect(ProbeStatus(rcode: 2) == .serverError)
    }
}
