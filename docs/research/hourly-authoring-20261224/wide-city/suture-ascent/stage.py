from pathlib import Path
import hashlib,json,sys
p=Path(sys.argv[1]);old=Path(sys.argv[2])
read=lambda f:json.loads((old/f).read_text('utf-8-sig'))
raw=(old/'wide-play.u16').read_bytes(); digest=hashlib.sha256(raw).hexdigest()
assert digest=='9b2af2e11b021693c0608d18983bdecf73eeaf389b830bb108cb6dab8ee2727a'
cells=memoryview(raw).cast('H')
band=read('wide-room-band.json'); rear=read('wide-east-rear.json')
layers={x['id']:x for x in band['planes']}
occupied={}
for n in ['background','effects','scripted']:
 for x,y,w,h,m in layers[n]['rectangles']:
  for gy in range(max(y,248),min(y+h,325)):
   for gx in range(max(x+4608,5102),min(x+w+4608,5290)):
    occupied[gx,gy]=m
def at(x,y):return cells[y*8192+x]
floor={x:next(y for y in range(289,330) if at(x,y)) for x in range(5102,5290)}
assert all(at(x,y)==62 and all(not at(x,j) for j in range(y-26,y)) for x,y in floor.items())
rows={}
def put(x,y,m):
 if 5102<=x<5290 and (x,y) not in occupied and not at(x,y): rows[x,y]=m
for cx in [5138,5176,5214,5252]:
 y=floor[cx]-23
 for dy in range(5):
  for dx in range(5,16):
   if (dy in [0,4] and dx>=14): continue
   material=69 if dy in [2,3] and 7<=dx<=13 else (65 if dy==0 else 64)
   put(cx+dx,y+dy,material)
 for dx in range(5,11): put(cx+dx,y+5,65)
assert len(rows)>=100
assert all(any((cx+5,y) in rows and (cx+4,y) in occupied for y in range(floor[cx]-23,floor[cx]-17)) for cx in [5138,5176,5214,5252])
for (x,y),m in sorted(rows.items()):
 layers['background']['rectangles'].append([x-4608,y,1,1,m])
(p/'wide-room-band-candidate.json').write_text(json.dumps(band,separators=(',',':'))+'\n')
(p/'wide-east-rear-candidate.json').write_text(json.dumps(rear,separators=(',',':'))+'\n')
(p/'threshold-edit.json').write_text(json.dumps(dict(play_sha=digest,changes=len(rows),bounds=[min(x for x,y in rows),min(y for x,y in rows),max(x for x,y in rows),max(y for x,y in rows)],floor_samples={x:floor[x] for x in [5102,5140,5180,5220,5260,5280]},rear_only=True,exact_added=[[x,y,m] for (x,y),m in sorted(rows.items())]),indent=2))
print('Grade',floor[5102],floor[5280],'background guidance cells',len(rows))
