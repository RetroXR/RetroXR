#!/usr/bin/env python3
"""Make the test programs atari_computer_probe runs: nobody's software but ours.

    python DevTools/cores/atari_test_media.py <folder>

For the 800XL one 6502 program, wrapped as each medium the core takes: test.xex, disk1.atr and
disk2.atr (they boot, and say which they are), tape.cas (a boot tape) and test.car (an 8K
cartridge). It shows, in hex and for ever, what the machine reads: CONSOL (the console keys),
the two joysticks and their buttons, two paddles and theirs, HELP and the last key's code.

For the ST tos.img, which is NOT an operating system: 68000 code in a ROM of TOS's shape, so that
hatari starts at all. It shows the MFP's GPIP (its top bit is the monitor's: 0 the SM124), the
first 16 bytes of drive A's first sector, read again and again, and every byte the keyboard's
processor sends (keys, the mouse's F8 and the joysticks' FE and FF packets; J hands port 0 from the mouse to its
stick). st1.st and st2.st are
blank 360K disks whose first bytes say which they are.
"""
import struct
import sys
from pathlib import Path

# ── the 800XL ────────────────────────────────────────────────────────────────

SHOWN = [("CONSOL", 0xD01F), ("STICK0", 0x278), ("STICK1", 0x279), ("STRIG0", 0x284), ("STRIG1", 0x285),
         ("PADDL0", 0x270), ("PADDL1", 0x271), ("PTRIG0", 0x27C), ("PTRIG1", 0x27D), ("HELPFG", 0x2DC), ("CH", 0x2FC)]


def screen(text):
    """Characters as ANTIC's screen codes."""
    return bytes((ord(c) - 32) & 0xFF if ord(c) < 96 else ord(c) for c in text)


