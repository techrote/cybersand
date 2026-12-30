"""Glasshouse • two independent hoists. Regenerate the editable Workbench start."""
import json
from kit import (Map, Path, write, ID, ibeam, lampstrip, lattice, conduit, valve, bolt,
                 SOOT, DEEP, MATTE, SCORED, EDGE, AM, CY, HAZ, KILN, PANE,
                 MOSS, GRATE, TAR, SILVER, LG, LED)


def make():
    m = Map("glasshouse", "Glasshouse · Twin hoists", 768, 512)
    m.view = [0, 0, 768, 432]
    m.fog, m.par = .13, .08
    m.lighting = dict(ambient=.76, shadow=.7, relief=.9)
    m.about = "A/D along the lower gallery. Cut amber ties 1 and 2. Lab → inspect the catch or release a green bond."
    p, d, b, f = m.P, m.D, m.B, m.F
    f.rect(0, 0, 768, 512, 'obsidian')
    for x in range(0, 768, 48):
        f.rect(x, 46, 46, 372, 'dark-glass')
        for y in range(58, 410, 22):
            f.rect(x+6, y, 35, 1, 'blue-conifer')
    # Recessed glazing. Conduits and numbered plates all sit behind Play.
    for x, mark in [(16, "01"), (392, "02")]:
        b.rect(x, 16, 360, 396, SOOT).rect(x+12, 26, 336, 365, KILN)
        for i in range(4):
            q = x+21+81*i
            b.rect(q, 64, 75, 168, MATTE).rect(q+3, 67, 69, 162, PANE)
            for h in range(78, 225, 15):
                b.rect(q+5, h, 65, 2, 'blue-conifer')
            for h in [73, 154, 220]:
                b.rect(q, h, 75, 4, SCORED)
            b.rect(q+35, 67, 3, 160, MATTE)
            for k in range(8):
                b.ell(q+5+9*k, 218, 5, 3+(k*k+q)%17, MOSS)
        b.rect(x+14, 266, 332, 129, MATTE)
        for q in range(x+22, x+320, 50):
            b.rect(q, 272, 44, 108, PANE).rect(q+2, 274, 40, 4, 'mangrove-tree')
            b.rect(q+4, 281, 34, 88, 'obsidian')
            for h in range(288, 363, 10):
                b.rect(q+6, h, 30, 2, 'wrought-iron')
        lattice(b, x+9, 266, x+351, 266, 18, SCORED, 2, 3)
        d.rect(x+14, 63, 58, 34, MATTE)
        d.text(x+20, 68, mark, CY, 3)
        lampstrip(d, x+18, 99, 51, CY)
        for q in [x+8, x+349]:
            conduit(d, [(q, 52), (q, 294), (q+9, 303), (q+9, 340)], 5)
            valve(d, q, 190)
        for q in range(x+36, x+340, 80):
            lampstrip(d, q, 290, 28, LG)
        d.rect(x+34, 318, 286, 4, GRATE)
        d.rect(x+34, 323, 286, 2, 'bronze')
        for q in range(x+38, x+316, 24):
            d.rect(q, 325, 3, 58, SCORED)
    # The open service level has no Play posts. The striped bulkhead at
    # the east exit is deliberately solid, unlike the fluted door frame.
    p.rect(0, 384, 768, 128, DEEP)
    ibeam(p, 0, 384, 768, 16, EDGE, SCORED)
    p.rect(0, 0, 16, 384, MATTE).rect(736, 256, 32, 128, MATTE)
    p.rect(736, 286, 5, 98, HAZ)
    for q in range(28, 722, 42):
        p.rect(q, 391, 18, 2, CY)
    d.rect(317, 298, 132, 86, 'obsidian')
    d.rect(315, 295, 136, 9, MATTE).rect(318, 298, 130, 2, CY)
    d.rect(318, 304, 7, 80, EDGE).rect(442, 304, 7, 80, EDGE)
    d.text(337, 306, "B", LED, 2)
    d.line([(402, 343), (425, 343), (417, 335)], CY, 3)
    d.line([(425, 343), (417, 351)], CY, 3)
    d.text(628, 342, "LOCK", AM, 2)
    # The hanging decks have no lateral or downward contact. Their ties
    # go to the ceiling. The live gold/green links are drawn by the owner.
    p.rect(0, 0, 768, 48, MATTE)
    ibeam(p, 0, 32, 768, 16, EDGE, SCORED)
    for q in [128, 240, 464, 616]:
        p.rect(q-8, 48, 16, 8, EDGE)
        p.rect(q-5, 49, 10, 2, HAZ)
    for left, width in [(104, 160), (424, 80), (576, 80)]:
        ibeam(p, left, 120, width, 16, EDGE, SCORED, 12)
        p.rect(left+2, 126, width-4, 3, HAZ)
        for q in range(left+6, left+width-4, 12):
            bolt(p, q, 131)
    for q, mark in [(128, "1"), (240, "2")]:
        d.text(q+10, 78, mark, AM, 2)
    # The left receiver has a replaceable middle span bolted to the hull.
    # Keep the same timber stock across both seams and the silver markings.
    # The amber tabs are behind Play. Only the marked Play cells are fixed.
    for q in (48, 304, 392, 720):
        p.rect(q, 240, 16, 24, EDGE).rect(q+2, 242, 12, 3, HAZ)
    p.rect(64, 248, 240, 8, TAR)
    p.rect(408, 248, 312, 8, TAR)
    rivets = (136, 232)
    for x in rivets:
        p.rect(x-2, 250, 4, 4, SILVER)
        d.rect(x-5, 244, 10, 16, MATTE).rect(x-3, 245, 6, 2, AM)
    for x in (88, 280):
        d.rect(x-1, 246, 2, 12, AM)
    for q in range(70, 708, 16):
        if 300 <= q <= 410: continue
        d.rect(q, 258, 8, 2, AM)
    d.text(148, 274, "CATCH", AM, 2)
    d.text(505, 274, "TRANSFER", CY, 2)
    m.actor("acrobat", 284, 364)
    m.ride("gyrocube", "Roll through the service gallery under the hoists.")
    m.step("East exit", 660, 330, 72, 54, "Walk right behind the column. The striped bulkhead blocks the exit.")

    def region(key, box, fixed=True, **values):
        return dict(id=key, box=box, fixed=fixed, **values)

    def tie(key, x):
        return dict(id=key, a=[x, 53], b=[x, 121], ma=int(p.a[53, x]) & 255,
                    mb=int(p.a[121, x]) & 255, strength=40.)

    def front(key, box, stock, physical=False, bonds=(), **values):
        return dict(id=key, box=box, material=ID[stock], joins=list(bonds), physical=physical, **values)

    doc = dict(version=1, defaults={}, materials=[],
               regions=[region("crown", [0, 32, 768, 24]),
                        region("slab", [104, 120, 160, 16], False, strength=10.),
                        region("cartridge", [88, 248, 192, 8], False, transfer=0.),
                        region("catch", [64, 248, 240, 8], False, bending=.025, impact_threshold=260.),
                        *[region(f"rivet-{x}", [x-2, 250, 4, 4]) for x in rivets],
                        region("receiver", [408, 248, 312, 8], False, impact_threshold=55., strength=.45),
                        *[region(f"socket-{x}", [x, 240, 16, 24], bending=.025) for x in (48, 304, 392, 720)]],
               joins=[tie("west", 128), tie("east", 240), tie("sling", 464), tie("crane", 616)],
               foreground=[front("door", [363, 304, 28, 80], "painted-steel"),
                           front("sign", [302, 105, 48, 12], "brass-panel", True, mass=2.),
                           front("suspender", [446, 70, 36, 17], "painted-steel", False, ["sling"]),
                           front("gantry", [567, 73, 98, 15], "steel-plate", True, ["crane"], mass=2.),
                           front("shutter", [680, 101, 35, 14], "brass-panel")])
    return m, doc


if __name__ == "__main__":
    folder = Path(__file__).resolve().parents[2]/"godot/data/exemplar_maps"
    scene, structures = make()
    print(write(scene, folder))
    target = folder/"glasshouse.json"
    row = json.loads(target.read_text("utf8"))
    row["structures"] = structures
    target.write_text(json.dumps(row, separators=(",", ":"))+"\n", "utf8", newline="\n")
