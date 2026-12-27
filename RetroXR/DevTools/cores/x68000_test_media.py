#!/usr/bin/env python3
"""Make the disks x68000_probe runs: nobody's software but ours.

    python DevTools/cores/x68000_test_media.py <folder>

a.xdf, b.xdf   a 2HD disk whose boot sector prints which disk it is, then echoes what is typed. Three keys do
               something else: 1 reads and prints the name off the disk in drive 1 ("none" without one),
               2 shows the mouse's pointer, 3 prints JOY STICK 1's eight bits.
"""
import struct
import sys
from pathlib import Path

AT = 0x2000          # where the IPL puts a boot sector
NAME = 0x10          # the disk's name in it
BUFFER = 0x4000


class Code:
    """68000 words with labels; every branch and pc-relative address is 16 bits."""

    def __init__(self, at):
        self.at, self.out, self.labels, self.fixes = at, b"", {}, []

    def w(self, *words):
        self.out += b"".join(struct.pack(">H", x) for x in words)
        return self

    def label(self, name):
        self.labels[name] = self.at + len(self.out)
        return self

    def to(self, op, name):
        self.w(op)
        self.fixes.append((len(self.out), name))
        return self.w(0)

    def iocs(self, number):
        return self.w(0x7000 | number, 0x4E4F)       # moveq #n,d0 / trap #15

    def text(self, name, s):
        self.label(name)
        self.out += s + bytes(2 - len(s) % 2)
        return self

    def done(self):
        b = bytearray(self.out)
        for at, name in self.fixes:
            struct.pack_into(">h", b, at, self.labels[name] - (self.at + at))
        return bytes(b)


def boot(name):
    c = Code(AT + 0x40)
    c.w(0x43F9, 0, AT + NAME).iocs(0x21)             # lea name,a1 / _B_PRINT
    c.to(0x43FA, "ready").iocs(0x21)
    c.label("loop").iocs(0x00)                       # _B_KEYINP
    c.w(0x7200, 0x1200).to(0x6700, "loop")           # moveq #0,d1 / move.b d0,d1 / beq
    for key, to in ((b"1", "read"), (b"2", "mouse"), (b"3", "stick")):
        c.w(0x0C01, key[0]).to(0x6700, to)           # cmpi.b #key,d1 / beq
    c.iocs(0x20).to(0x6000, "loop")                  # _B_PUTC
    c.label("read").w(0x4239, 0, BUFFER + NAME)      # clr.b
    c.w(0x323C, 0x9170, 0x243C, 0x0300, 0x0001, 0x263C, 0, 1024)
    c.w(0x43F9, 0, BUFFER).iocs(0x46)                # _B_READ: drive 1, 2HD, track 0, sector 1
    c.to(0x43FA, "drive1").iocs(0x21)
    c.w(0x43F9, 0, BUFFER + NAME, 0x4A11).to(0x6600, "say")
    c.to(0x43FA, "none")
    c.label("say").iocs(0x21).to(0x6000, "loop")
    c.label("mouse").iocs(0x70).iocs(0x71).to(0x6000, "loop")       # _MS_INIT, _MS_CURON
    c.label("stick").w(0x7200).iocs(0x3B).w(0x1800, 0x7A07)         # _JOYGET 0 / move.b d0,d4 / moveq #7,d5
    c.label("bit").w(0x7230, 0xD804, 0x6402, 0x5241).iocs(0x20)     # '0' / add.b d4,d4 / bcc / addq #1,d1
    c.to(0x51CD, "bit").to(0x43FA, "line").iocs(0x21).to(0x6000, "loop")
    c.text("ready", b"\r\nREADY\r\n").text("drive1", b"\r\nDRIVE 1: ").text("none", b"none\r\n").text("line", b"\r\n")
    head = struct.pack(">Hh", 0x6000, 0x40 - 2) + bytes(NAME - 4) + (name + b"\r\n").ljust(0x30, b"\0")
    return (head + c.done()).ljust(1024, b"\0")


def main():
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    for letter in "AB":
        disk = boot(b"X68000 TEST DISK " + letter.encode())
        (out / f"{letter.lower()}.xdf").write_bytes(disk.ljust(77 * 2 * 8 * 1024, b"\xe5"))


main()
