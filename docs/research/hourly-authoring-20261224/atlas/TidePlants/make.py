from pathlib import Path
from array import array
import hashlib,json,sys
p=Path(sys.argv[1]);rows=[]
for name,m in [('MeadowGrass',173),('MarshReed',174),('GiantKelp',178)]:
 for wet in [False,True]:
  label=name+('Wet' if wet else 'Dry'); a=array('H',[0])*262144
  def rect(x,y,w,h,v):
   for q in range(y,y+h):a[q*512+x:q*512+x+w]=array('H',[v])*w
  rect(22,85,120,7,28)
  rect(22,56,4,29,28);rect(138,56,4,29,28)
  rect(28,79,108,6,56)
  if wet: rect(43,73,68,6,3)
  for x in [52,69,86,103]:rect(x,78,1,1,m)
  raw=a.tobytes()
  rows.append(dict(label=label,material=m,water=wet,count_water=a.count(3),reference_count=a.count(m),file=label+'.u16',sha256=hashlib.sha256(raw).hexdigest()))
  (p/(label+'.u16')).write_bytes(raw)
(p/'suite.json').write_text(json.dumps(rows,indent=2)+'\n')
