#!/usr/bin/env python3
"""Make the test programs msx_probe runs: nobody's software but ours.

    python DevTools/cores/msx_test_media.py <folder> [<C-BIOS Machines folder> <system folder>]

Z80 code that shows on an MSX's screen, for ever, what the machine reads, through the BIOS calls
C-BIOS has:

  read1.mx1, read2.mx2   K: the eleven keyboard rows, in hex; J: each port's stick (0-8) and its two
                         triggers; S: the letter of the cartridge in MSX slots 1, 2 and 3 (.. none)
  quiet.mx1              gives the machine back at once; its letter is Q
  tape.mx1, tape.cas     reads two blocks of the cassette through the BIOS: T: what they say
  diskA.dsk, diskB.dsk   blank 720K disks whose first bytes say which they are; pair.m3u, both

With the two folders it also lays out a system folder: C-BIOS as it is, C-BIOS's MSX1 BIOS again
under the name MSX.rom (so the game takes it for a real one and starts disks and tapes), and
PHILIPSDISK.rom, which is NOT a disk ROM: it reads drive A's first sector for ever and shows its
first 16 bytes, D:, with the controller's status. Nothing a manufacturer wrote is used, and what a
real BASIC or Disk BASIC does is not tried.
"""
import shutil
import struct
import sys
from pathlib import Path

RDSLT, CHPUT, INITXT, POSIT = 0x000C, 0x00A2, 0x006C, 0x00C6
GTSTCK, GTTRIG, SNSMAT, TAPION, TAPIN = 0x00D5, 0x00D8, 0x0141, 0x00E1, 0x00E4
LINL40 = 0xF3AE
COUNT = 0xE000
BUFFER = 0xE100


class Asm:
    """Bytes with labels: a number is a byte, a pair an opcode and the 16-bit address or label after it."""

    def __init__(self, letter):
        self.code = bytearray(b"AB" + bytes(14) + letter.encode() + bytes(15))
        self.labels, self.fixes = {}, []
        self.fixes.append((2, "init", False))

    def label(self, name):
        self.labels[name] = 0x4000 + len(self.code)

    def __call__(self, *items):
        for item in items:
            if isinstance(item, tuple):
                op, target = item
                self.code.append(op)
                if isinstance(target, str):
                    self.fixes.append((len(self.code), target, op in (0x10, 0x18, 0x20, 0x28, 0x30, 0x38)))
                    self.code.extend(bytes(1 if self.fixes[-1][2] else 2))
                else:
                    self.code.extend(struct.pack("<H", target))
            else:
                self.code.append(item)

    def at(self, column, row):
        self((0x21, column << 8 | row), (0xCD, POSIT))

    def say(self, text):
        """CALL print, then the text and a 0 after the call."""
        self((0xCD, "print"), *text.encode(), 0)

    def finish(self):
        self.label("print")          # POP HL; loop: LD A,(HL); INC HL; OR A; JR Z,out; CALL CHPUT; JR loop; out: JP (HL)
        self(0xE1)
        self.label("p1")
        self(0x7E, 0x23, 0xB7, (0x28, "p2"), (0xCD, CHPUT), (0x18, "p1"))
        self.label("p2")
        self(0xE9)
        self.label("hex")            # A in two digits
        self(0xF5, 0x0F, 0x0F, 0x0F, 0x0F, (0xCD, "digit"), 0xF1)
        self.label("digit")
        self(0xE6, 0x0F, 0xFE, 10, (0x38, "d1"), 0xC6, 7)
        self.label("d1")
        self(0xC6, 0x30, (0xC3, CHPUT))
        self.label("chars")          # B characters from (HL), a dot for what is not one
        self(0x7E, 0x23, 0xE5, 0xC5, 0xFE, 0x20, (0x38, "c1"), 0xFE, 0x7F, (0x38, "c2"))
        self.label("c1")
        self(0x3E, 0x2E)
        self.label("c2")
        self((0xCD, CHPUT), 0xC1, 0xE1, (0x10, "chars"), 0xC9)
        for at, name, short in self.fixes:
            if short:
                step = self.labels[name] - (0x4000 + at + 1)
                assert -128 <= step < 128, name
                self.code[at] = step & 255
            else:
                self.code[at:at + 2] = struct.pack("<H", self.labels[name])
        assert len(self.code) <= 0x4000
        return bytes(self.code).ljust(0x4000, b"\xff")


def begin(letter, title):
    a = Asm(letter)
    a.label("init")
    a(0x3E, 40, (0x32, LINL40), (0xCD, INITXT), 0xFB)
    a.at(2, 2)
    a.say(title)
    return a


def slots(a, row):
    """The letter at 4010h in slots 1, 2 and 3."""
    a.at(2, row)
    a.say("S:")
    for slot in (1, 2, 3):
        a(0x3E, slot, (0x21, 0x4010), (0xCD, RDSLT), 0xFB, 0xFE, 0xFF, (0x20, "s%d" % slot), 0x3E, 0x2E)
        a.label("s%d" % slot)
        a((0x32, COUNT + 8 + slot), (0x21, COUNT + 8 + slot), 0x06, 1, (0xCD, "chars"))


