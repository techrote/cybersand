"""Cold steel instrument cabinets. Only the signal lenses below touch Play."""
from kit import (AM, CY, EDGE, LG, LA, HAZ, MATTE, SOOT, SCORED, ibeam,
                 bolt, fan, conduit, ladder, rail, grating, lattice)
from foundry_art import (dress, Bay, _riser, BRASS, HOT, NIGHT, PANEL, IRON,
                         BLACK, COLD, VOID, SLATE)
from foundry3_cpu import ROWS, COL

RACKS = (
    Bay(92,168,1660,86,'CONTROL','white'),
    Bay(98,306,502,813,'01   PROGRAM','rose'),
    Bay(624,352,640,432,'02   ADDRESSABLE RAM   /   WRITE'),
    Bay(766,808,610,312,'03   ALU   /   A RAM     B PROGRAM','amber'),
    Bay(102,1174,824,322,'04   PC MONITOR   /   PATCH FIELD'),
    Bay(992,1216,360,280,'05   FALSE   /   OIL','amber'),
    Bay(1376,1216,360,280,'06   TRUE   /   BRINE'),
    Bay(101,1543,813,168,'07   RECEIPT SELECT','white'),
    Bay(1504,311,260,811,'FIELD GUIDE','amber'),
    Bay(987,1556,752,187,'LINE SERVICE','rose'),
)


