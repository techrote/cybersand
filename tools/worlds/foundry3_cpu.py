"""Physical microcode, two-bit PC, dual-rail return and branch selection."""
from kit import LG, LA
from foundry_logic import east, south, cross, AND, MASK, XOR, mark
from foundry_memory import qualify, SEAL, DELAY
from foundry2_control import ref, widen, plug

SYN = 'synaptech'
COL = [240,318,396,474]
# address, immediate, function (0 ADD, 1 SUB, 2 XOR, 3 LOAD), active, Oil PC, Brine PC, test zero
PROGRAM = [(0,1,0,1,3,1,0), (1,6,3,1,0,2,0), (2,3,2,1,0,3,0), (3,0,0,0,0,0,0)]
# First pass: R0 0+1, Bath => PC1. LOAD 6 to R1, Oil => PC0.
# Second pass: R0 1+1, Oil => PC3 (halt).
ROWS = [344,384,444,484,524,564,604,644,924,980,1020,1060,1100,884]
J_COL = [586,566,546,526]


def receive(m):
    p = m.P
    # The two retained PC bits receive mutually exclusive SET and CLEAR.
    for i in range(2):
        a = 116+64*i
        south(p,a,146-16*i,246)
        south(p,a+32,138-16*i,245)
        east(p,a,246,a+31)
        p.rect(a+32,246,1,1,SEAL)
        mark(m,a+32,246,18,11)
    plug(m,92,203,False,True)
    south(p,92,203,218)
    east(p,92,218,211)
    for col in (116,148,180):
        cross(p,col,218,mix=col==148)
    south(p,148,246,264)
    east(p,148,264,488)
    south(p,212,246,282)
    cross(p,212,264)
    east(p,212,282,488)
    for n,t in enumerate(COL):
        south(p,t-12,264,297)
        cross(p,t-12,282)
        south(p,t,282,297)
        ref(p,t-20,298)
        east(p,t-20,298,t-1)
        p.rect(t-12,298,1,1,AND if n&1 else MASK)
        p.rect(t,298,1,1,AND if n&2 else MASK)
        south(p,t,298,1104)
        mark(m,t,308,38,8,LA)


def bits(row):
    addr, value, op, run, oil, bath, zero = row
    return [addr&1,addr>>1]+[(value>>i)&1 for i in range(4)]+[
        op&1,op>>1,run,bath>>1,oil>>1,bath&1,oil&1,zero]


