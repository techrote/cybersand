"""Grids 1A and 1B: every authored pair rule, one numbered row each.
A mixed contact, B same quantities behind a 2-cell wall, then a thin layer of each partner.
Rules that Workbench Water cannot start get a pouring test and, where one exists, another route."""
from lab_core import *
W, H = 56, 40
RISES = {'fire', 'steam', 'smoke'}
DEAD = {'chalk-block': 'acid', 'adobe-brick': 'lava', 'raw-clay': 'lava', 'rock-salt-block': None, 'gypsum-board': 'fire',
        'quicklime-block': None, 'rammed-earth': None, 'bare-iron': 'brine', 'sugar-glass': 'fire'}
def arrange(s, t, ns, nt, gap=False):
    """ns/nt are layer thicknesses. The source is placed where gravity keeps it on the target."""
    fluid = MAT[ID[t]]['state'] in ('Liquid', 'Powder', 'Gas')
    def draw(c):
        g = 2 if gap else 0
        if s in RISES and fluid:                        # a loose target rests on a floor; the source beside it
            c.rect(0, H-nt, 26, nt, t).rect(26+g, H-ns, 30-g, ns, s)
            if gap: c.rect(26, 0, 2, H, 'wall')
        elif s in RISES:                                # target shelf above a rising source
            c.rect(4, 14, 48, nt, t)
            if gap: c.rect(0, 14+nt, W, 2, 'wall')
            c.rect(4, 14+nt+g, 48, ns, s)
        elif fluid and s != 'spark':                    # two loose materials: side by side halves
            c.rect(0, H-nt, 28, nt, t).rect(28, H-ns, 28, ns, s)
            if gap: c.rect(27, 0, 2, H, 'wall')
        else:                                           # source layer resting on the target slab
            c.rect(0, H-nt, W, nt, t).rect(0, H-nt-g-ns, W, ns, s)
            if gap: c.rect(0, H-nt-2, W, 2, 'wall')
    return draw
def _build(wet):
    exps = []
    dry = ('fire', 'lava', 'molten-glass', 'spark')
    rules = [r for r in pair_rules() if (r['s'] not in dry or r['t'] in ('water', 'brine')) == wet]
    for n, r in enumerate(rules, 1):
        s, t = r['s'], r['t']
        P = lambda role, cap, dr: Pocket(role, cap, dr, (W, H))
        ps = [P('working', 'CONTACT', arrange(s, t, 12, 12)), P('control', 'WALLED OFF', arrange(s, t, 12, 12, True))]
        if s == 'water' and t in DEAD:
            ps.append(P('variant', 'WATER POURED', lambda c, t=t: c.rect(0, H-10, W, 10, t).rect(8, 2, 40, 14, 'water')))
            o = DEAD[t]
            ps.append(P('variant', f'{o} INSTEAD', arrange(o, t, 12, 12)) if o else P('variant', f'THIN {t}', arrange(s, t, 12, 2)))
        else: ps += [P('variant', f'THIN {s}', arrange(s, t, 2, 12)), P('variant', f'THIN {t}', arrange(s, t, 12, 2))]
        e = Exp(f'{"W" if wet else "H"}{n:02d}', f'{tag(s)} + {tag(t)} > {tag(r["ps"])}, {tag(r["pt"])}', 'pair', ps, '', [r['id']])
        e.rule = r; exps.append(e)
    return Grid('Contact-Wet' if wet else 'Contact-Hot', f'REACTION ATLAS {"1A CONTACT, WET" if wet else "1B CONTACT, HOT"}', 1408, exps, ticks=1200)
def wet(): return _build(True)
def hot(): return _build(False)
