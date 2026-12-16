# hard inputs: long repeats broken by rare changes, short records with a counter, two copies far apart, zeros, random bytes
import random,os,sys
r=random.Random(7); d=sys.argv[1]+'/'; os.makedirs(d,exist_ok=True)
rec=bytes(r.randrange(256) for _ in range(97)); b=bytearray()
while len(b)<8<<20: b+=rec
for i in range(0,len(b),70001): b[i]=r.randrange(256)
open(d+'longrep','wb').write(b)
b=bytearray(); n=0
while len(b)<8<<20: b+=b'%08d;customer;%s;EUR;0000.00;paid;;;\n'%(n,b'ABCDEFGH'[n%7:n%7+1]); n+=r.choice((1,1,1,2))
open(d+'records','wb').write(b)
x=open(sys.argv[2],'rb').read(3<<20); open(d+'twice','wb').write(x+x)
open(d+'zeros','wb').write(bytes(8<<20))
open(d+'random','wb').write(r.getrandbits(8*(4<<20)).to_bytes(4<<20,'little'))