def program(org, title):
    """The 6502 program at `org`, titled `title`; it never returns."""
    lines = [screen(title.ljust(40))]
    for i in range(0, len(SHOWN), 3):
        lines.append(screen("".join("  %-6s ==  " % n for n, _ in SHOWN[i:i + 3]).ljust(40)))
    text = b"".join(lines)
    assert len(text) <= 256
    code = bytearray()

    def build(text_at, hex_at):
        code.clear()
        # The text, once: LDY #0; loop: LDA text,Y; STA ($58),Y; INY; CPY #len; BNE loop
        code.extend([0xA0, 0, 0xB9, text_at & 255, text_at >> 8, 0x91, 0x58, 0xC8, 0xC0, len(text) & 255, 0xD0, 0xF6])
        top = org + len(code)
        for i, (_, address) in enumerate(SHOWN):
            column = 40 * (1 + i // 3) + 13 * (i % 3) + 9
            code.extend([0xAD, address & 255, address >> 8, 0x48, 0x4A, 0x4A, 0x4A, 0x4A, 0xAA, 0xBD, hex_at & 255, hex_at >> 8,
                         0xA0, column, 0x91, 0x58, 0x68, 0x29, 0x0F, 0xAA, 0xBD, hex_at & 255, hex_at >> 8, 0xC8, 0x91, 0x58])
        code.extend([0x4C, top & 255, top >> 8])

    build(0, 0)
    text_at = org + len(code)
    build(text_at, text_at + len(text))
    return bytes(code) + text + screen("0123456789ABCDEF")


def xex(title):
    body = program(0x2000, title)
    return struct.pack("<HHH", 0xFFFF, 0x2000, 0x2000 + len(body) - 1) + body + struct.pack("<HHH", 0x2E0, 0x2E1, 0x2000)


def boot_file(title):
    """What a disk and a tape both boot: six bytes of header, then the code."""
    body = program(0x2006, title)
    records = (len(body) + 6 + 127) // 128
    return (struct.pack("<BBHH", 0, records, 0x2000, 0x2006) + body).ljust(records * 128, b"\0")


def atr(title):
    image = boot_file(title).ljust(720 * 128, b"\0")
    return struct.pack("<HHHB9x", 0x0296, len(image) // 16, 128, 0) + image


def cas(title):
    out = b"FUJI" + struct.pack("<HH", 0, 0) + b"baud" + struct.pack("<HH", 0, 600)
    data = boot_file(title)
    records = [b"\xFC" + data[i:i + 128] for i in range(0, len(data), 128)] + [b"\xFE" + bytes(128)]
    for i, record in enumerate(records):
        whole = b"\x55\x55" + record
        total = 0
        for b in whole:
            total += b
            total = (total & 255) + (total >> 8)
        out += b"data" + struct.pack("<HH", len(whole) + 1, 20000 if i == 0 else 250) + whole + bytes([total])
    return out


def car(title):
    body = program(0xA000, title)
    rom = bytearray(body.ljust(8192, b"\0"))
    rom[0x1F00] = 0x60                                                       # RTS: nothing to set up
    rom[0x1FFA:0x2000] = struct.pack("<HBBH", 0xA000, 0, 0x04, 0xBF00)      # start, present, start it, init
    return b"CART" + struct.pack(">II4x", 1, sum(rom)) + bytes(rom)


# ── the ST ───────────────────────────────────────────────────────────────────

GLYPHS = {
    "0": "3C666E7666663C00", "1": "1838181818187E00", "2": "3C66060C18307E00", "3": "7E0C180C06663C00",
    "4": "0C1C3C6C7E0C0C00", "5": "7E607C0606663C00", "6": "3C607C6666663C00", "7": "7E060C1830303000",
    "8": "3C663C6666663C00", "9": "3C66663E060C3800", "A": "183C66667E666600", "B": "7C667C6666667C00",
    "C": "3C66606060663C00", "D": "786C6666666C7800", "E": "7E607C6060607E00", "F": "7E607C6060606000"}

GPIP, ACIA, ACIA_DATA = 0xFFFFFA01, 0xFFFFFC00, 0xFFFFFC02
SCREEN, BUFFER = 0x10000, 0x20000


class M68k:
    """Just the instructions tos.img uses, with labels."""

    def __init__(self, org):
        self.org, self.code, self.labels, self.fixes = org, bytearray(), {}, []

    def w(self, *words):
        for x in words:
            self.code += struct.pack(">H", x & 0xFFFF)

    def l(self, x):
        self.code += struct.pack(">I", x & 0xFFFFFFFF)

    def label(self, name):
        self.labels[name] = self.org + len(self.code)

    def branch(self, op, name):
        self.w(op, 0)
        self.fixes.append((len(self.code) - 2, name, "rel"))

    def lea(self, a, where):
        self.w(0x41F9 + a * 0x200)
        if isinstance(where, str):
            self.fixes.append((len(self.code), where, "abs"))
            where = 0
        self.l(where)

    def byte_to(self, value, address):
        self.w(0x13FC, value)
        self.l(address)

    def word_to(self, value, address):
        self.w(0x33FC, value)
        self.l(address)

    def done(self):
        for at, name, kind in self.fixes:
            if kind == "rel":
                self.code[at:at + 2] = struct.pack(">h", self.labels[name] - (self.org + at))
            else:
                self.code[at:at + 4] = struct.pack(">I", self.labels[name])
        return bytes(self.code)


BRA, BSR, BNE, BEQ, RTS = 0x6000, 0x6100, 0x6600, 0x6700, 0x4E75


def tos():
    m = M68k(0xFC0000)
    # The header TOS has: bra, version 1.00, reset, the image's place; US, NTSC.
    m.w(0x602E, 0x0100)
    m.l(0xFC0030)
    m.l(0xFC0000)
    m.code = m.code.ljust(0x30, b"\0")
    m.w(0x46FC, 0x2700)                                   # move #$2700,sr
    m.byte_to(0x05, 0xFFFF8001)                           # a megabyte
    m.lea(7, 0x8000)
    m.lea(0, SCREEN)
    m.w(0x303C, 7999, 0x7200)                             # move.w #7999,d0; moveq #0,d1
    m.label("clear")
    m.w(0x20C1)                                           # move.l d1,(a0)+
    m.branch(0x51C8, "clear")
    m.byte_to(SCREEN >> 16, 0xFFFF8201)
    m.byte_to(SCREEN >> 8 & 255, 0xFFFF8203)
    m.word_to(0x0777, 0xFFFF8240)
    m.word_to(0x0000, 0xFFFF8242)
    # d6 bytes a line, d7 bytes from one pair of digits to the next, by the monitor.
    m.w(0x3C3C, 80, 0x3E3C, 4, 0x103C, 2)                 # move.w #80,d6; #4,d7; move.b #2,d0
    m.w(0x0839, 7)
    m.l(GPIP)                                             # btst #7,GPIP
    m.branch(BEQ, "mono")
    m.w(0x3C3C, 160, 0x3E3C, 8, 0x103C, 0)
    m.label("mono")
    m.w(0x13C0)
    m.l(0xFFFF8260)                                       # move.b d0,the resolution
    # The keyboard's processor: the ACIA, then its reset.
    m.byte_to(0x03, ACIA)
    m.byte_to(0x96, ACIA)
    for value in (0x80, 0x01):
        m.label("send%x" % value)
        m.w(0x0839, 1)
        m.l(ACIA)
        m.branch(BEQ, "send%x" % value)
        m.byte_to(value, ACIA_DATA)
    # Drive A, side 0, by the sound chip's port.
    m.byte_to(7, 0xFFFF8800)
    m.byte_to(0xFF, 0xFFFF8802)
    m.byte_to(14, 0xFFFF8800)
    m.byte_to(0x25, 0xFFFF8802)
    m.w(0x4244)                                           # clr.w d4: bytes logged
    m.label("again")
    # GPIP in the first line.
    m.lea(0, SCREEN)
    m.w(0x1039)
    m.l(GPIP)
    m.branch(BSR, "hex")
    # Restore, then sector 1 into the buffer.
    m.word_to(0x80, 0xFFFF8606)
    m.word_to(0x03, 0xFFFF8604)
    m.branch(BSR, "fdc")
    for value, at in ((0, 0xFFFF860D), (0, 0xFFFF860B), (BUFFER >> 16, 0xFFFF8609)):
        m.byte_to(value, at)
    for value, at in ((0x90, 6), (0x190, 6), (0x90, 6), (1, 4), (0x84, 6), (1, 4), (0x80, 6), (0x80, 4)):
        m.word_to(value, 0xFFFF8600 + at)
    m.branch(BSR, "fdc")
    # Its first 16 bytes in the second line.
    m.lea(0, SCREEN)
    m.w(0x3006, 0xE948, 0xD0C0)                           # move.w d6,d0; lsl.w #4,d0; adda.w d0,a0
    m.lea(2, BUFFER)
    m.w(0x760F)                                           # moveq #15,d3
    m.label("sector")
    m.w(0x101A)                                           # move.b (a2)+,d0
    m.branch(BSR, "hex")
    m.branch(0x51CB, "sector")
    m.w(0x3A3C, 60000)                                    # move.w #60000,d5
    m.label("pause")
    m.branch(BSR, "poll")
    m.branch(0x51CD, "pause")
    m.branch(BRA, "again")

    # fdc: wait for the controller, taking the keyboard's bytes.
    m.label("fdc")
    m.branch(BSR, "poll")
    m.w(0x0839, 5)
    m.l(GPIP)
    m.branch(BNE, "fdc")
    m.w(RTS)

    # poll: a byte from the keyboard's processor, if there is one, into the log: 16 a line.
    m.label("poll")
    m.w(0x0839, 0)
    m.l(ACIA)
    m.branch(BNE, "got")
    m.w(RTS)
    m.label("got")
    m.w(0x48E7, 0xF080)                                   # movem.l d0-d3/a0,-(sp)
    m.lea(0, SCREEN)
    m.w(0x3004, 0xE848, 0x5440, 0xC0C6, 0xE988, 0xD1C0)   # row = d4>>4, +2, *d6, *16
    m.w(0x3004, 0x0240, 15, 0xC0C7, 0xD0C0)               # column = d4&15, *d7
    m.w(0x5244, 0x0244, 127)                              # addq.w #1,d4; andi.w #127,d4
    m.w(0x1039)
    m.l(ACIA_DATA)
    # J pressed: port 0's stick, which the processor reports as the mouse until it is told $14.
    m.w(0x0C00, 0x24)                                     # cmpi.b #$24,d0
    m.branch(BNE, "log")
    m.label("full")
    m.w(0x0839, 1)
    m.l(ACIA)
    m.branch(BEQ, "full")
    m.byte_to(0x14, ACIA_DATA)
    m.label("log")
    m.branch(BSR, "hex")
    m.w(0x4CDF, 0x010F)                                   # movem.l (sp)+,d0-d3/a0
    m.w(RTS)

    # hex: d0.b as two digits at a0, which goes on to the next place.
    m.label("hex")
    m.w(0x3200, 0xE849)                                   # move.w d0,d1; lsr.w #4,d1
    m.branch(BSR, "digit")
    m.w(0x5288, 0x3200)                                   # addq.l #1,a0; move.w d0,d1
    m.branch(BSR, "digit")
    m.w(0x5388, 0xD0C7, RTS)                              # subq.l #1,a0; adda.w d7,a0
    m.label("digit")
    m.w(0x2F08)                                           # move.l a0,-(sp)
    m.w(0x0241, 15, 0xE749)                               # andi.w #15,d1; lsl.w #3,d1
    m.lea(1, "glyphs")
    m.w(0xD2C1, 0x7407)                                   # adda.w d1,a1; moveq #7,d2
    m.label("row")
    m.w(0x1099, 0xD0C6)                                   # move.b (a1)+,(a0); adda.w d6,a0
    m.branch(0x51CA, "row")
    m.w(0x205F, RTS)                                      # movea.l (sp)+,a0
    m.label("glyphs")
    m.code += b"".join(bytes.fromhex(GLYPHS[c]) for c in "0123456789ABCDEF")
    return m.done().ljust(192 * 1024, b"\xFF")


def st(mark):
    """A blank single-sided disk, 80 tracks of 9 sectors, its first sector starting with `mark`."""
    boot = bytearray(512)
    boot[0:11] = b"\x60\x1C" + mark.ljust(6, b"\0") + b"\1\2\3"
    boot[11:30] = struct.pack("<HBHBHHBHHHH", 512, 2, 1, 2, 112, 720, 0xF8, 5, 9, 1, 0)[:19]
    return bytes(boot).ljust(720 * 512, b"\0")


def main():
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    for name, data in {"test.xex": xex("PROGRAM"), "disk1.atr": atr("DISK ONE"), "disk2.atr": atr("DISK TWO"), "tape.cas": cas("TAPE"),
                       "test.car": car("CARTRIDGE"), "tos.img": tos(), "st1.st": st(b"\x11" * 6), "st2.st": st(b"\x22" * 6)}.items():
        (out / name).write_bytes(data)
        print("%s: %d bytes" % (out / name, len(data)))


if __name__ == "__main__":
    main()
