"""sheets.py materials    every hard material and finish as a lit patch, so none is chosen from its flat colour"""
import json, sys
from pathlib import Path
sys.path[:0] = [str(Path(__file__).resolve().parents[1]/'exemplar_maps')]
from art import *
def materials(folder):
    m = Map('sheet-salt-materials', 'Salt Choir materials', 2048, 1024, version=2); m.fog = m.par = 0.; m.lighting = dict(ambient=.62, shadow=.6)
    names = [q['name'] for q in MAT[1:] if q['valid'] and q['state'] == 'Solid']+[k for k in m.P.ids if '@' in k]; out = []
    m.F.rect(0, 0, 2048, 1024, 'wall'); m.P.rect(0, 1020, 2048, 4, 'wall')
    for i, n in enumerate(names):
        x, y = 4+(i % 30)*68, 14+(i//30)*66; m.B.rect(x, y, 62, 50, n); out.append((x, y, n))
    m.actor('reference_barrel', 2040, 1010); write(m, folder); return out
def fittings(folder):
    from ship import Map as _; import ship as s
    m = Map('sheet-salt-fittings', 'Salt Choir fittings', 1280, 768, version=2); m.fog, m.par = .2, 0.; m.lighting = dict(ambient=.42, shadow=.8, relief=1., bloom=.35, haze=.12); P, D, B = m.P, m.D, m.B
    s.hull(m, 3); s.infill(m, 0, 0, 1280, 768, 5)
    s.deck(m, [(0, 130), (330, 130), (380, 170), (640, 170), (690, 130), (1280, 130)]); s.deck(m, [(0, 262), (500, 262), (560, 300), (900, 300), (960, 262), (1280, 262)]); s.deck(m, [(0, 400), (1280, 400)]); s.deck(m, [(0, 540), (1280, 540)]); P.rect(0, 720, 1280, 48, s.WELD)
    s.lab(m, 20, 58, 300, 72); s.bench(D, 30, 130, 90); s.glassware(D, 34, 113, 84, 4); s.cabinet(D, 130, 130, 24, 44, s.PALE); s.desk(D, 164, 130, 70, 3); s.hatch(D, 262, 130)
    s.lab(m, 392, 96, 240, 74); s.jars(m, 400, 168, 220, 3)
    s.works(m, 700, 58, 250, 72); s.pump(D, 712, 130); s.manifold(D, 780, 130, 70, 44); s.stores(D, 860, 130, 84, 5)
    s.cell(m, 970, 44, 290, 86); s.still(D, 985, 130, 18, 68); s.domed(m, D, 1015, 130, 74, 56); s.still(D, 1100, 130, 30, 74); s.domed(m, D, 1145, 130, 100, 70, s.PALE)
    s.lab(m, 20, 190, 230, 72); s.arm(D, 60, 262, [(52, 226), (88, 214), (100, 236)]); s.arm(D, 190, 262, [(198, 224), (160, 212), (146, 236)]); s.bench(D, 92, 262, 66)
    s.works(m, 270, 190, 220, 72); s.mill(D, 280, 262); s.mill(D, 350, 262, 76, 52); s.bottles(D, 438, 262)
    s.lift(m, 590, 311, 540, [400, 520]); s.louvre(m, 660, 200, 40, 30); s.louvre(m, 660, 240, 40, 30)
    for i, (r, w) in enumerate(((s.STEEL, 26), (s.COPPER, 20), (s.BRASS, 12), (s.PALE, 16), (s.RUST, 22), (s.DARK, 18), (s.GLOW, 20))): s.tube(D, [(720+i*34, 172), (720+i*34, 230+i*6), (760+i*34, 270+i*4), (760+i*34, 296)], w, r, collar=44)
    s.trunk(D, [(990, 145), (1060, 200), (1060, 245), (1180, 245), (1250, 180), (1280, 180)], 34)
    s.blastdoor(m, 60, 540, 150, 100); s.crane(D, 250, 460, 420, 340, 60); s.ball(P, 340, 512, 40, 28); s.post(P, 470, 411, 540); s.knee(P, 470, 411, 30, -1); s.truss(P, 484, 590, 411)
    s.bezel(B, 700, 412, 380, 128, 40, 16, s.STEEL); s.cell(m, 716, 428, 348, 96); s.bezel(D, 700, 412, 380, 128, 40, 12, s.RUST); s.domed(m, D, 760, 530, 110, 76); s.still(D, 960, 530, 60, 86); s.rack(D, 1100, 540); s.ladder(D, 1170, 411, 540); s.cables(D, [(1190, 411), (1190, 470), (1270, 470)], 5)
    for i, n in enumerate(['acid', 'toxic-sludge', 'uranium-glass', 'water', 'brine', 'lava', 'molten-glass', 'steam', 'phosphor-panel', 'lumen-coral', 'lantern-bloom', 'neon-amber', 'led-white', 'neon-cyan', 'neon-magenta', 'resin', 'nano-feed', 'morph-gel', 'mercury', 'foam', 'oil', 'fan-coral', 'tower-fungus', 'living-lattice', 'mycelium']): D.rect(14+i*50, 600, 34, 50, n)
    for i, n in enumerate(['gold-leaf', 'sulfur-block', 'brass-panel', 'bronze', 'oil-wick', 'neon-amber', 'filings-grate@alloy-grill', s.HAZ, 'hazard-stripe', 'cardboard', 'enamel-steel@enamel-cream', 'gypsum-board', 'steel-plate@steel-pale', 'signal-lamp@lamp-cage']):
        for j, t in enumerate((1, 2, 4)): D.rect(14+i*88, 664+j*10, 76, t, n)
    write(m, folder)
def plants(folder):
    import ship as s, flora; globals().update({k: v for k, v in vars(flora).items() if not k.startswith("_")})
    m = Map('sheet-salt-plants', 'Salt Choir plants', 1280, 768, version=2); m.fog, m.par = .2, 0.; m.lighting = dict(ambient=.46, shadow=.8, relief=1., bloom=.35, haze=.12, foliage=.9); D, B, P = m.D, m.B, m.P
    s.hull(m); s.infill(m, 0, 0, 1280, 768, 5); [s.deck(m, [(0, y), (1280, y)]) for y in (170, 360, 550)]; P.rect(0, 740, 1280, 28, s.WELD); [s.tubelight(D, x, y, 40, s.AMBER if (x//90+y) % 3 else s.WHITE) for y in (4, 182, 372, 562) for x in range(30, 1240, 92)]
    tips = gnarl(P, 90, 170, 130, 4, 14); [clumps(D, x, y, 20, 13, i, LEAF) for i, (x, y) in enumerate(tips)]
    tips = gnarl(P, 290, 170, 140, 9, 15, spread=1.15); [clumps(D, x, y-6, 15, 8, i, LILAC[1:], 8) for i, (x, y) in enumerate(tips)]; wisteria(D, tips, 3)
    s.tube(P, [(480, 170), (476, 110), (484, 70)], 13, OAK); fronds(D, 484, 68, 74, 5); reeds(D, 570, 660, 170, 86, 6); reeds(D, 670, 760, 170, 70, 7, head='straw-bale'); fall(D, 790, 30, 22, 140, 4); pitcher(D, 860, 170, 90, 4); pitcher(D, 910, 170, 66, -4, 2); crop(D, 960, 1080, 20, 96, 4); curtain(D, 1110, 1250, 12, 6, 90, 7, LEAF, 'cloner')
    [orchid(D, x, 360, 58, c, x) for x, c in ((40, 'tower-fungus'), (76, 'tower-fungus'), (130, 'shelf-fungus'), (166, 'shelf-fungus'))]; bush(D, 210, 360, 60, 40, 3, bloom='fan-coral'); bush(D, 290, 360, 60, 54, 4, WET); spikes(D, 400, 360, 40, 1); spikes(D, 470, 360, 30, 1, ('ember-bloom', 'fan-coral', 'quick-match')); cactus(D, 540, 360, 78, 13, 2); cactus(D, 575, 360, 52, 11, 1, None); barrel(D, 610, 360, 14, 'fan-coral'); barrel(D, 640, 360, 10); trays(m, 690, 360, 110, 5, 26, 3); pot(D, 830, 360, 22); pot(D, 856, 360, 16); bed(m, 890, 1010, 360); tufts(D, 896, 1006, 351, 4); D.rect(1040, 346, 180, 14, 'water'); lilies(D, 1040, 1220, 346, 7); moss(m, 0, 1280, 360, 5)
    cap(D, 50, 550, 60, 34, gill='cast-wax'); cap(D, 100, 550, 34, 20, lean=6); [cap(D, x, 550, h, q, ('salt-vine', 'tide-kelp', 'spiral-coral', 'lumen-coral'), ('tide-kelp', 'lumen-coral'), 'lumen-coral') for x, h, q in ((160, 40, 18), (190, 26, 12), (214, 50, 15))]; [cap(D, x, 550, h, q, ('ember-bloom', 'ember-screen', 'shelf-fungus', 'cap-lens' if 0 else 'shelf-fungus'), ('cast-wax', 'cast-wax'), 'straw-bale') for x, h, q in ((260, 30, 18), (290, 44, 14))]; antler(D, 370, 550, 100, 5); antler(D, 460, 550, 50, 6, 'myco-network', 'mycelium', 4, 4); rootring(D, 600, 540, 70, 80, 4); roots(D, 720, 860, 400, 550, 4); [clumps(D, x, 400, 24, 16, x) for x in (760, 800, 830)]; reeds(D, 890, 1000, 550, 60, 3, ('thatch', 'spent-loam', 'straw-bale')); clumps(D, 1060, 500, 36, 24, 5, SILVER); clumps(D, 1140, 510, 30, 24, 6, DEAD); clumps(D, 1210, 510, 34, 28, 8, LUSH)
    write(m, folder)
if __name__ == '__main__':
    out = REPO/'godot/data/exemplar_maps'; print(json.dumps(materials(out)) if sys.argv[1] == 'materials' else globals()[sys.argv[1]](out))
