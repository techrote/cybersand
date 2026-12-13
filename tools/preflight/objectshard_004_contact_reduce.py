#!/usr/bin/env python3
"""Independent segment custody and rational geometry reduction for case0291 v4."""
import argparse, collections, gzip, hashlib, json, math
from fractions import Fraction as Q
from pathlib import Path
CASE="M5-v1-0291-32-compact-43-rest"

def require(value,message):
    if not value:raise ValueError(message)

def clipped_area(poly):
    for axis,bound,sign in ((0,Q(0),1),(0,Q(1),-1),(1,Q(0),1),(1,Q(1),-1)):
        result=[]
        for a,b in zip(poly,poly[1:]+poly[:1]):
            ina=sign*(a[axis]-bound)>=0;inb=sign*(b[axis]-bound)>=0
            if ina:result.append(a)
            if ina!=inb:
                t=(bound-a[axis])/(b[axis]-a[axis])
                result.append(tuple(a[i]+t*(b[i]-a[i]) for i in range(2)))
        poly=result
    return abs(sum((a[0]*b[1]-a[1]*b[0] for a,b in zip(poly,poly[1:]+poly[:1])),Q(0)))/2

def overlaps(boundary,point):
    px,py=point;total=Q(0)
    physical={int(row['id']):row for row in boundary['solver']}
    for shard in boundary['shards']:
        if not shard['owns_inventory'] or not shard['has_body']:continue
        row=physical[int(shard['id'])];ox,oy,angle=row['pose']
        require([ox,oy]==[shard['position_x'],shard['position_y']],"native/physical translation mismatch")
        c,s=Q(math.cos(angle)),Q(math.sin(angle));tx,ty=Q(ox)-px,Q(oy)-py
        rectangles=shard['rectangles']
        for at in range(0,len(rectangles),4):
            x,y,w,h=rectangles[at:at+4]
            poly=[(tx+c*xx-s*yy,ty+s*xx+c*yy) for xx,yy in ((x,y),(x+w,y),(x+w,y+h),(x,y+h))]
            if any(max(p[i]for p in poly)<=0 or min(p[i]for p in poly)>=1 for i in (0,1)):continue
            total+=clipped_area(poly)
    return total

def reduce(log,provenance):
    opened=gzip.open(log,'rt') if log.suffix=='.gz' else log.open()
    boundaries={};custody={};terminal=None;digest=hashlib.sha256();occurrences=collections.Counter()
    for line in opened:
        digest.update(line.encode())
        for marker,target in [('M5_0291_BOUNDARY ',boundaries),('M5_0291_CLAIM_CUSTODY ',custody)]:
            if line.startswith(marker):
                row=json.loads(line[len(marker):]);base=(row['representation'],row['phase'],row['tick'],row['step'])
                ordinal=occurrences[(marker,base)];occurrences[(marker,base)]+=1
                target[base+(ordinal,)]=row
        if line.startswith('M5_ORIGINAL_POPULATION_RESULT '):
            require(terminal is None,'duplicate terminal');terminal=json.loads(line.split(' ',1)[1])
    opened.close();require(terminal and not terminal['failures'],'actual engine campaign failed')
    require(digest.hexdigest()==provenance['log_sha256'],'lossless log hash changed')
    require(len(terminal['records'])==2,'full/native controls missing')
    executions=[]
    for row in terminal['records']:
        require(row['case_id']==CASE and len(row['rows'])==120,'incomplete original case')
        expected=row['initial']['inventory']['complete_material_counts']
        for i,interval in enumerate(row['rows'],1):
            require(interval['inventory']['complete_material_counts']==expected,'material census changed')
            require(interval['physics_step']==i*16 and interval['tick']==i+1,'consumed time changed')
            if row['representation']=='native':
                state=interval['status'];d=state['debris']
                require(int(d['revoked'])==0 and int(d['active'])+int(d['deposited'])==32,'motion custody lost')
                require(len(state['motion'])==int(d['active']),'incomplete endpoint claims')
        executions.append({'representation':row['representation'],'completed_intervals':120,'completed_segments':1920})
    require(set(custody)==set(boundaries),'per-claim boundary export incomplete')
    checks=0;unique=set();frontier=[];serials=set()
    for key,row in custody.items():
        if row['representation']!='native':continue
        require(row['available'] and len(row['claims'])==row['active'],'live segment observation unavailable')
        require(len({r['serial']for r in row['claims']})==len(row['claims']),'duplicate live identity')
        for claim in row['claims']:
            p=claim['payload'];require(claim['mask']==0 and claim['stored_material']==43 and
                (p['material'],p['state_a'],p['state_b'],p['temperature'],p['owner'])==(43,0,0,200,'World'),'protected or lost native carrier')
            serials.add(claim['serial'])
        state=(row['tick'],row['step'],tuple((b['id'],tuple(b['pose']))for b in boundaries[key]['solver']),
            tuple((r['serial'],tuple(r['position']))for r in row['claims']))
        if state not in unique:
            unique.add(state)
            for claim in row['claims']:
                require(overlaps(boundaries[key],claim['position'])==0,'positive-area physical native overlap');checks+=1
        if row['tick']==92 and row['step']in(1457,1458,1472) and row['phase']=='after_advance':
            frontier.append({'tick':92,'step':row['step'],'point_mask':boundaries[key]['mask'],
                'point_payload':boundaries[key]['cell'],'claims':row['active'],
                'claim31':next((c for c in row['claims']if c['serial']=='31'),None),'solver':boundaries[key]['solver']})
    require(len(frontier)==3 and len(serials)==32,'historical adverse frontier not covered')
    return {'schema':'cybersand.objectshard.case0291.segment-reduction.v4','runtime':provenance,
        'case_id':CASE,'checks':terminal['checks'],'failures':terminal['failures'],'executions':executions,
        'native_boundaries':sum(k[0]=='native'for k in custody),'unique_native_boundaries':len(unique),
        'rational_claim_geometry_checks':checks,'distinct_live_serials':len(serials),'historical_frontier':frontier,
        'protected_claim_violations':0,'positive_area_claim_intersections':0,'revocations':0,
        'geometry_scope':'exact rational clipping of binary64-reconstructed exported pose vertices; no occupancy epsilon',
        'original_three_representation_equivalence':False}

if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('log',type=Path);p.add_argument('provenance',type=Path);p.add_argument('output',type=Path);a=p.parse_args()
    result=reduce(a.log,json.loads(a.provenance.read_text()));a.output.write_text(json.dumps(result,indent=2,sort_keys=True)+'\n')
    print(json.dumps({k:result[k] for k in ['case_id','native_boundaries','rational_claim_geometry_checks','protected_claim_violations']}))
