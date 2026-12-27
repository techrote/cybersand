"""Saltline pump station. Editable source for the Art review drawer and the map."""
from pathlib import Path
import json
import math
from kit import Plane, rects

OUTPUT = Path(__file__).resolve().parents[2] / 'godot/data/service_art.json'
SIZE = (88, 56)
BRIEF = dict(role="Saltline bypass pump", size=SIZE, plane="scripted",
             orientation="inlet west, outlet east", sockets=[[0, 27], [87, 27]],
             clearance="keep all work behind the walking plane",
             protect=[[0, 24, 4, 8], [84, 24, 4, 8]],
             vary="Impeller pitch, bezel metal and gauge. Keep pipe centres and outline.")


def parts(repaired):
    """Each component has its own material plane. Zero is transparent."""
    case, wheel, meter = (Plane(*SIZE) for _ in range(3))
    dark, grey, bright = 'wrought-iron', 'steel-plate', 'aluminium-panel'
    brass, copper, cyan = 'brass-panel', 'copper', 'neon-cyan'
    case.rect(0, 24, 88, 8, copper).rect(0, 25, 88, 1, brass)
    for x in (4, 10, 76, 82):
        case.rect(x, 21, 3, 14, grey).rect(x, 21, 1, 12, bright)
    case.poly([(12, 49), (23, 10), (67, 10), (76, 49)], grey)
    case.rect(8, 49, 72, 5, dark).rect(9, 49, 70, 1, bright)
    case.rect(52, 11, 19, 36, dark).rect(55, 13, 14, 31, 'painted-steel')
    for x in (14, 70):
        case.rect(x, 50, 3, 2, brass)
    for r, stock in [(24, dark), (22, copper), (20, brass), (18, grey), (16, dark)]:
        wheel.ell(34, 26, r, r, stock)
    for k in range(8):
        a = k * math.pi / 4
        def xy(r, tilt=0):
            return (34 + r * math.cos(a+tilt), 26 + r * math.sin(a+tilt))
        wheel.poly([xy(4), xy(13, .06), xy(15, .46), xy(8, .46)], bright if repaired else brass)
        wheel.line([xy(6), xy(13, .06)], cyan if k % 2 == 0 else grey)
        x, y = xy(21)
        wheel.rect(round(x)-1, round(y)-1, 2, 2, bright)
    wheel.ell(34, 26, 6, 6, brass).ell(34, 26, 4, 4, dark).ell(34, 26, 2, 2, 'neon-amber')
    meter.rect(57, 13, 13, 30, grey).rect(58, 14, 11, 28, dark)
    meter.ell(63, 21, 5, 5, bright).line([(63, 23), (66, 18)], copper, 2)
    for i in range(4):
        meter.rect(60, 29 + 3*i, 7, 2, ('neon-amber' if i == 0 else cyan) if repaired else 'led-white')
    return dict(housing=case, rotor=wheel, gauge=meter)


def place(m, x, y):
    for p in parts(True).values():
        view = m.D.a[y:y+SIZE[1], x:x+SIZE[0]]
        view[p.a != 0] = p.a[p.a != 0]


def adoption(x, y):
    """Map source review by the authoring agent. Human decisions remain separate."""
    original = json.loads(OUTPUT.read_text(encoding="utf8"))[1]
    return dict(asset=original, parts=list(original['parts']), target=[x, y],
                plane="scripted", review="author", locks=[], mode="stamp")


def export():
    versions = []
    for repaired in (False, True):
        versions.append(dict(id="saltline-02" if repaired else "saltline-01", model="OpenAI Codex (GPT-6)",
                             run="material-district-20261227", parent="saltline-01" if repaired else "",
                             brief=BRIEF, settings="8 vanes, cool aluminium and split signal" if repaired else "8 vanes, brass and white signal",
                             parts={name: rects(plane.a) for name, plane in parts(repaired).items()}))
    OUTPUT.write_text(json.dumps(versions, separators=(',', ':'))+'\n', encoding='utf8')


if __name__ == '__main__':
    export()
