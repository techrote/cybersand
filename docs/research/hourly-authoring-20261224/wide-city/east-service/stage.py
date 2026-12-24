from pathlib import Path
from hashlib import sha256
import json,sys,struct
D=Path(sys.argv[1])
w=(D/'wide-play.u16').read_bytes()
read=lambda f:json.loads((D/f).read_text('utf-8-sig'))
sha=lambda b:sha256(b).hexdigest()
A=read('wide-room-band.json'); B=read('wide-east-rear.json')
meta=read('wide-play.json')
assert sha(w)==meta['sha256']=='9b2af2e11b021693c0608d18983bdecf73eeaf389b830bb108cb6dab8ee2727a'
assert A['extent']==[2048,512] and B['extent']==[512,512]
a={p['id']:p for p in A['planes']};b={p['id']:p for p in B['planes']}
def at(x,y):return struct.unpack_from('<H',w,(y*8192+x)*2)[0]
# Follow the service deck whose support exists in the admitted 8192-wide Play.
assert all(at(x,323)!=0 for x in range(6610,6697))
existing={}
for group,offset in [(a,4608),(b,6656)]:
 for n in ['background','effects','scripted']:
  for x,y,k,h,m in group[n]['rectangles']:
   for j in range(max(327,y),min(359,y+h)):
    for i in range(max(6604,x+offset),min(6701,x+offset+k)):
     existing[i,j]=m
plane={}
def put(x,y,m):
 if (x,y) not in existing and at(x,y)==0:plane[x,y]=m
# Under-deck narrow beam crosses the actual x=6656 artist-tile seam.
# Recessed painted steel with support diagonals. Nothing above the tread.
for x in range(6610,6698):
 y=333
 for j in range(y,y+2):put(x,j,65 if j==y else 64)
 if (x-6610)%22<=2:put(x,y+1,63)
for cx in (6615,6636,6657,6678,6694):
 for y in range(334,348):
  for x in range(cx+(y-334)//2,cx+(y-334)//2+2):put(x,y,65)
 for dy in range(5):
  for dx in range(3):put(cx-1+dx,331+dy,64)
for cx in (6626,6669):
 for dx in range(5):put(cx+dx,336,69)
assert len(plane)>90 and all(at(x,y)==0 and (x,y) not in existing for x,y in plane)
for name,obj,grp,lo,hi in [('room-band',A,a,4608,6656),('east-rear',B,b,6656,7168)]:
 rows=[];count=0
 for (x,y),m in sorted(plane.items(),key=lambda e:(e[0][1],e[0][0])):
  if not lo<=x<hi:continue
  x-=lo
  if rows and rows[-1][1]==y and rows[-1][0]+rows[-1][2]==x and rows[-1][4]==m:rows[-1][2]+=1
  else:rows.append([x,y,1,1,m])
  count+=1
 assert count>40
 grp['background']['rectangles'].extend(rows)
 (D/f'wide-{name}-candidate.json').write_text(json.dumps(obj,separators=(',',':'))+'\n')
(D/'edit-receipt.json').write_text(json.dumps(dict(play_sha256=sha(w),world_extent=[8192,512],background_only=True,added_cells=len(plane),bounds=[min(x for x,y in plane),min(y for x,y in plane),max(x for x,y in plane),max(y for x,y in plane)],both_existing_tiles=True,stock_deck_cells='all 87 cells y323 occupied',note='New service gantry detail authored for real geometry; not a translated compact annex and no Play edited.'),indent=2)+'\n')
print('Staged',len(plane),'rear-facing support cells at wide room-to-service junction')
