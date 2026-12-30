"""Two PC Seals select a patchable 8 × 5 instruction badge."""
from kit import AM, CY, EDGE, LA, LG, MATTE, SCORED, SOOT
from foundry_logic import EAST, cross, south
from foundry2_display import DIGITS, _row
from foundry3_cpu import COL, J_COL

ICONS = ((4,4,31,4,4), (16,8,5,3,7), (17,10,4,10,17), (31,17,17,17,31))
FRAMES = tuple(tuple((d << 5) | i for d, i in zip(digit, icon))
               for digit, icon in zip(DIGITS, ICONS))


def badge(m, frames=FRAMES):
    """Use the V2 fanout geometry with four wider frame rails and four bypasses."""
    p,d=m.P,m.D
    for n,x in enumerate(COL):
        south(p,x,1104,1410)
        d.text(x+9,1190,'PC '+str(n),AM,2)
    d.rect(674,1186,222,235,'carbon-fibre').rect(756,1190,2,230,EDGE)
    d.text(691,1201,'PC',AM,3)
    d.text(779,1201,'BADGE',CY,3)
    for r in range(5):
        top=1214+40*r
        d.rect(214,top-3,442,35,MATTE)
        # Draw just the lamps and output fan. No V2 decoding contacts.
        _row(m,222,top,())
        for lane in range(8):
            line=top+4*lane
            for x in J_COL:
                cross(p,x,line)
            for x,f in zip(COL,frames):
                cross(p,x,line)
                if f[r] & (1 << lane):
                    p.rect(x+2,line,1,1,EAST)
                d.rect(x+1,line-1,3,3,AM if lane>=5 else CY)
        d.text(135,top+7,'Y'+str(r),CY,3)
    d.text(129,1440,'PATCH  R0',AM,2)
    d.text(292,1440,'294 ON',CY,2)
    d.text(400,1440,'297 OFF',EDGE,2)
    d.text(130,1466,'TOP LINE IS RIGHT PIXEL',EDGE,2)
    d.text(681,1442,'PC MEMORY',AM,3)
    d.text(681,1470,'4 X 40 CONTACTS',CY,2)
