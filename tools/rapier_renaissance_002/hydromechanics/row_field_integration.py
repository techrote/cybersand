#!/usr/bin/env python3
"""Research: exact integration of the donor's bounded row-gauge wet field.

No fluid solver or production adapter changes. Horizontal clamping and row
interpolation make each region bilinear. Polynomial polygon moments integrate
that field without volume nodes. Nonoverlapping solid rectangles only.
"""
from __future__ import annotations
import argparse, datetime, hashlib, json, math, pathlib, platform
import integration_model as flat


def clip(poly, axis, cut, keep_greater):
    result = []
    for a,b in zip(poly,poly[1:]+poly[:1]):
        ina = a[axis]>=cut if keep_greater else a[axis]<=cut
        inb = b[axis]>=cut if keep_greater else b[axis]<=cut
        if ina: result.append(a)
        if ina!=inb:
            t=(cut-a[axis])/(b[axis]-a[axis])
            result.append(tuple(a[d]+t*(b[d]-a[d]) for d in range(2)))
    return result


def monomial(poly,p,q):
    """Signed triangle integral of x**p*y**q over a CCW polygon."""
    total=0.0;denominator=math.factorial(p+q+2)
    for (ax,ay),(bx,by) in zip(poly,poly[1:]+poly[:1]):
        determinant=ax*by-bx*ay
        for i in range(p+1):
            for j in range(q+1):
                u,v=i+j,p+q-i-j
                total+=(determinant*math.comb(p,i)*math.comb(q,j)*ax**i*bx**(p-i)*ay**j*by**(q-j)
                        *math.factorial(u)*math.factorial(v)/denominator)
    return total


def build_rows(rectangles,angle,position,fluid):
    """Source-matched gauge locations/nearest-row extension in world coordinates."""
    polys=[[(x+position[0],y+position[1]) for x,y in flat.polygon(r,angle)] for r in rectangles]
    low=min(y for p in polys for _,y in p);high=max(y for p in polys for _,y in p)
    first=math.floor(low)-2;count=math.ceil(high)-first+3
    if not 1<=count<=192: raise ValueError("Donor row capacity exceeded")
    rows=[]
    for index in range(count):
        y=first+index;line=y+.5;xs=[]
        for poly in polys:
            for a,b in zip(poly,poly[1:]+poly[:1]):
                if a[1]==b[1] or line<min(a[1],b[1]) or line>=max(a[1],b[1]): continue
                xs.append(a[0]+(line-a[1])/(b[1]-a[1])*(b[0]-a[0]))
        if xs and min(xs)<max(xs):
            left,right=math.floor(min(xs))-1,math.ceil(max(xs))+1
            rows.append(dict(y=y+.5,left=left,right=right,a=fluid(left,y),b=fluid(right,y),valid=True))
        else: rows.append(dict(y=y+.5,valid=False))
    for i,row in enumerate(rows):
        if row["valid"]: continue
        nearest=None
        for distance in range(1,4):
            if i-distance>=0 and rows[i-distance]["valid"]: nearest=rows[i-distance];break
            if i+distance<count and rows[i+distance]["valid"]: nearest=rows[i+distance];break
        if nearest is not None:
            row.update(left=nearest["left"],right=nearest["right"],valid=True)
            row.update(a=fluid(row["left"],first+i),b=fluid(row["right"],first+i))
    return rows


def row_linear(row,x,position):
    """a+b*x in COM-relative x for one clamped row segment."""
    if not row["valid"]: return 0.0,0.0
    left,right=row["left"]-position[0],row["right"]-position[0]
    if x<=left: return row["a"],0.0
    if x>=right: return row["b"],0.0
    slope=(row["b"]-row["a"])/max(1.0,right-left)
    return row["a"]-slope*left,slope


def wet_at(rows,point,position):
    x,y=point;offset=y+position[1]-rows[0]["y"]
    index=math.floor(offset);t=offset-index;values=[]
    for i in (index,index+1):
        if 0<=i<len(rows): a,b=row_linear(rows[i],x,position);values.append(a+b*x)
        else: values.append(0.0)
    return values[0]*(1-t)+values[1]*t


def exact_field(rectangles,angle,position,rows):
    area=moment_x=0.0;pieces=strips=0
    for rectangle in rectangles:
        poly=flat.polygon(rectangle,angle)
        for row0,row1 in zip(rows,rows[1:]):
            y0,y1=row0["y"]-position[1],row1["y"]-position[1]
            band=clip(clip(poly,1,y0,True),1,y1,False)
            if len(band)<3 or abs(monomial(band,0,0))<1e-13: continue
            strips+=1;xmin,xmax=min(x for x,_ in band),max(x for x,_ in band)
            splits={xmin,xmax}
            for row in (row0,row1):
                if row["valid"]:
                    splits.update(x-position[0] for x in (row["left"],row["right"]) if xmin<x-position[0]<xmax)
            splits=sorted(splits)
            for x0,x1 in zip(splits,splits[1:]):
                piece=clip(clip(band,0,x0,True),0,x1,False)
                if len(piece)<3 or abs(monomial(piece,0,0))<1e-13: continue
                pieces+=1;a0,b0=row_linear(row0,(x0+x1)/2,position);a1,b1=row_linear(row1,(x0+x1)/2,position)
                da,db=(a1-a0)/(y1-y0),(b1-b0)/(y1-y0)
                coefficients={(0,0):a0-y0*da,(1,0):b0-y0*db,(0,1):da,(1,1):db}
                for (p,q),coefficient in coefficients.items():
                    if coefficient:
                        area+=coefficient*monomial(piece,p,q)
                        moment_x+=coefficient*monomial(piece,p+1,q)
    return flat.wrench(area,moment_x,polygon_pieces=pieces,row_strips=strips)


