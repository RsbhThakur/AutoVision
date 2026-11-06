#!/usr/bin/env python3
"""
==============================================================================
AutoVision-RISC-V: Binary UART Telemetry Protocol Codec
Module: telemetry_codec.py
Work Package: [WP-18][FW] Serial Framing & Telemetry Codec
Target FPGA: AMD Xilinx Artix-7 XC7A100T-1CSG324C
Academic Standard: IIT Guwahati Advanced Computer Architecture (10/10 Target)

Description:
Encapsulates binary packet serialization, framing, and checksum verification
between the Host PC streaming bridge and the AutoVision-RISC-V SoC:
  Packet Structure (15 Bytes):
    Byte 0:  Header 0 (0xAA)
    Byte 1:  Header 1 (0x55)
    Byte 2:  Sequence LSB
    Byte 3:  Sequence MSB
    Byte 4:  Sign ID (0:None, 1:STOP, 2:YIELD, 3:SPEED_50, 4:PEDESTRIAN)
    Byte 5:  Confidence LSB
    Byte 6:  Confidence MSB
    Byte 7:  Current Speed (km/h)
    Byte 8:  Speed Limit (km/h)
    Byte 9:  AEB Hardware Trip (0:Inactive, 1:Emergency Braking Active)
    Byte 10: Bounding Box Xmin (0..159)
    Byte 11: Bounding Box Ymin (0..119)
    Byte 12: Bounding Box Xmax (0..159)
    Byte 13: Bounding Box Ymax (0..119)
    Byte 14: Checksum (XOR summation of Bytes 0..13)
==============================================================================
"""

import struct

HEADER_0 = 0xAA
HEADER_1 = 0x55
PACKET_LEN = 15

SIGN_NAMES = {
    0: "CLEAR / NONE",
    1: "STOP SIGN (OCTAGON)",
    2: "YIELD SIGN (TRIANGLE)",
    3: "SPEED LIMIT 50",
    4: "PEDESTRIAN HAZARD"
}

class TelemetryPacket:
    def __init__(self, sequence=0, sign_id=0, confidence=0, speed=60, limit=60,
                 aeb_active=0, xmin=0, ymin=0, xmax=0, ymax=0):
        self.sequence = sequence
        self.sign_id = sign_id
        self.confidence = confidence
        self.speed = speed
        self.limit = limit
        self.aeb_active = aeb_active
        self.xmin = xmin
        self.ymin = ymin
        self.xmax = xmax
        self.ymax = ymax

    @property
    def sign_name(self):
        return SIGN_NAMES.get(self.sign_id, f"UNKNOWN ({self.sign_id})")

    def encode(self) -> bytes:
        """Serializes telemetry into 15-byte framed payload with XOR checksum."""
        raw = bytearray(PACKET_LEN)
        raw[0] = HEADER_0
        raw[1] = HEADER_1
        raw[2] = self.sequence & 0xFF
        raw[3] = (self.sequence >> 8) & 0xFF
        raw[4] = self.sign_id & 0xFF
        raw[5] = self.confidence & 0xFF
        raw[6] = (self.confidence >> 8) & 0xFF
        raw[7] = self.speed & 0xFF
        raw[8] = self.limit & 0xFF
        raw[9] = 1 if self.aeb_active else 0
        raw[10] = self.xmin & 0xFF
        raw[11] = self.ymin & 0xFF
        raw[12] = self.xmax & 0xFF
        raw[13] = self.ymax & 0xFF

        chk = 0
        for i in range(14):
            chk ^= raw[i]
        raw[14] = chk
        return bytes(raw)

    @classmethod
    def decode(cls, raw: bytes):
        """Deserializes 15-byte framed payload. Returns TelemetryPacket or None."""
        if len(raw) != PACKET_LEN:
            return None
        if raw[0] != HEADER_0 or raw[1] != HEADER_1:
            return None

        # Verify checksum
        chk = 0
        for i in range(14):
            chk ^= raw[i]
        if chk != raw[14]:
            return None

        seq = raw[2] | (raw[3] << 8)
        sign_id = raw[4]
        conf = raw[5] | (raw[6] << 8)
        speed = raw[7]
        limit = raw[8]
        aeb = raw[9]
        xmin, ymin, xmax, ymax = raw[10], raw[11], raw[12], raw[13]

        return cls(seq, sign_id, conf, speed, limit, aeb, xmin, ymin, xmax, ymax)

    def __repr__(self):
        return (f"<TelemetryPacket seq={self.sequence} sign='{self.sign_name}' "
                f"conf={self.confidence} speed={self.speed}km/h limit={self.limit}km/h "
                f"aeb={bool(self.aeb_active)} bbox=[{self.xmin},{self.ymin},{self.xmax},{self.ymax}]>")

class StreamDecoder:
    """Ring-buffer stream parser extracting valid 15-byte packets from continuous byte stream."""
    def __init__(self):
        self.buffer = bytearray()

    def feed(self, chunk: bytes):
        """Feeds new received bytes and yields any completed valid TelemetryPackets."""
        self.buffer.extend(chunk)
        if len(self.buffer) > 256:
            self.buffer = self.buffer[-60:]
        packets = []

        while len(self.buffer) >= PACKET_LEN:
            # Search for sync header
            idx = 0
            found = False
            while idx <= len(self.buffer) - PACKET_LEN:
                if self.buffer[idx] == HEADER_0 and self.buffer[idx+1] == HEADER_1:
                    found = True
                    break
                idx += 1

            if not found:
                # Keep last byte in case it is HEADER_0
                if len(self.buffer) > 0 and self.buffer[-1] == HEADER_0:
                    self.buffer = self.buffer[-1:]
                else:
                    self.buffer.clear()
                break

            # Discard bytes prior to sync header
            if idx > 0:
                del self.buffer[:idx]

            candidate = bytes(self.buffer[:PACKET_LEN])
            pkt = TelemetryPacket.decode(candidate)
            if pkt:
                packets.append(pkt)
                del self.buffer[:PACKET_LEN]
            else:
                # Invalid checksum, advance 1 byte
                del self.buffer[:1]

        return packets

if __name__ == '__main__':
    print("Testing TelemetryPacket codec...")
    p1 = TelemetryPacket(1234, 1, 980, 0, 60, 1, 40, 20, 120, 100)
    b = p1.encode()
    assert len(b) == 15
    p2 = TelemetryPacket.decode(b)
    assert p2 is not None
    assert p2.sequence == 1234
    assert p2.sign_id == 1
    assert p2.aeb_active == 1
    print(f"Decoded: {p2}")
    print("All codec unit checks passed successfully!")
