"""Deterministic native geometry workloads; masks, not names, are identities."""
import hashlib
import random
from fixture_geometry import fixture

SEED = 20261130


def fixtures():
    rng = random.Random(SEED)
    values = []
    def add(name, width, height, occupied, cap=512, scope="within_attached_M4_storage_bounds"):
        mask = [[bool(occupied(x,y)) for x in range(width)] for y in range(height)]
        cells = [(x,y) for y in range(height) for x in range(width) if mask[y][x]]
        # Deterministic local32-cell edit near the occupied region's centre.
        cx = sum(x for x,y in cells)/len(cells)
        cy = sum(y for x,y in cells)/len(cells)
        removed = sorted(cells,key=lambda p:((p[0]-cx)**2+(p[1]-cy)**2,p[1],p[0]))[:32]
        values.append({"id":name,"width":width,"height":height,"mask":mask,
            "erases":[y*width+x for x,y in removed],"shape_cap":cap,"scope":scope,
            "max_area":max(16384,width*height),"max_total_area":65536,"max_shards":16,
            "mask_sha256":hashlib.sha256(bytes(int(v) for row in mask for v in row)).hexdigest()})
    add("solid64",64,64,lambda x,y:True)
    add("same4096cells_in128bbox",128,128,lambda x,y:32 <= x < 96 and 32 <= y < 96)
    add("same4096cells_in256bbox",256,256,lambda x,y:96 <= x < 160 and 96 <= y < 160,
        scope="prospective_storage_variant_exceeds_attached_M4_area")
    add("frame64_thickness2",64,64,lambda x,y:x < 2 or y < 2 or x >= 62 or y >= 62)
    add("vertical_comb64",64,64,lambda x,y:y < 2 or x % 4 < 2)
    add("horizontal_comb64",64,64,lambda x,y:x < 2 or y % 4 < 2)
    add("perforated_plate64",64,64,lambda x,y:not (x % 8 in [3,4] and y % 8 in [3,4]))
    add("staircase64",64,64,lambda x,y:x <= y)
    add("separated256islands",64,64,lambda x,y:x % 4 < 2 and y % 4 < 2)
    add("checkerboard_cap512",64,64,lambda x,y:(x+y) % 2 == 0)
    add("checkerboard_storage_cap4096",64,64,lambda x,y:(x+y) % 2 == 0,4096,
        "prospective_storage_variant_exceeds_attached_M4_shape_cap")
    corroded = [[rng.random() < .68 for x in range(64)] for y in range(64)]
    add("corroded64_seed20261130",64,64,lambda x,y:corroded[y][x])
    add("canonical_connected_perforated512",64,32,lambda x,y:not (y % 2 and x % 2 and 1 <= x < 60))
    # This fixture's single corner edit exactly matches the real-Rapier case.
    values[-1]["erases"] = [0]
    expected, changed, dimensions = fixture(512,"canonical_perforated")
    values[-1]["expected_cover"] = expected
    values[-1]["expected_changed_cover"] = changed
    add("canonical_perforated512_batch32",64,32,lambda x,y:not (y % 2 and x % 2 and 1 <= x < 60))
    return values