def skin(m):
    dress(m,RACKS)
    m.lighting.update(ambient=.68,shafts=.21,haze=.025,bloom=.065,placed=.76,contrast=1.02)
    m.lights=m.lights[:1]+m.lights[1::2]
    b,d=m.B,m.D
    d.rect(539,10,91,42,PANEL).text(550,16,'III',AM,4)
    d.rect(1427,10,402,44,PANEL).text(1452,19,'OIL 1   ERASE 0',CY,3)
    d.text(1452,45,'PAUSE TO PATCH    /    BRUSH RADIUS 2',EDGE,1)
    # Flanking service columns for the two real pulse looms.
    b.rect(31,106,52,1660,BLACK).rect(1403,241,80,918,BLACK)
    b.rect(714,253,694,59,BLACK).rect(708,1120,690,40,VOID)
    b.rect(81,1716,828,46,BLACK)
    for left,h,copper in [(1779,1474,True),(1276,449,False),(938,596,True)]:
        top={1779:274,1276:320,938:1158}[left]
        _riser(b,left,top,h,copper)
        ladder(d,left+28,top,h,BRASS if copper else SCORED)
    for x,y,w in [(88,77,1678),(88,1132,481),(93,1769,1649),(1202,316,234)]:
        ibeam(b,x,y,w,17,IRON,SLATE)
        rail(d,x+2,y,w-2,BRASS,IRON)
    # Control balcony with a readable cycle engraved above the returns.
    d.rect(630,173,1106,72,PANEL)
    for j,(label,sub) in enumerate([('READ','RAM AND LITERAL'),('EXEC','A OP B'),('WRITE','SET OR CLEAR'),
                                     ('PRESS','CHECK FLAG'),('JUMP','WAIT FOR FLOW')]):
        x=655+213*j
        ink=AM if j in (1,3) else CY
        d.rect(x-9,181,4,53,ink).text(x+2,181,label,ink,4)
        d.text(x+1,220,sub,EDGE,2)
        if j<4:
            d.line([(x+164,193),(x+178,205),(x+164,217)],SCORED,4)
    d.text(253,183,'PC  1 2',AM,3)
    d.text(253,221,'OIL 1',CY,2)
    d.text(253,239,'ERASE 0',EDGE,2)
    d.text(103,173,'HOME',AM,2)
    d.text(411,178,'AUTO',CY,2)
    d.text(411,204,'STEP',AM,2)
    d.line([(464,185),(521,185),(531,197),(539,197)],COLD,2)
    d.line([(464,212),(581,212),(581,208)],HOT,2)
    d.text(157,224,'1',CY,2)
    d.text(219,224,'2',CY,2)
    d.text(390,238,'DRY AUTO STOPS',AM,2)
    # A0 / A1, literal, function, EXEC, branch targets, flag source.
    labels=('RAM 1','RAM 2','B 1','B 2','B 4','B 8','S','L','EXEC',
            'BRINE 2','OIL 2','BRINE 1','OIL 1','TEST Z')
    for i,(y,label) in enumerate(zip(ROWS,labels)):
        ink=AM if i in (2,3,4,5,10,12) else CY
        d.rect(109,y-32,110,29,PANEL).rect(109,y-32,4,29,ink)
        d.text(121,y-25,label,ink,2)
        for j,t in enumerate(COL):
            d.rect(t+7,y-31,57,28,NIGHT if j%2 else BLACK)
            d.rect(t+33,y-22,22,12,SCORED)
        d.rect(502,y+7,9,2,ink)
    for j,t in enumerate(COL):
        d.rect(t+1,266,54,15,PANEL).text(t+4,267,'PC '+str(j),AM,2)
    d.text(540,412,'CLR',AM,2)
    d.text(544,430,'RAM',AM,1)
    d.rect(103,666,419,174,PANEL)
    for j,(op,desc) in enumerate([('00 ADD','A + B'),('10 SUB','A - B'),('01 XOR','A XOR B'),('11 LDB','B')]):
        x,y=120+198*(j%2),680+54*(j//2)
        d.text(x,y,op,AM,3)
        d.text(x,y+26,desc,EDGE,2)
    d.rect(117,786,386,2,SCORED)
    d.text(120,794,'TEST Z    DRY ODD    OIL ZERO',CY,2)
    d.text(120,818,'EXEC      DRY HALT   OIL RUN',AM,2)
    # The buffer between the command delay and the low bit.
    for y,label in ((912,'READ'),(987,'WAIT'),(1055,'WR')):
        d.text(647,y,label,CY if label!='WAIT' else AM,2)
    d.text(638,1088,'TEST',AM,2)
    d.text(638,1110,'FLAG',EDGE,2)
    for x in (1331,1380):
        conduit(b,[(x,340),(x,390),(x-15,410),(x-15,702),(x,718),(x,784)],10)
    for y in (392,517,637,751):
        fan(d,1340,y,35)
        bolt(d,1296,y,BRASS)
        bolt(d,1384,y,BRASS)
    _guide(m)
    _underfloor(m)


def _guide(m):
    d=m.D
    d.rect(1516,326,236,561,PANEL)
    d.text(1530,343,'JUMP',CY,5)
    d.text(1530,393,'ON DELIVERY',EDGE,3)
    for j,(name,line,body) in enumerate([
            ('TEST Z 0','ODD    BRINE','EVEN   OIL'),
            ('TEST Z 1','ZERO   BRINE','OTHER  OIL'),
            ('RETURN','SELECT TARGET','1 + 2    PC 3'),
            ('STOP','ERASE AUTO','WAIT FOR PC')]):
        y=449+108*j
        d.rect(1530,y-14,201,2,SCORED)
        d.text(1531,y,name,AM,3)
        d.text(1531,y+35,line,CY,2)
        d.text(1531,y+59,body,EDGE,2)
    d.rect(1518,901,230,8,HAZ)
    fan(d,1633,1006,85)
    grating(d,1520,1094,228)


def _underfloor(m):
    b,d=m.B,m.D
    d.text(125,1564,'NEXT PC',CY,4)
    d.text(125,1613,'BRINE  OR  OIL',AM,3)
    d.text(125,1654,'ONLY AFTER WET EDGE',EDGE,2)
    d.text(125,1682,'AUTO    FETCH AGAIN',CY,2)
    for j,t in enumerate(('CLR 2','SET 2','CLR 1','SET 1')):
        d.text(738,1567+40*j,t,AM if j%2==0 else CY,1)
    d.text(742,1529,'ACK',CY,2)
    for x,ink,title,stock,tip in [(1012,AM,'TAR PRESS','16  OIL','OILCLOTH'),(1396,CY,'RUST BATH','24  BRINE','BARE MESH')]:
        d.rect(x-7,1570,313,148,PANEL).rect(x,1581,5,125,ink)
        d.text(x+18,1585,title,ink,4)
        d.text(x+18,1629,stock,EDGE,3)
        d.text(x+18,1663,tip,ink,2)
        d.text(x+18,1691,'LOW    REFILL HEADER',EDGE,2)
        fan(d,x+251,1657,38)
        conduit(b,[(x+72,1725),(x+72,1755),(x+226,1755),(x+226,1725)],12)
    lattice(b,996,1796,1731,1796,12,IRON,2,3)
    for x in (982,1355,1741):
        ladder(d,x,1519,243,BRASS)


def lenses(m):
    """Short isolated lamps show propagation on the actual return wires."""
    def lamp(x,y,w,h,kind):
        if m.P.a[y:y+h,x:x+w].any():
            raise ValueError(f'Occupied lamp footprint at {x} {y}')
        m.P.rect(x,y,w,h,kind)
    # A pale socket floor makes empty holes legible before the first tick.
    sockets=[(t+26,y-19) for t in COL for y in ROWS]
    for x,y in sockets+[(92,200),(550,197),(581,197),(552,397)]:
        m.D.rect(x-2,y-2,5,5,EDGE)
    lamp(551,215,19,8,LG)
    lamp(582,215,16,8,LA)
    for x in range(36,77,10):
        for y in range(307,1700,61):
            lamp(x+1,y,4,21,LA if x in (46,66) else LG)
    for k in range(8):
        for y in range(338,1100,51):
            lamp(1409+9*k,y,4,20,LG if k%2 else LA)
    for x,y,w,h,kind in [(527,148,45,8,LG),(611,247,9,45,LA),(612,935,12,9,LG),
                         (654,1037,44,10,LA),(756,1173,64,7,LG),
                         (733,1547,46,10,LG),(1590,1511,66,6,LG),(1158,1503,66,6,LA)]:
        lamp(x,y,w,h,kind)
