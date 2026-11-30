#!/usr/bin/env python3
"""RR002 exact polygon integration versus Pixelboats midpoint quadrature.

Research-only model: no native World, Godot or Rapier. Open, unoccluded, full-cell
flat Water specializes donor row interpolation to clamp(y-waterline+0.5,0,1).
The exact ramp integral tests quadrature independently of that reconstruction.
"""
from __future__ import annotations
import argparse, datetime, hashlib, json, math, pathlib, platform

DONOR = "59913b22bfd2bd653718c95fc203d3cb18967d03"
SAMPLER_BLOB = "63a1de6eb26490a3d0005c0a03c6c1f99fb99c8f"
COVERS = {
    "single": [(0,0,24,12)],
    "horizontal_1_11": [(0,-5.5,24,1),(0,.5,24,11)],
    "horizontal_3_9": [(0,-4.5,24,3),(0,1.5,24,9)],
    "vertical_1_23": [(-11.5,0,1,12),(.5,0,23,12)],
}

def clamp(value, low, high):
    return min(high,max(low,value))

def polygon(rect, angle):
    x,y,w,h=rect
    c,s=math.cos(angle),math.sin(angle)
    return [(c*(x+sx*w/2)-s*(y+sy*h/2),s*(x+sx*w/2)+c*(y+sy*h/2))
            for sx,sy in [(-1,-1),(1,-1),(1,1),(-1,1)]]

def below(poly, cut):
    output=[]
    for a,b in zip(poly,poly[1:]+poly[:1]):
        ain,bin_=a[1]>=cut,b[1]>=cut
        if ain: output.append(a)
        if ain != bin_:
            fraction=(cut-a[1])/(b[1]-a[1])
            output.append((a[0]+fraction*(b[0]-a[0]),cut))
    return output

def moments(poly):
    area=mx=my=mxy=0.0
    for (x,y),(xx,yy) in zip(poly,poly[1:]+poly[:1]):
        k=x*yy-xx*y
        area+=k/2
        mx+=(x+xx)*k/6
        my+=(y+yy)*k/6
        mxy+=(2*x*y+x*yy+xx*y+2*xx*yy)*k/24
    return area,mx,my,mxy

def wrench(area, moment, **extra):
    return dict(area=area,first_moment_x=moment,buoyancy_impulse_y=-.02*156/60*area,
                buoyancy_torque=-.02*156/60*moment,**extra)

def exact(rectangles,angle,phase,field):
    area=mx=0.0
    for rect in rectangles:
        p=polygon(rect,angle)
        if field == "step":
            a,x,_,_=moments(below(p,-phase));area+=a;mx+=x
        else:
            lo,hi=-phase-.5,-phase+.5
            a,x,y,xy=moments(below(p,lo))
            b,xx,yy,xxyy=moments(below(p,hi))
            area+=b+(y-yy-lo*(a-b))/(hi-lo)
            mx+=xx+(xy-xxyy-lo*(x-xx))/(hi-lo)
    return wrench(area,mx)

def midpoint(rectangles,angle,phase,spacing):
    area=mx=0.0;nodes=0
    c,s=math.cos(angle),math.sin(angle)
    for ox,oy,w,h in rectangles:
        nx,ny=max(1,math.ceil(w/spacing)),max(1,math.ceil(h/spacing))
        dx,dy=w/nx,h/ny
        for iy in range(ny):
            for ix in range(nx):
                lx,ly=ox-w/2+(ix+.5)*dx,oy-h/2+(iy+.5)*dy
                x,y=c*lx-s*ly,s*lx+c*ly
                sample=dx*dy*clamp(y+phase+.5,0,1)
                area+=sample;mx+=x*sample;nodes+=1
    return wrench(area,mx,nodes=nodes)

