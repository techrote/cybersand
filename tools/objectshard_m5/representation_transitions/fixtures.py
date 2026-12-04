"""M5 common fixture registration v1: deterministic, candidate-neutral, NOT_RUN."""
import json, math
SIZES=(1,2,4,8,16,17,32,64)
MATERIALS=(("Wood",7),("RedBrick",43),("SteelPlate",62))
MOTIONS=(
    ("rest",[0,0],0,0),
    ("falling",[0,8],0,0),
    ("horizontal",[12,0],0,0),
    ("parent_translation",[5,-3],0,0),
    ("parent_rotation",[4,-7],2,0.35),
)
TERRAINS=("floor","wall","steps","granular","obstructed_destination")
WORKERS=(1,2,4,6)
SEGMENTS=(1,2,4,8,16)

def geometries(n):
    if n==1:
        yield "single",[(0,0)]
        return
    w=math.ceil(math.sqrt(n))
    yield "compact",[(i%w,i//w) for i in range(n)]
    yield "splinter",[(i,0) for i in range(n)]
    if n>=4:
        a=(n+1)//2
        yield "L",[(i,0) for i in range(a)]+[(0,i) for i in range(1,n-a+1)]
        # Connected comb: horizontal base plus alternating upper/lower teeth.
        base=(n+1)//2
        yield "irregular",[(i,1) for i in range(base)]+[(i,0 if i%2==0 else 2) for i in range(n-base)]

def cases():
    idx=0
    for n in SIZES:
        for shape,coords in geometries(n):
            for material,mid in MATERIALS:
                for motion,velocity,omega,angle in MOTIONS:
                    # Frozen fractional design: terrain and scheduling are
                    # independently balanced across the case ordinal, not full Cartesian.
                    terrain=TERRAINS[(idx+idx//5)%5]
                    worker=WORKERS[(idx//5)%4]
                    seg=SEGMENTS[(idx//20)%5]
                    position=[64,32]
                    extent=[max(x for x,y in coords)+1,max(y for x,y in coords)+1]
                    blocked=[64,32] if terrain=="obstructed_destination" else None
                    parent_com=[64.5,32.5]
                    if motion.startswith("parent_"):
                        parent_com=[60.5,29.5]
                    local_com=[sum(x+0.5 for x,y in coords)/n,sum(y+0.5 for x,y in coords)/n]
                    ca,sa=math.cos(angle),math.sin(angle)
                    child_com=[position[0]+ca*local_com[0]-sa*local_com[1],position[1]+sa*local_com[0]+ca*local_com[1]]
                    child_velocity=list(velocity)
                    if motion.startswith("parent_"):
                        child_velocity=[velocity[0]-omega*(child_com[1]-parent_com[1]),velocity[1]+omega*(child_com[0]-parent_com[0])]
                    # Terrain specifications are authored in World lattice coordinates.
                    # For granular beds, fill rectangles with Sand (native material 2).
                    regions=[{"material":1,"rect":[0,96,192,1]}]
                    if terrain=="wall": regions.append({"material":1,"rect":[136,0,1,96]})
                    if terrain=="steps":
                        regions.extend({"material":1,"rect":[80+16*k,92-4*k,16,4+4*k]} for k in range(4))
                    if terrain=="granular": regions.append({"material":2,"rect":[0,88,192,8]})
                    yield {
                        "case_id":f"M5-v1-{idx+1:04d}-{n}-{shape}-{mid}-{motion}",
                        "status":"NOT_RUN","domain":"comparison",
                        "material":material,"material_id":mid,"occupied_cells":n,
                        "cells":[{"id":str(i+1),"x":x,"y":y,"material":mid,
                                  "state_a":0,"state_b":0,"temperature":200,
                                  "role":"structural","incarnation":1,"birth":0,"due":1}
                                 for i,(x,y) in enumerate(coords)],
                        "shape":shape,"extent":extent,"storage_origin":position,
                        "angle_rad":angle,"motion":motion,"initial_com_world":child_com,"velocity_cells_s":child_velocity,
                        "omega_rad_s":omega,"parent_com_world":parent_com,
                        "parent_velocity_cells_s":velocity,"parent_omega_rad_s":omega,
                        "terrain":terrain,"terrain_regions":regions,"blocked_deposition_cell":blocked,
                        "world_region":[0,0,192,128],"gravity_cells_s2":[0,60],
                        "native_workers":worker,"segments_per_interval":seg,
                        "native_intervals":120,"duration_s":2,
                        "mass_policy":"unit-square-structural-v1","fixture_revision":1,
                    }
                    idx+=1

if __name__=="__main__":
    fixtures=list(cases())
    assert len(fixtures)==len({c["case_id"] for c in fixtures})==405
    for f in fixtures:
        pts={(c["x"],c["y"]) for c in f["cells"]}
        assert len(pts)==f["occupied_cells"]
        frontier=[next(iter(pts))]; seen=set(frontier)
        while frontier:
            x,y=frontier.pop()
            for p in ((x+1,y),(x-1,y),(x,y+1),(x,y-1)):
                if p in pts and p not in seen:
                    seen.add(p);frontier.append(p)
        assert seen==pts
    print(json.dumps({"schema":"cybersand.m5.fixture.v1","cases":fixtures},sort_keys=True,separators=(",",":")))
