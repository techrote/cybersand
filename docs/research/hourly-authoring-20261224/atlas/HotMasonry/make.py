from pathlib import Path
from array import array
import hashlib,json,sys
p=Path(sys.argv[1]);rows=[]
for name,m in [('Firebrick',104),('IndustrialBrick',57),('Wall',1)]:
 for wet in [False,True]:
  label=name+('Lava' if wet else 'Dry'); a=array('H',[0])*262144
  def rect(x,y,w,h,v):
   for q in range(y,y+h):a[q*512+x:q*512+x+w]=array('H',[v])*w
  rect(22,85,120,7,28)
  rect(22,56,4,29,28);rect(138,56,4,29,28)
  rect(30,63,8,3,28);rect(42,57,5,28,28);rect(117,68,7,3,28)
  if wet: rect(47,72,91,13,8)
  rect(62,68,32,5,m);rect(65,73,26,4,m);rect(70,64,12,4,m)
  raw=a.tobytes()
  rows.append(dict(label=label,material=m,water=wet,count_water=a.count(3),reference_count=a.count(m),file=label+'.u16',sha256=hashlib.sha256(raw).hexdigest()))
  (p/(label+'.u16')).write_bytes(raw)
(p/'suite.json').write_text(json.dumps(rows,indent=2)+'\n')
