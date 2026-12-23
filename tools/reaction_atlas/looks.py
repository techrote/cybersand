"""Look sheets and authoring rooms, drawn as ordinary paint values.   looks.py sheet|room OUT   renders them in the real Workbench."""
import sys
from lab_core import *
import finishes
def sheet():
    """every look beside its plain base, over a dark field and over a light one"""
    bases = {}
    for r in finishes.ROWS: bases.setdefault((r[2], r[3]), []).append(r)
    a = np.zeros((512, 512), np.uint16); a[:, :] = 0; c = Canvas(a); y = 6
    for (bid, name), rows in bases.items():
        c.rect(4, y, 240, 50, 'granite-block@granite-dark').rect(262, y, 240, 50, 'reinforced-concrete@concrete-worn')
        for x0 in (4, 262):
            text(a, x0+4, y+3, f'{name} {bid}', 'led-white' if x0 < 200 else 'slate')
            for k, v in enumerate([name]+[f'{name}@{r[1]}' for r in rows]): c.rect(x0+6+58*k, y+14, 52, 30, v)
        y += 55
    return a
def states():
    """the appended materials at rest, in the order of the picker"""
    a = np.zeros((512, 512), np.uint16); c = Canvas(a); n = 0
    for m in MAT[198:]:
        x, y = 8+(n % 8)*62, 8+(n//8)*58; n += 1
        text(a, x, y, str(m['id']), 'led-white'); c.rect(x, y+48, 54, 2, 'wall')
        c.rect(x, y+18, 54, 30, m['name']) if m['state'] != 'Agent' else c.rect(x+20, y+44, 1, 1, m['name'])
    return a
if __name__ == '__main__':
    import verify_finish as v
    out = Path(sys.argv[2]); a = dict(sheet=sheet, states=states)[sys.argv[1]]()
    print(v.photograph(out, 'Look-'+sys.argv[1], a, [dict(view=[0, 0, 512, 288], tick=0, name='top'), dict(view=[0, 224, 512, 288], tick=0, name='low')]))
