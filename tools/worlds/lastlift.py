"""Last Lift. Run python tools/worlds/lastlift.py from the checkout."""
from kit import (Map, Path, sky, lattice, ibeam, bolt, lampstrip, rail, conduit, valve,
                 write, SOOT, DEEP, MATTE, SCORED, EDGE, HAZ, OXIDE, AM, CY, LED, KILN)
from overhang import city


def drop_deck(p, x, road, span=144, depth=24, lift=24):
    """A deck inside a socket, borne by one sacrificial timber key."""
    centre = x + span // 2
    p.rect(x, road, span, depth, 0)
    p.rect(centre-4, road+depth-lift, 8, lift, 'oak-timber')
    p.rect(centre-4, road+depth-lift//2-4, 8, 8, AM)
    y = road-lift
    ibeam(p, x+3, y, span-6, depth, EDGE, SCORED, 16)
    p.rect(x+4, y+3, span-8, 4, HAZ)
    for q in range(x+12, x+span-8, 16):
        bolt(p, q, y+depth-7)
    return centre, road+depth-lift//2


def last_lift():
    m = Map('lastlift', 'Last Lift', 768, 512)
    m.view = [0, 65, 768, 432]
    m.fog, m.par = .23, .14
    m.lighting = dict(ambient=.58, relief=1, shadow=.8)
    m.about = 'Test with Breakable. Blast the amber pin under the deck, let it seat, then D to cross to the cyan dock.'
    p, d, b, f = m.P, m.D, m.B, m.F
    sky(f, 0, 405, ('obsidian', 'wrought-iron', 'blue-conifer', 'mangrove-tree', 'giant-redwood'), 33, 9)
    f.ell(520, 172, 49, 49, 'brass-panel').ell(520, 172, 45, 45, 'terracotta-tile')
    city(f, 398, 81, 45, 182, SOOT, (32, 64), .15)
    for x in (28, 660):
        b.rect(x, 158, 83, 222, KILN)
        for y in range(172, 346, 34):
            for q in range(x+7, x+72, 15):
                b.rect(q, y, 10, 23, 'dark-glass').rect(q, y+2, 10, 2, 'bronze')
        conduit(d, [(x+7, 354), (x+7, 257), (x+75, 257), (x+75, 125)])
        valve(d, x+7, 283)
    # The gantry and alignment guides are scenery. Only the key carries the deck.
    for x in (235, 505):
        lattice(b, x, 364, x, 146, 28, MATTE, 3, 5)
        lampstrip(d, x, 174, 28, AM)
        d.rect(x-8, 332, 45, 36, OXIDE).rect(x-6, 335, 41, 4, HAZ)
    lattice(b, 207, 125, 561, 125, 28, MATTE, 3, 5)
    b.rect(287, 143, 194, 48, SOOT)
    d.text(305, 157, 'LAST LIFT', AM, 3)
    for x in (326, 442):
        d.rect(x, 191, 2, 147, MATTE).rect(x-4, 325, 10, 12, OXIDE)
    for x, label, tint in [(129, '01', AM), (584, '02', CY)]:
        rail(d, x-20, 368, 90, tint)
        d.rect(x, 281, 50, 40, MATTE)
        d.text(x+8, 289, label, tint, 3)
        lampstrip(d, x, 323, 50, tint)
    p.rect(0, 368, 768, 144, DEEP).rect(0, 368, 768, 18, SOOT).rect(0, 368, 768, 3, EDGE)
    for x in range(12, 756, 48):
        p.rect(x, 378, 18, 3, CY)
    drop_deck(p, 312, 368)
    for x in (307, 457):
        p.rect(x, 368, 4, 29, HAZ)
    p.rect(274, 399, 220, 77, 0)
    b.rect(263, 394, 250, 89, KILN)
    d.text(316, 429, 'CUT THE PIN', AM, 2)
    d.line([(373, 420), (384, 408), (395, 420)], AM, 3)
    m.actor('pixeltank_scout', 115, 353)
    m.ride('gyrocrate', 'Wind up with Space and roll across the released deck.')
    m.ride('pxf_wisp', 'W lifts. Land on the loose deck before you fly east.')
    m.step('East dock', 575, 292, 100, 76, 'Breakable: blast the amber key under the striped deck. Drive right after it drops.')
    return m


def skyjack():
    """The hatch drops onto a stop. Break its loose lip to clear the flyer."""
    m = Map('skyjack', 'Skyjack', 512, 512)
    m.view = [0, 0, 512, 512]
    m.par, m.fog = .12, .25
    m.lighting = dict(ambient=.65, relief=1, shadow=.8)
    m.about = 'Test with Breakable. Blast the left amber latch. W + F to the jam, then blast the loose lip twice to escape.'
    p, d, b, f = m.P, m.D, m.B, m.F
    sky(f, 0, 370, ('obsidian', 'wrought-iron', 'blue-conifer', 'mangrove-tree'), 38, 9)
    f.ell(360, 94, 44, 44, 'brass-panel').ell(360, 94, 38, 38, 'terracotta-tile')
    city(f, 372, 50, 36, 145, SOOT, (26, 51), .2)
    p.rect(0, 414, 512, 98, DEEP)
    ibeam(p, 0, 414, 512, 20, EDGE, SCORED)
    for x in (90, 310):
        p.rect(x, 252, 112, 162, MATTE)
        ibeam(p, x, 246, 112, 10)
        for y in range(264, 402, 36):
            p.rect(x+8, y, 96, 28, SOOT)
            lampstrip(d, x+12, y+3, 88, CY)
        lattice(b, x+42, 247, x+42, 91, 22, EDGE, 3, 4)
        lampstrip(d, x+36, 91, 34, AM)
        p.rect(x+48, 414, 65, 4, CY)
    for y in range(100, 363, 45):
        d.line([(215, y+9), (239, y), (263, y+9)], CY, 2)
    d.text(182, 49, 'SKYJACK', LED, 3)
    d.text(209, 452, 'W  UP', AM, 3)
    # Mark the latch from outside the blast circle so the aim cue survives.
    d.text(116, 207, 'CUT', AM, 3)
    d.line([(172, 216), (194, 216), (216, 239)], AM, 3)
    for x in (107, 341):
        d.rect(x, 299, 65, 40, SOOT)
        d.text(x+12, 308, 'UP', CY, 3)
        for y in (275, 356, 390):
            d.rect(x, y, 65, 4, OXIDE).rect(x+6, y, 15, 2, AM)
    # A timber cantilever comes to rest on a separate rooted stop.
    p.rect(202, 250, 38, 3, 'oak-timber').rect(214, 248, 9, 8, AM)
    p.rect(240, 249, 61, 4, 'oak-timber').rect(240, 250, 61, 2, HAZ)
    p.rect(266, 262, 44, 9, EDGE)
    m.actor('pxf_wisp', 239, 389, assist='attitude')
    m.step('Meet the hatch', 203, 254, 61, 36, 'Blast the left amber latch. Hold W + F and fly up to the jammed hatch.')
    m.step('Break out', 155, 35, 212, 125, 'Blast the loose lip above Wisp twice, working right. Hold W + F through the opening.')
    return m


if __name__ == '__main__':
    print(write(skyjack(), Path(__file__).resolve().parents[2]/'godot/data/exemplar_maps'))
    print(write(last_lift(), Path(__file__).resolve().parents[2]/'godot/data/exemplar_maps'))
