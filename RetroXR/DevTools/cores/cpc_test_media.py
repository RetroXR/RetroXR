#!/usr/bin/env python3
"""Make the media cpc_probe runs: nobody's software but ours.

    python DevTools/cores/cpc_test_media.py <folder>

one.cdt, two.cdt   a cassette with a BASIC program that prints which it is, for ever
a.dsk, b.dsk       a data disc with the same, as GAME.BAS
"""
import struct
import sys
from pathlib import Path
def basic(lines):
    out=b''
    for n,body in lines: out+=struct.pack('<HH',len(body)+5,n)+body+b'\0'
    return out+b'\0\0'
def program(word):   # 10 MODE 1 / 20 PRINT "word" / 30 GOTO 20 (tokens: MODE AD, PRINT BF, GOTO A0; 0F = constant 1; 1E = line number)
    return basic([(10,b'\xad\x20\x0f'),(20,b'\xbf\x20"'+word.encode()+b'"'),(30,b'\xa0\x20\x1e'+struct.pack('<H',20))])
def crc(b):
    c=0xffff
    for x in b:
        c^=x<<8
        for _ in range(8): c=((c<<1)^0x1021 if c&0x8000 else c<<1)&0xffff
    return c^0xffff
def record(sync,data):
    data=data+bytes(-len(data)%256); out=bytes([sync])
    for i in range(0,len(data),256): seg=data[i:i+256]; out+=seg+struct.pack('>H',crc(seg))
    return out+b'\xff\xff\xff\xff'
def cdt(path,name,word):
    p=program(word); o=b'ZXTape!\x1a\x01\x14'
    for i in range(0,len(p),2048):
        part=p[i:i+2048]; last=i+2048>=len(p)
        h=name.encode().ljust(16,b'\0')+bytes([i//2048+1,255 if last else 0,0])+struct.pack('<HHBHH',len(part),0x170+i,255 if i==0 else 0,len(p),0)
        for sync,d,pause in ((0x2c,h.ljust(256,b'\0'),20),(0x16,part,2000)):
            r=record(sync,d); one=int(3500000/2000*2/3+.5); zero=one//2
            # zero: two half waves of 1/3 ms-ish, one: twice as long; leader 2048 ones, sync a zero
            o+=b'\x11'+struct.pack('<HHHHHHBH',one,zero,zero,zero,one,4096,8,pause)+len(r).to_bytes(3,'little')+r
    Path(path).write_bytes(o)
def dsk(path,name,word):
    p=program(word); f=name.upper().ljust(8).encode()+b'BAS'
    h=bytearray(128); h[1:12]=f; h[18]=0; h[21:23]=struct.pack('<H',0x170); h[24:26]=struct.pack('<H',len(p)); h[64:67]=len(p).to_bytes(3,'little'); h[67:69]=struct.pack('<H',sum(h[:67]))
    body=bytes(h)+p; img=bytearray(b'\xe5'*(40*9*512)); d=bytearray(32); d[1:12]=f; d[15]=(len(body)+127)//128; blocks=(len(body)+1023)//1024
    for i in range(blocks): d[16+i]=2+i
    img[0:32]=d; img[2048:2048+len(body)]=body
    o=b'MV - CPCEMU Disk-File\r\nDisk-Info\r\n'+b'RetroXR test'.ljust(14)+bytes([40,1])+struct.pack('<H',9*512+256)+bytes(204)
    for t in range(40):
        ti=b'Track-Info\r\n\0\0\0\0'+bytes([t,0,0,0,2,9,0x4e,0xe5])
        for s in range(9): ti+=bytes([t,0,0xc1+s,2,0,0,0,2])
        o+=ti.ljust(256,b'\0')+bytes(img[t*9*512:(t+1)*9*512])
    Path(path).write_bytes(o)
if __name__ == "__main__":
    folder = Path(sys.argv[1])
    folder.mkdir(parents=True, exist_ok=True)
    cdt(folder / "one.cdt", "ONE", "TAPE ONE")
    cdt(folder / "two.cdt", "TWO", "TAPE TWO")
    dsk(folder / "a.dsk", "GAME", "DISK A")
    dsk(folder / "b.dsk", "GAME", "DISK B")
