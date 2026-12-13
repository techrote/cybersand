#!/usr/bin/env python3
"""Replay actual retained-body rectangles against the protected unit cell; no epsilon."""
import argparse, hashlib, json, math, pathlib, zipfile
CASE = 'M5-v1-0291-32-compact-43-rest'
SOURCE = '26dc800174644d561a82a6406b2afe6d83bfba8b'
CELL = (64, 87)

def require(ok, message):
    if not ok:
        raise ValueError(message)

def clip(poly, axis, bound, sign):
    if not poly:
        return []
    out = []
    for a, b in zip(poly, poly[1:] + poly[:1]):
        ain = sign * (a[axis] - bound) >= 0
        bin = sign * (b[axis] - bound) >= 0
        if ain:
            out.append(a)
        if ain != bin:
            t = (bound - a[axis]) / (b[axis] - a[axis])
            out.append(tuple(a[i] + t * (b[i] - a[i]) if i != axis else bound for i in range(2)))
    return out

def area(poly):
    for axis in (0, 1):
        poly = clip(poly, axis, 0, 1)
        poly = clip(poly, axis, 1, -1)
    return abs(math.fsum(a[0]*b[1]-a[1]*b[0] for a,b in zip(poly,poly[1:]+poly[:1]))) / 2

def record(z, platform, fresh):
    stem = ('r5-focus/'+CASE+'/native/actual-case' if fresh else
            platform+'-original-native/actual-original-native')
    proc = json.loads(z.read(stem+'.process.json'))
    source = json.loads(z.read('r5-focus/runtime.json' if fresh else platform+'-original-native/source.json'))
    require(source.get('source', source.get('commit')) == SOURCE, 'not frozen R5')
    h = hashlib.sha256(); hit = None
    with z.open(stem+'.log') as log:
        for line in log:
            h.update(line)
            if ((fresh and line.startswith(b'M5_PREFLIGHT_CASE_RESULT ')) or
                (not fresh and line.startswith(b'M5_ORIGINAL_NATIVE_PAIR_RESULT ') and CASE.encode() in line[:160])):
                require(hit is None,'duplicate case')
                hit = json.loads(line.split(b' ',1)[1])
    require(h.hexdigest()==proc['log_sha256'] and proc['joined'] and proc['returncode']==0, 'raw source receipt')
    require(hit is not None and hit['case_id']==CASE, 'missing case')
    row = next(r for r in hit['records'] if r['representation']=='native')
    require(len(row['rows'])==120, 'incomplete native trajectory')
    return row, h.hexdigest()

def reduce(row):
    rows=[]
    for interval, observation in enumerate(row['rows'],1):
        body=observation['retained_physical'];px,py,theta=body['pose'];c,s=math.cos(theta),math.sin(theta)
        polygons=[]
        for shape in body['shapes']:
            require(shape['type']==4 and shape['transform'][:4]==[1,0,0,1], 'unexpected local geometry')
            hx,hy=shape['half_extents'];tx,ty=shape['transform'][4:]
            polygons.append([(px+(tx+dx)*c-(ty+dy)*s-CELL[0],py+(tx+dx)*s+(ty+dy)*c-CELL[1]) for dx,dy in [(-hx,-hy),(hx,-hy),(hx,hy),(-hx,hy)]])
        pixel=next((p for p in observation['native_target_cells'] if (p['x'],p['y'])==CELL),None)
        rows.append({'interval':interval,'area_cells2':sum(area(p) for p in polygons),
                     'rightmost_minus_cell_left':max(x for p in polygons for x,y in p),
                     'mask':pixel['mask'] if pixel else None,'material':pixel['material'] if pixel else None})
    return rows

def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('archive');p.add_argument('platform',choices=['linux','windows']);p.add_argument('output');p.add_argument('--fresh',action='store_true');a=p.parse_args()
    with zipfile.ZipFile(a.archive) as z:
        r,digest=record(z,a.platform,a.fresh);rows=reduce(r)
    masked=[x for x in rows if x['mask']]
    require(len(masked)==25 and masked[0]['interval']==92 and all(x['material']==43 and x['mask']==4081 and x['area_cells2']>0 for x in masked),'protected occupancy pattern changed')
    require(all(x['area_cells2']==0 for x in rows if x['mask']==0),'positive intersection without a recorded mask')
    out={'source':SOURCE,'case_id':CASE,'platform':a.platform,'fresh':a.fresh,'raw_log_sha256':digest,'cell':CELL,'rows':rows,'masked_count':len(masked),'max_overlap_cells2':max(x['area_cells2'] for x in masked),'physical_occupancy_disposition':'FAIL','geometry_readback':'PASS','original_matched_execution':'NOT_RUN'}
    pathlib.Path(a.output).write_text(json.dumps(out,indent=2)+'\n');print(a.platform,a.fresh,out['masked_count'],out['max_overlap_cells2'])
if __name__=='__main__':main()