def run():
    rows=[];checks=[]
    for phase in [-7,-6,-5,-1,0,.25,.5,1,5,6,7]:
        actual=exact(COVERS["single"],0,phase,"step")["area"]
        expected=24*clamp(6+phase,0,12)
        checks.append(dict(check="axis_step_oracle",phase=phase,error=actual-expected,passed=abs(actual-expected)<1e-10))
    m=moments(polygon((2,3,4,6),0))
    checks.append(dict(check="rectangular_moments",actual=m,passed=max(abs(a-b) for a,b in zip(m,(24,48,72,144)))<1e-12))
    for width in [8,24,64,128]:
        for angle in [0,.1,.3,math.pi/4]:
            for phase in [0,.25,.5,.75]:
                for spacing in [2,1,.5]:
                    rects=[(0,0,width,12)]
                    step,ramp,q=exact(rects,angle,phase,"step"),exact(rects,angle,phase,"ramp"),midpoint(rects,angle,phase,spacing)
                    rows.append(dict(family="error_decomposition",width=width,height=12,angle=angle,phase=phase,spacing=spacing,
                        step=step,ramp=ramp,sampled=q,
                        area_quadrature_error=q["area"]-ramp["area"],area_reconstruction_error=ramp["area"]-step["area"],
                        area_total_error=q["area"]-step["area"],
                        torque_quadrature_error=q["buoyancy_torque"]-ramp["buoyancy_torque"],
                        torque_reconstruction_error=ramp["buoyancy_torque"]-step["buoyancy_torque"],
                        torque_total_error=q["buoyancy_torque"]-step["buoyancy_torque"]))
    for angle in [0,.3,math.pi/4]:
        for phase in [0,.25,.5,.75]:
            reference=exact(COVERS["single"],angle,phase,"ramp")
            sampled_reference=midpoint(COVERS["single"],angle,phase,2)
            for name,rects in COVERS.items():
                e,q=exact(rects,angle,phase,"ramp"),midpoint(rects,angle,phase,2)
                mirror=exact(rects,-angle,phase,"ramp")
                delta=e["area"]-reference["area"]
                moment_delta=e["first_moment_x"]-reference["first_moment_x"]
                checks.append(dict(check="exact_cover_additivity",cover=name,angle=angle,phase=phase,
                    area_error=delta,moment_error=moment_delta,passed=abs(delta)<1e-9 and abs(moment_delta)<1e-8))
                checks.append(dict(check="exact_mirror_symmetry",cover=name,angle=angle,phase=phase,
                    passed=abs(e["area"]-mirror["area"])<1e-9 and abs(e["first_moment_x"]+mirror["first_moment_x"])<1e-8))
                rows.append(dict(family="cover_invariance",cover=name,rectangles=rects,angle=angle,phase=phase,
                    geometric_area=288,mass=3.5,inertia=210,com=[0,0],sampled=q,exact_ramp=e,
                    exact_area_delta_from_single=delta,exact_torque_delta_from_single=e["buoyancy_torque"]-reference["buoyancy_torque"],
                    sampled_area_delta_from_single=q["area"]-sampled_reference["area"],
                    sampled_torque_delta_from_single=q["buoyancy_torque"]-sampled_reference["buoyancy_torque"]))
    summary=[]
    for spacing in [2,1,.5]:
        selected=[r for r in rows if r["family"]=="error_decomposition" and r["spacing"]==spacing]
        maxima={"max_abs_"+key:max(abs(r[key]) for r in selected) for key in
            ["area_quadrature_error","area_reconstruction_error","area_total_error","torque_quadrature_error","torque_reconstruction_error","torque_total_error"]}
        summary.append(dict(spacing=spacing,max_volume_nodes=max(r["sampled"]["nodes"] for r in selected),**maxima))
    return rows,checks,summary

def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("--output",required=True,type=pathlib.Path)
    args=parser.parse_args();args.output.mkdir(parents=True,exist_ok=False)
    source=pathlib.Path(__file__).read_bytes()
    rows,checks,summary=run()
    metadata=dict(schema="rr002.hydro-integration-model.v1",classification="executed mathematical model; no native/Godot/Rapier",
        source_sha256=hashlib.sha256(source).hexdigest(),source_donor=DONOR,sampler_blob=SAMPLER_BLOB,
        runtime=platform.python_version(),host=platform.platform(),recorded_utc=datetime.datetime.now(datetime.timezone.utc).isoformat(),
        result_count=len(rows),check_count=len(checks),passed=all(c["passed"] for c in checks),
        limitations=["No material evolution","No contact or rigid-body solver","No throughput measurement","Ramp oracle valid only for open flat full-cell Water"])
    (args.output/"integration-model.py").write_bytes(source)
    (args.output/"integration-results.jsonl").write_text("".join(json.dumps(r,sort_keys=True)+"\n" for r in rows))
    for name,data in [("integration-checks.json",checks),("integration-summary.json",summary),("integration-metadata.json",metadata)]:
        (args.output/name).write_text(json.dumps(data,indent=2,sort_keys=True)+"\n")
    print(json.dumps(metadata));print(json.dumps(summary))
    return 0 if metadata["passed"] else 1

if __name__=="__main__":
    raise SystemExit(main())
