"""A bare N64 program that asks the four controller ports what they are, for checking a core's peripherals.

    python RetroXR/DevTools/cores/n64_port_rom.py <out.z64>
    gcc -O1 -I<core>/libretro-common/include RetroXR/DevTools/cores/n64_port_host.c -o host -ldl -lEGL
    ./host <core .so> <out.z64> [after|early|hot|pad]

Every loop it sends joybus 00 (what are you) and 01 (your state) to all four ports, leaves the answers in RDRAM
at 0x1100 and 0x1140 (8 bytes a port) and counts at 0x1200. It is written here and has no code of anybody's: it
runs from the cartridge's boot block, so it needs a core that starts there without a PIF ROM (mupen64plus-next and
parallel_n64 do). The host sets libretro port 1 to a mouse, feeds it, and prints what the program was told.
docs/dev/n64-mouse.md has what each core said.
"""
import sys
import struct
R=dict(zero=0,t0=8,t1=9,t2=10,t3=11,t4=12,t5=13,t6=14,t7=15,s0=16,s1=17)
code=[];labels={};fix=[]
def w(x): code.append(x&0xffffffff)
def I(op,rs,rt,imm): w(op<<26|R[rs]<<21|R[rt]<<16|(imm&0xffff))
def li(r,v): I(15,'zero',r,v>>16); I(13,r,r,v)
def lw(r,o,b): I(35,b,r,o)
def sw(r,o,b): I(43,b,r,o)
def L(n): labels[n]=len(code)
def br(op,a,b,n): fix.append((len(code),n)); I(op,a,b,0); w(0)
# VI: a plain NTSC mode so frames go by
li('t0',0xA4400000)
for off,v in((0,0x3202),(4,0x00200000),(8,320),(12,2),(20,0x03E52239),(24,525),(28,0xC15),(32,0x0C150C15),(36,0x006C02EC),(40,0x002501FF),(44,0x000E0204),(48,0x200),(52,0x400)):
    li('t1',v); sw('t1',off,'t0')
# the two command blocks, from the cartridge into RDRAM
li('t0',0xB0001000); li('t1',0xA0001000); I(9,'zero','t2',32)
L('copy'); lw('t3',0,'t0'); w(0); sw('t3',0,'t1'); I(9,'t0','t0',4); I(9,'t1','t1',4); I(9,'t2','t2',-1); br(5,'t2','zero','copy')
li('s0',0xA4800000); li('s1',0xA0001200); sw('zero',0,'s1')
def wait(n):
    L(n); lw('t3',0x18,'s0'); w(0); I(12,'t3','t3',3); br(5,'t3','zero',n)
def xfer(src,dst,tag):
    li('t0',src); sw('t0',0,'s0'); li('t0',0x1FC007C0); sw('t0',0x10,'s0'); wait(tag+'w')
    li('t0',dst); sw('t0',0,'s0'); li('t0',0x1FC007C0); sw('t0',4,'s0'); wait(tag+'r')
L('loop')
xfer(0x1000,0x1100,'a'); xfer(0x1040,0x1140,'b')
lw('t0',0,'s1'); w(0); I(9,'t0','t0',1); sw('t0',0,'s1')
br(4,'zero','zero','loop')
for at,n in fix: code[at]|=(labels[n]-at-1)&0xffff
rom=bytearray(0x100000)
struct.pack_into('>IIII',rom,0,0x80371240,15,0x80000400,0x1444)
rom[0x20:0x34]=b'MOUSE PORT TEST     '; rom[0x3b:0x3f]=b'NMTJ'
struct.pack_into('>%dI'%len(code),rom,0x40,*code)
for i in range(4):
    rom[0x1000+8*i:0x1008+8*i]=bytes([0xff,1,3,0,0xff,0xff,0xff,0xff])
    rom[0x1040+8*i:0x1048+8*i]=bytes([0xff,1,4,1,0xff,0xff,0xff,0xff])
for b in(0x1020,0x1060): rom[b]=0xfe
rom[0x103f]=rom[0x107f]=1
open(sys.argv[1],'wb').write(rom)
