"""Rebuild the editable Workbench start from the repository root."""
from kit import Map, Path, write, LA, LG, CY, AM, MATTE
from foundry_art import dress, Bay
from foundry_plant import plant
from foundry_memory import memory
from foundry_display import display
from foundry_logic import AND, pad, arithmetic, south, cross, east, CARRY, SUB, LOGIC

BAYS = [Bay(40, 94, 1456, 314, '01  /  ARITHMETIC MILL', 'cyan'),
        Bay(40, 458, 694, 384, '02  /  MEMORY', 'white'),
        Bay(780, 458, 720, 384, '03  /  RECOVERY', 'amber')]


def loom(m):
    p = m.P
    for x in (214,350,486,622):
        south(p,x,390,457)
    for x, y, bend, dest, lamp in ((214,414,764,498,LG), (350,426,750,698,LA)):
        east(p,x,y,bend)
        for tap in (350,486,622):
            if tap>x:
                cross(p,tap,y)
        south(p,bend,y,dest)
        # The first pulse through the slow line sets a permissive. A short
        # startup glitch on the bus cannot spend the glass or open a valve.
        key = bend-8
        pad(m, key, 448, True, '')
        east(p,key,448,key+5)
        south(p,key+5,448,478)
        p.rect(key,450,1,24,'delay-cell')
        south(p,key,473,479)
        east(p,key,479,key+2)
        p.rect(key+3,479,1,1,'seal-relay')
        east(p,key+3,479,key+4)
        p.rect(key+5,479,1,1,AND)
        east(p,key+5,479,bend-1)
        p.rect(bend,479,1,1,AND)
        east(p,bend,dest,779)
        for pos in range(x+18,bend-18,34):
            if min(abs(pos-col) for col in (350,486,622))>12:
                p.rect(pos,y+1,10,3,lamp)


def reflux_control(m):
    # Close the return path only for high-byte results AND actual Steam.
    # Local panel and transfer lamps are downstream of the AND. The pump
    # still needs real drained Water, which only Q1 can release.
    p = m.P
    south(p,1166,390,428)
    east(p,1166,416,1469)
    south(p,1469,416,674)
    assert p.a[675,1469] == p.ids['diode-plate']
    p.rect(1469,675,1,1,AND)
    for x in range(1182,1458,36):
        p.rect(x,417,24,4,LG)
    # An independent clock witness. The louvres open and relax on actual
    # travelling pulses, avoiding the long lamp afterglow on this row.
    p.rect(1167,428,1,1,'tick-relay')
    east(p,1167,428,1460)
    for x in range(1171,1458,12):
        p.rect(x,429,8,4,'powered-louvre')
    m.D.rect(812,413,336,20,MATTE)
    m.D.text(823,416,'Q7  RETURN',CY,2)
    m.D.text(983,416,'TICK  >',AM,2)


def build():
    m = Map('foundry', 'The Logic Foundry', 1536, 896, version=2)
    m.view = [0, 0, m.w, m.h]
    m.about = 'P runs the mill. Fill or empty the brine pads. Read bits from the left, least significant first. Q0 and Q1 feed the two recovery lines.'
    dress(m, BAYS)
    end = arithmetic(m)
    for row in (SUB,LOGIC,CARRY):
        east(m.P,end,row,1261)
    display(m)
    loom(m)
    memory(m, 40, 458)
    plant(m, 780, 458)
    reflux_control(m)
    return m


if __name__ == '__main__':
    print(write(build(), Path(__file__).resolve().parents[2] / 'godot/data/exemplar_maps'))
