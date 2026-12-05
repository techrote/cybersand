#!/usr/bin/env python3
"""Independent exact rational clipping of reconstructed exported binary64 poses."""
import argparse, collections, hashlib, json, math, zipfile
from fractions import Fraction as Q
from pathlib import Path
MARKER=b'M5_0291_BOUNDARY '
def require(ok,msg):
    if not ok: raise ValueError(msg)
def clip(poly,axis,bound,direction):
    out=[]
    if not poly: return out
    for a,b in zip(poly,poly[1:]+poly[:1]):
        ina=direction*(a[axis]-bound)>=0; inb=direction*(b[axis]-bound)>=0
        if ina: out.append(a)
        if ina!=inb:
            t=(bound-a[axis])/(b[axis]-a[axis])
            out.append(tuple(a[i]+t*(b[i]-a[i]) for i in range(2)))
    return out
def area_at(phase):
    result=Q(0); px,py=phase['point']
    solver={int(b['id']):b for b in phase['solver']}
    for shard in phase['shards']:
        if not shard['owns_inventory']: continue
        b=solver[int(shard['id'])]; ox,oy,angle=b['pose']
        require([ox,oy,angle]==[shard['position_x'],shard['position_y'],shard['rotation']], 'Accepted native pose differs from solver at observation')
        ca,sa=Q(math.cos(angle)),Q(math.sin(angle)); tx,ty=Q(ox)-px,Q(oy)-py
        w=shard['width']
        for index,role in enumerate(shard['roles']):
            if role!=1: continue
            x,y=index%w,index//w
            poly=[(tx+ca*xx-sa*yy,ty+sa*xx+ca*yy) for xx,yy in ((x,y),(x+1,y),(x+1,y+1),(x,y+1))]
            if any(max(p[i] for p in poly)<=0 or min(p[i] for p in poly)>=1 for i in (0,1)): continue
            for axis,bound,direction in ((0,Q(0),1),(0,Q(1),-1),(1,Q(0),1),(1,Q(1),-1)):
                poly=clip(poly,axis,bound,direction)
            result+=abs(sum((a[0]*b[1]-a[1]*b[0] for a,b in zip(poly,poly[1:]+poly[:1])),Q(0)))/2
    return result
def reduce(path):
    with zipfile.ZipFile(path) as z:
        log_names=[n for n in z.namelist() if n.endswith('/actual-case.log')]
        require(len(log_names)==1,'Expected a single case0291 log')
        name=log_names[0]; raw=z.read(name); receipt=json.loads(z.read(name.replace('actual-case.log','reduction.json')))
        require(hashlib.sha256(raw).hexdigest()==receipt['log_sha256'],'Raw log SHA differs')
        rows=[json.loads(l[len(MARKER):]) for l in raw.splitlines() if l.startswith(MARKER)]
    native=[r for r in rows if r['representation']=='native']; full=[r for r in rows if r['representation']=='full']
    require(len(native)>0 and len(full)>0,'Missing representation controls')
    require(all(r['point']==[64,87] for r in rows),'Wrong protected point')
    def at(r):
        return {k:r[k] for k in ('phase','tick','step','mask','cell','debris','solver')}
    def claim(r):
        return [c for c in r['claims'] if c['position']==[64,87]]
    first=next(i for i,r in enumerate(native) if r['mask'] and r['cell']['material']==43)
    rev=next(i for i,r in enumerate(native) if int(r['debris']['revoked'])>0)
    require(first>0 and rev>first,'No ordered occupancy then revocation')
    a,b,c,d=native[first-1],native[first],native[rev-1],native[rev]
    require(a['mask']==0 and b['mask']!=0 and a['step']+1==b['step'] and b['tick']==a['tick'],'Unexpected first occupancy boundary')
    require(claim(a)==claim(b)==claim(c) and len(claim(b))==1 and not claim(d),'Claim changed before interval completion')
    require(c['phase']=='before_complete' and d['phase']=='after_complete' and c['step']==d['step'] and c['tick']+1==d['tick'],'Unexpected revocation boundary')
    require(all(int(r['cell']['material'])==43 for r in (a,b,c,d)),'Native constituent disappeared')
    revisions={tuple((s['id'],s['geometry_revision'],s['applied_physics_revision'],s['geometry_pending']) for s in r['shards']) for r in native[first-1:rev+1]}
    require(len(revisions)==1 and all(not s[3] and s[1]==s[2] for s in next(iter(revisions))),'Geometry installation not stable across conflict')
    observations={}
    for r in native:
        key=(r['step'],tuple((s['id'],tuple(s['pose'])) for s in r['solver']))
        if key not in observations: observations[key]=r
        else: require(observations[key]['mask']==r['mask'],'Same pose/step changed mask')
    census=collections.Counter(); max_area=Q(0); first_area=None
    for r in observations.values():
        area=area_at(r); census[(r['mask']!=0,area>0)]+=1;max_area=max(max_area,area)
        if r['step']==b['step']:first_area=area
    require(census[(True,False)]==0 and census[(False,True)]==0,'Mask and independent geometric clipping disagree')
    return {'source':receipt['runtime']['source'],'tree':receipt['runtime']['tree'],'runtime':receipt['runtime'],'raw_log_sha256':receipt['log_sha256'],
            'full_boundaries':len(full),'native_boundaries':len(native),'unique_native_pose_steps':len(observations),
            'first_mask_before':at(a),'first_mask_after':at(b),'live_claim_at_mask':claim(b)[0],
            'before_revocation':at(c),'after_revocation':at(d),'geometry_revisions':list(next(iter(revisions))),
            'mask_positive_area_census':{f'mask_{int(m)}_positive_{int(p)}':n for (m,p),n in census.items()},
            'first_positive_area_cells2':float(first_area),'max_area_cells2':float(max_area),
            'scope':'Exact rational clipping of reconstructed exported binary64 vertices. No overlap epsilon; native physical predicate remains FAIL.'}
if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('artifact',type=Path);p.add_argument('output',type=Path);a=p.parse_args()
    out=reduce(a.artifact);a.output.write_text(json.dumps(out,indent=2,sort_keys=True)+'\n')