def reader(letter, title):
    a = begin(letter, title)
    slots(a, 9)
    a.label("loop")
    a(0x76)
    a.at(2, 5)
    a.say("K:")
    a(0xAF)
    a.label("row")
    a(0xF5, (0xCD, SNSMAT), (0xCD, "hex"), 0xF1, 0x3C, 0xFE, 11, (0x20, "row"))
    a.at(2, 7)
    a.say("J:")
    for port in (1, 2):
        a(0x3E, port, (0xCD, GTSTCK), (0xCD, "digit"))
        for trigger in (port, port + 2):
            a(0x3E, trigger, (0xCD, GTTRIG), 0xE6, 1, (0xCD, "digit"))
        a.say(" ")
    a((0xC3, "loop"))
    return a.finish()


def quiet():
    a = Asm("Q")
    a.label("init")
    a(0xC9)
    return a.finish()


def tape_reader():
    a = begin("T", "TAPE")
    for block in (0, 1):
        a((0xCD, TAPION), 0x9F, (0x32, BUFFER + 32), 0x06, 16, (0x21, BUFFER))
        a.label("t%d" % block)
        a(0xC5, 0xE5, (0xCD, TAPIN), 0xE1, 0xC1, 0x77, 0x23, (0x10, "t%d" % block), 0xFB)
        a.at(2, 5 + 2 * block)
        a.say("T:")
        a((0x21, BUFFER), 0x06, 16, (0xCD, "chars"))
    a.label("end")
    a(0x76, (0x18, "end"))
    return a.finish()


def disk_reader():
    """A Philips-type drive's WD2793: its registers at 7FF8-7FFB, side, drive and motor at 7FFC and
    7FFD, the two lines it raises (low) at 7FFF."""
    a = begin("D", "DRIVE A")
    slots(a, 9)
    a.label("loop")

    def put(address, value):
        a(0x3E, value, (0x32, address))

    put(0x7FFD, 0x80)
    put(0x7FFC, 0)
    put(0x7FF8, 0x00)                                        # to track 0
    a((0x01, 0xFFFF))
    a.label("seek")
    a((0x3A, 0x7FFF), 0xE6, 0x40, (0x28, "sought"), 0x0B, 0x78, 0xB1, (0x20, "seek"))
    a.label("sought")
    a((0x3A, 0x7FF8))
    a((0x21, BUFFER), (0x11, BUFFER + 1), (0x01, 31), 0x36, 0x2D, 0xED, 0xB0)
    put(0x7FFA, 1)
    a((0x21, BUFFER), (0x01, 0xFFFF), 0xF3)
    put(0x7FF8, 0x80)                                        # read a sector
    a.label("wait")
    a((0x3A, 0x7FFF), 0x07, (0x30, "byte"), 0x07, (0x30, "done"), 0x0B, 0x78, 0xB1, (0x20, "wait"), (0x18, "done"))
    a.label("byte")
    a((0x3A, 0x7FFB), 0x77, 0x23, (0x18, "wait"))
    a.label("done")
    a((0x3A, 0x7FF8), (0x32, COUNT), 0xFB)
    a.at(2, 5)
    a.say("D:")
    a((0x21, BUFFER), 0x06, 16, (0xCD, "chars"))
    a.say(" ")
    a((0x3A, COUNT), (0xCD, "hex"), 0x06, 10)
    a.label("rest")
    a(0x76, (0x10, "rest"), (0xC3, "loop"))
    return a.finish()


def disk(name):
    data = bytearray(737280)
    data[0:11] = b"\xeb\xfe\x90" + b"DISK-%s  " % name.encode()
    data[11:14] = b"\x00\x02\x02"
    data[0x15], data[0x18], data[0x1A], data[512] = 0xF9, 9, 2, 0xF9
    return bytes(data)


HEADER = bytes.fromhex("1fa6debacc137d74")


def main():
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    (out / "read1.mx1").write_bytes(reader("A", "READER A"))
    (out / "read2.mx2").write_bytes(reader("B", "READER B"))
    (out / "quiet.mx1").write_bytes(quiet())
    (out / "tape.mx1").write_bytes(tape_reader())
    (out / "tape.cas").write_bytes(HEADER + b"THE-FIRST-BLOCK." + HEADER + b"THE-SECOND-ONE.." + bytes(16))
    for name in "AB":
        (out / ("disk%s.dsk" % name)).write_bytes(disk(name))
    (out / "pair.m3u").write_text("diskB.dsk\ndiskA.dsk\n")
    if len(sys.argv) > 3:
        cbios, system = Path(sys.argv[2]), Path(sys.argv[3])
        for machine in ("MSX - C-BIOS", "MSX2 - C-BIOS"):
            shutil.copytree(cbios / machine, system / "Machines" / machine, dirs_exist_ok=True)
        shared = system / "Machines" / "Shared Roms"
        shared.mkdir(parents=True, exist_ok=True)
        shutil.copy(cbios / "MSX - C-BIOS" / "cbios_main_msx1.rom", shared / "MSX.rom")
        (shared / "PHILIPSDISK.rom").write_bytes(disk_reader())
    print("made %s" % out)


main()
