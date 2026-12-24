import hashlib,json,sys
from pathlib import Path
from array import array
where=Path(sys.argv[1])
def put(x,y,m):
  assert 16<=x<152 and 16<=y<112
  cells[y*512+x]=m
def rect(x,y,w,h,m):
  for yy in range(y,y+h):
    for xx in range(x,x+w): put(xx,yy,m)
rows=[]
# Exact same footprint; no Water is authored in any case.
for name,mid in [('AsphaltDry',59),('AsphaltWet',60),('CobbleDry',41),('CobbleWet',61),('PlainWall',1)]:
  cells=array('H',[0])*262144
  rect(20,88,127,12,28)
  rect(28,84,43,4,28)
  rect(104,84,35,4,28)
  # Long angled apron, drainage recess and lower paving panel.
  for x in range(23,145):
    floor=69+(0 if x<58 else (x-58)//5 if x<92 else 11 if x<105 else (144-x)//4)
    for y in range(floor,88): put(x,y,mid)
  rect(33,63,24,6,mid)
  rect(71,70,10,5,mid)
  rect(111,62,16,10,mid)
  # Common rail and small metal fixtures stay outside the scored face.
  for x in (35,63,110,137):
    rect(x,51,2,12,28)
  rect(35,48,104,3,28)
  raw=cells.tobytes()
  (where/(name+'.u16')).write_bytes(raw)
  rows.append(dict(label=name,file=name+'.u16',sha256=hashlib.sha256(raw).hexdigest(),material=mid,reference_count=cells.count(mid)))
(where/'suite.json').write_text(json.dumps(rows,indent=2)+'\n')
print([(r['label'],r['reference_count']) for r in rows])