def rom(m,program=PROGRAM):
    p=m.P
    for i,y in enumerate(ROWS):
        east(p,185,y,516)
        for n,t in enumerate(COL):
            # Selected PC and switch must coincide before joining the row.
            wet=bits(program[n])[i]
            plug(m,t+26,y-16,wet)
            east(p,t,y-8,t+25)
            south(p,t+26,y-16,y-9)
            p.rect(t+26,y-8,1,1,AND)
            south(p,t+26,y-8,y-1)
            cross(p,t,y)
            p.rect(t+26,y,1,1,XOR)
            east(p,t+26,y-14,t+34)
            p.rect(t+35,y-20,18,8,LG if i<9 else LA)
        p.rect(494,y+1,18,4,LG)
    for y,x,ey in [(344,595,372),(384,580,388)]:
        east(p,516,y,x)
        south(p,x,y,ey)
        east(p,x,ey,623)
    plug(m,552,400,False)
    south(p,552,400,404)
    east(p,552,404,623)
    for i,ey in enumerate((816,824,832,840,864,880)):
        x=598-i*12
        y=ROWS[2+i]
        east(p,516,y,x)
        south(p,x,y,ey)
        east(p,x,ey,767)
    east(p,516,924,609)
    for i,x in enumerate(J_COL):
        y=ROWS[i+9]
        east(p,516,y,x)
        south(p,x,y,1616+80*(i//2) - (14 if i%2==0 else 0))


def start(m):
    p=m.P
    # Last receipt track clocks the next instruction only under AUTO.
    south(p,526,114,228)
    plug(m,550,200,True)
    plug(m,581,200,True,True)
    east(p,526,228,599)
    for x,gate in [(550,AND),(581,XOR)]:
        south(p,x,200,227)
        p.rect(x,228,1,1,gate)
    widen(p,599,228,3)
    # Strobe descends beside the ROM. Requalify after the bus crossings.
    # Carry the widened signal down x610 (the bus starts at x624).
    south(p,610,235,923)
    for y in (372,388,404,816,824,832,840,864,880):
        cross(p,610,y)
    p.rect(610,924,1,1,AND)
    qualify(p,610,924)
    east(p,615,934,626)
    p.rect(618,934,8,1,DELAY)
    south(p,626,934,1029)
    p.rect(626,942,1,18,DELAY)
    widen(p,626,1029)
    east(p,636,1036,767)
    # Independently select the test for each instruction. A flag is
    # meaningful only when the strobe catches up with these levels.
    east(p,516,884,602)
    south(p,602,884,1162)
    cross(p,602,924)
    south(p,710,1036,1188)
    east(p,602,1162,1397)
    cross(p,710,1162)
    east(p,1375,992,1378)
    east(p,1375,1006,1390)
    south(p,1378,992,1156)
    cross(p,1378,1006)
    south(p,1390,1006,1161)
    east(p,1378,1156,1398)
    cross(p,1390,1156,mix=True)
    south(p,1398,1156,1161)
    # odd XOR (use_zero AND (zero XOR odd))
    p.rect(1390,1162,1,1,AND).rect(1398,1162,1,1,XOR)
    south(p,1398,1162,1187)
    east(p,1398,1166,1414)
    south(p,1414,1166,1171)
    east(p,710,1172,1413)
    cross(p,1398,1172)
    east(p,710,1188,1397)
    p.rect(1414,1172,1,1,AND).rect(1398,1188,1,1,MASK)
    qualify(p,1414,1172)
    qualify(p,1398,1188)
    east(p,1419,1182,1478)
    south(p,1478,1182,1215)
    east(p,1403,1198,1408)
    south(p,1408,1198,1202)
    p.rect(1094,1203,315,1,SYN)
    south(p,1094,1203,1215)


def foldback(m):
    p=m.P
    for i in range(4):
        south(p,828+136*i,783,799)
    for i in range(8):
        k=7-i
        x=880+136*(i//2)+24*(i%2)
        dest=756+136*(i//2)+24*(i%2)
        top,bot,far=306-k*7,1123+4*k,1408+9*k
        south(p,x,1119,bot)
        east(p,x,bot,1400)
        for gate in (1378,1390):
            cross(p,gate,bot)
        p.rect(1401,bot,far-1400,1,SYN)
        p.rect(far,top,1,bot-top+1,SYN)
        p.rect(dest,top,far-dest+1,1,SYN)
        south(p,dest,top,351)


def branch(m):
    p=m.P
    # Each press reports only after an assayed wet edge. Bring Oil to
    # x660 and Brine to x700. Turn their pulses into read windows.
    for x,a,y in [(1352,660,1502),(1736,700,1510)]:
        east(p,x-1,1384,x+6)
        p.rect(x+7,1384,1,y-1383,SYN)
        p.rect(a-10,y,x+18-a,1,SYN)
        south(p,a-10,y,1516)
        widen(p,a-10,1516)
        south(p,a,1523,1699)
    # Separate common completion, independent of the target data.
    east(p,660,1536,715)
    cross(p,700,1536)
    # The crossing would unmix the data on the right, so take a copy
    # of Bath first; preserve both original north lines.
    east(p,700,1530,716)
    south(p,716,1530,1535)
    p.rect(716,1536,1,1,XOR)
    # Branch on the actual receipt. Two pairs give dual rail next PC.
    for i in range(4):
        y=1576+40*i
        for j,a in enumerate((700,660)):
            yy=y-14 if j==0 else y
            x=J_COL[2*(i//2)+j]
            if i%2==0:
                east(p,x,yy-7,618)
                if j: cross(p,x+20,yy-7)
                south(p,618,yy-7,yy-1)
                ref(p,610,yy)
                east(p,610,yy,617)
                p.rect(618,yy,1,1,MASK)
                east(p,618,yy,a+9)
            else:
                east(p,x,yy,a+9)
            east(p,a,yy-5,a+10)
            south(p,a+10,yy-5,yy-1)
            cross(p,a,yy)
            p.rect(a+10,yy,1,1,AND)
        cross(p,660,y-14)
        east(p,670,y,709)
        cross(p,700,y)
        south(p,710,y-14,y-1)
        p.rect(710,y,1,1,XOR)
    # Endpoints ordered from longest and latest (completion) inward.
    for i,x in enumerate((526,212,180,148,116)):
        y=1536+40*i
        a=716 if not i else 710
        qualify(p,a,y)
        dest=900-25*i
        east(p,a+5,y+10,dest)
        low=1756-10*i
        left,top=36+10*i,114+8*i
        south(p,dest,y+10,low-1)
        p.rect(left,low,dest-left+1,1,SYN)
        p.rect(left,top,1,low-top+1,SYN)
        p.rect(left,top,x-left+1,1,SYN)
