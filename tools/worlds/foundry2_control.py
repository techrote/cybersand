"""Closed-loop programme. All coordinates are world cells, no runtime controller."""
from kit import Map, AM, CY, MATTE, LG, LA, EDGE, SCORED, SOOT
from foundry_logic import AND, MASK, XOR, EAST, east, south, cross, pad, mark
from foundry_memory import qualify, DELAY, SEAL

RETURN = 'synaptech'
TAPS = [144+53*i for i in range(8)]


def plug(m, x, y, wet, momentary=False, ink=AM):
    pad(m, x, y, wet, '', ink)
    p = m.P
    if wet:
        for i, r in enumerate((0,1,2,1,0)):
            p.rect(x-r,y-5+i,2*r+1,1,'oil')
    p.rect(x-2,y,5,1,EDGE).rect(x,y,1,1,'moist-cell' if momentary else 'oil-float')


def ref(p, x, y):
    p.rect(x-4,y-2,5,5,EDGE).rect(x-3,y-1,3,3,'brine').rect(x,y,1,1,'brine-probe')


def widen(p,x,y,n=2):
    """From west pulse to level lasting until the north reset arrives."""
    east(p,x,y,x+n+8)
    p.rect(x+3,y,n,1,DELAY)
    south(p,x+n+8,y,y+6)
    south(p,x,y,y+7)
    east(p,x,y+7,x+n+7)
    p.rect(x+n+8,y+7,1,1,SEAL)


def reader(m, target=4, recipe='OBBOOBOB'):
    """Thermometer address. Per-row cutoffs and one-hot ingredient selection."""
    p = m.P
    east(p,94,755,520)
    ref(p,115,836)
    east(p,115,836,620)
    ref(p,116,864)
    east(p,116,864,TAPS[0]+7)
    east(p,117,901,695)
    for i,t in enumerate(TAPS):
        u=t-32
        south(p,u,755,788)
        if i: p.rect(u,788,1,1,AND)
        east(p,u,788,u+4)
        p.rect(u+5,788,1,1,DELAY)
        east(p,u+5,788,u+10)
        south(p,u+11,755,787)
        p.rect(u+11,788,1,1,MASK)
        east(p,u+11,788,u+23)
        qualify(p,u+19,755)
        south(p,u+24,765,787)
        p.rect(u+24,788,1,1,SEAL)
        east(p,u+24,788,u+(52 if i<7 else 35))
        south(p,t,788,951)
        # Stop on the first completed stage whose LIMIT switch is wet.
        plug(m,t+19,818,i+1==target,ink=CY)
        south(p,t+19,818,835)
        east(p,t,824,t+18)
        p.rect(t+19,824,1,1,AND)
        cross(p,t,836)
        p.rect(t+19,836,1,1,MASK)
        # Previous stage AND NOT this stage -> selected instruction.
        if i<7:
            east(p,t,844,t+40)
            south(p,t+40,844,864)
            east(p,t+40,864,t+60)
        east(p,t,854,t+8)
        south(p,t+8,854,863)
        cross(p,t,864)
        p.rect(t+8,864,1,1,MASK)
        south(p,t+8,864,887)
        plug(m,t+26,881,recipe[i]=='B')
        south(p,t+26,881,900)
        east(p,t+8,887,t+25)
        p.rect(t+26,887,1,1,AND)
        cross(p,t,901)
        p.rect(t+26,901,1,1,XOR)
    # Never dispatch beyond the eighth word, even with every limit dry.
    east(p,TAPS[-1],800,575)
    south(p,575,800,835)
    p.rect(575,836,1,1,MASK)