def midpoint_field(rectangles,angle,position,rows,spacing=2):
    area=moment=0.0;nodes=0;c,s=math.cos(angle),math.sin(angle)
    for ox,oy,width,height in rectangles:
        nx,ny=math.ceil(width/spacing),math.ceil(height/spacing);dx,dy=width/nx,height/ny
        for iy in range(ny):
            for ix in range(nx):
                lx,ly=ox-width/2+(ix+.5)*dx,oy-height/2+(iy+.5)*dy
                x,y=c*lx-s*ly,s*lx+c*ly
                quantity=dx*dy*wet_at(rows,(x,y),position)
                area+=quantity;moment+=x*quantity;nodes+=1
    return flat.wrench(area,moment,nodes=nodes)


def fluid_profile(name):
    def fluid(x,y):
        if name=="flat": return float(y>=96)
        if name=="right_wall": return float(y>=96 and not (x==141 and 110<=y<130))
        if name=="left_wall": return float(y>=96 and not (x==115 and 110<=y<130))
        if name=="stepped_surface": return float(y>=96+(2 if x>=128 else -2))
        if name=="partial_cells": return round(255*flat.clamp((y-92)/8+.15*math.sin(x*.17),0,1))/255
        raise ValueError(name)
    return fluid


def run():
    results=[];checks=[]
    rect=flat.polygon((2,3,4,6),0)
    for p,q in [(0,0),(1,0),(0,1),(2,0),(1,1),(2,1)]:
        expected=4**(p+1)/(p+1)*6**(q+1)/(q+1);observed=monomial(rect,p,q)
        checks.append(dict(check="rectangle_monomial",p=p,q=q,error=observed-expected,passed=abs(observed-expected)<1e-10))
    for profile in ["flat","stepped_surface","partial_cells"]:
        for angle in [0,.3,math.pi/4]:
            for phase in [0,.5]:
                position=(128,96+phase);reference=None
                for cover,rectangles in flat.COVERS.items():
                    rows=build_rows(rectangles,angle,position,fluid_profile(profile))
                    exact=exact_field(rectangles,angle,position,rows);sampled=midpoint_field(rectangles,angle,position,rows)
                    if reference is None: reference=exact
                    da=exact["area"]-reference["area"];dm=exact["first_moment_x"]-reference["first_moment_x"]
                    checks.append(dict(check="general_field_cover_additivity",profile=profile,angle=angle,phase=phase,cover=cover,
                        area_error=da,moment_error=dm,passed=abs(da)<1e-8 and abs(dm)<1e-7))
                    if profile=="flat":
                        oracle=flat.exact(rectangles,angle,phase,"ramp")
                        checks.append(dict(check="independent_flat_ramp",cover=cover,angle=angle,phase=phase,
                            passed=abs(exact["area"]-oracle["area"])<1e-8 and abs(exact["first_moment_x"]-oracle["first_moment_x"])<1e-7))
                    results.append(dict(profile=profile,cover=cover,angle=angle,position=position,rectangles=rectangles,
                        row_count=len(rows),exact=exact,sampled=sampled,area_quadrature_error=sampled["area"]-exact["area"],
                        torque_quadrature_error=sampled["buoyancy_torque"]-exact["buoyancy_torque"],
                        exact_area_delta_from_single=da,exact_moment_delta_from_single=dm))
    for profile in ["flat","right_wall","left_wall"]:
        rectangles=flat.COVERS["single"];position=(128,120);rows=build_rows(rectangles,0,position,fluid_profile(profile))
        results.append(dict(profile=profile,cover="single",angle=0,position=position,rectangles=rectangles,
            row_count=len(rows),exact=exact_field(rectangles,0,position,rows),sampled=midpoint_field(rectangles,0,position,rows),
            purpose="Exact integration deliberately retains any reconstructed-field bias"))
    return results,checks


def main():
    parser=argparse.ArgumentParser(description=__doc__);parser.add_argument("--output",type=pathlib.Path,required=True)
    args=parser.parse_args();args.output.mkdir(parents=True,exist_ok=False)
    results,checks=run();source=pathlib.Path(__file__).read_bytes()
    metadata=dict(schema="rr002.row-field-integration.v1",classification="executed mathematical research model; no native World or Rapier",
        source_donor=flat.DONOR,sampler_blob=flat.SAMPLER_BLOB,source_sha256=hashlib.sha256(source).hexdigest(),
        flat_model_sha256=hashlib.sha256(pathlib.Path(flat.__file__).read_bytes()).hexdigest(),runtime=platform.python_version(),host=platform.platform(),
        recorded_utc=datetime.datetime.now(datetime.timezone.utc).isoformat(),result_count=len(results),check_count=len(checks),passed=all(c["passed"] for c in checks),
        limitations=["Buoyancy volume/first moment only; no drag integration","Exactness is for the reconstructed field, not physical pressure",
            "Synthetic stepped/partial fields are deterministic observations, not evolved fluid states","No native throughput claim",
            "Nonoverlapping solid rectangles only; no sealed-air displacement"])
    (args.output/"row-field-integration.py").write_bytes(source)
    (args.output/"integration-model.py").write_bytes(pathlib.Path(flat.__file__).read_bytes())
    (args.output/"row-field-results.jsonl").write_text("".join(json.dumps(r,sort_keys=True)+"\n" for r in results))
    for name,value in [("row-field-checks.json",checks),("row-field-metadata.json",metadata)]:
        (args.output/name).write_text(json.dumps(value,indent=2,sort_keys=True)+"\n")
    print(json.dumps(metadata));return 0 if metadata["passed"] else 1


if __name__=="__main__": raise SystemExit(main())