def inputs(m):
    p=m.P
    # Synaptech delivers each receipt to this isolated southbound pickup.
    south(p,94,696,755)
    east(p,94,715,163)
    plug(m,113,689,True)
    south(p,113,689,714)
    p.rect(113,715,1,1,AND)
    plug(m,155,689,True,True,ink=CY)
    south(p,155,689,714)
    p.rect(155,715,1,1,XOR)
    # Long ZERO, separate from the short pulse used by a delivery.
    plug(m,80,735,False,True)
    south(p,80,735,737)
    widen(p,80,737,3)
    south(p,91,744,755)
    east(p,91,755,93)
    p.rect(94,755,1,1,XOR)
    # Leave time for a new address, the lamp is never read as a clock.
    p.rect(155,695,1,14,DELAY)
    east(p,163,715,177)
    p.rect(178,715,8,1,DELAY)
    east(p,185,715,213)
    south(p,214,659,714)
    p.rect(214,715,1,1,AND)
    east(p,214,715,620)
    south(p,620,715,835)
    p.rect(620,836,1,1,AND)


def routes(m):
    p=m.P
    # Expand the request before crossing the selection line. Qualify each
    # branch again so a passing XOR hazard cannot trigger a shutter.
    east(p,620,836,624)
    widen(p,624,836)
    east(p,634,843,688)
    south(p,644,843,914)
    south(p,688,843,900)
    cross(p,644,901)
    p.rect(688,901,1,1,AND)
    p.rect(689,901,7,1,0)
    # W is the complemented selection, N the delayed read strobe.
    south(p,610,901,914)
    ref(p,594,915)
    east(p,594,915,643)
    p.rect(610,915,1,1,MASK).rect(644,915,1,1,AND)
    qualify(p,644,915)
    qualify(p,688,901)
    east(p,649,925,920)
    east(p,693,911,1256)
    south(p,920,925,937)
    south(p,1256,911,937)


def feedback(m):
    p=m.P
    # Two independent excitable lines. Separate vertical relays couple
    # them to one rail. A common receipt cannot excite the other press.
    for x, tap, row in [(1117,705,1256),(1453,718,1264)]:
        east(p,x,1082,x+16)
        p.rect(x+17,1082,1,row-1081,RETURN)
        p.rect(tap,row,x+18-tap,1,RETURN)
        south(p,tap,row,1275)
        # A launch sets WAIT. Only the local receipt clears it.
        a = 810 if x == 1117 else 1142
        south(p,a,925 if a==810 else 911,1194)
        east(p,a,1194,x+2)
        p.rect(x+3,1194,1,1,SEAL)
        south(p,x+3,1082,1193)
        p.rect(x+3,1112,1,2,DELAY)
        south(p,x+3,1194,1232)
        p.rect(x-32,1212,35,14,LA)
    p.rect(36,1276,683,1,RETURN)
    p.rect(36,696,1,581,RETURN)
    p.rect(36,696,59,1,RETURN)
    # Independent readings on the PRICE and HEAT rails.
    for x,y in ((38,1276),(768,1264)):
        south(p,x,y,1316)
        east(p,x,1316,x+1)
    for row,lo,hi in ((1256,726,1124),(1264,780,1460),(1276,52,690)):
        for x in range(lo,hi-20,32):
            p.rect(x,row+1,20,4,LG)
    for y in range(716,1250,32):
        p.rect(37,y,6,22,LA)


def branches(m):
    p=m.P
    # A second take-off from Oil runs alone, inside the common rail.
    # Optional terminal word. Count its receipt first, then automatically
    # rewind the order via the same long clear that the operator uses.
    p.rect(49,1256,657,1,RETURN)
    p.rect(49,731,1,526,RETURN)
    p.rect(49,731,6,1,RETURN)
    south(p,54,731,737)
    east(p,54,737,79)
    p.rect(56,737,10,1,DELAY)
    plug(m,68,730,False)
    south(p,68,730,736)
    p.rect(68,737,1,1,AND).rect(80,737,1,1,XOR)
    # RAM B bit one can exchange both recipe destinations. Its stored
    # value survives subsequent edits to the ALU and its write line.
    south(p,398,639,700)
    east(p,398,700,579)
    plug(m,516,689,False)
    south(p,516,689,699)
    p.rect(516,700,1,1,AND)
    south(p,579,700,900)
    cross(p,579,715)
    cross(p,579,836)
    p.rect(579,901,1,1,XOR)


def controller(m,target=4,recipe='OBBOOBOB'):
    reader(m,target,recipe)
    inputs(m)
    routes(m)
    feedback(m)
    branches(m)
