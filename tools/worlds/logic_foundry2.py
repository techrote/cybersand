"""Second editable sleeper-ship installation. The first Foundry stays separate."""
from kit import Map, Path, write, LA, LG, CY, AM, EDGE, MATTE, SCORED, SOOT
from foundry_art import dress, Bay, _bay, PANEL, BLACK, COLD, HOT, VENT
from foundry_plant import plant
from foundry_memory import bank, register_frames
from foundry_display import display
from foundry_logic import arithmetic, south, east, CARRY, SUB, LOGIC, mark, MASK
from logic_foundry import loom, reflux_control, BAYS
from foundry2_display import matrix
from foundry2_accumulator import accumulator, PRICE
from foundry2_press import press
from foundry2_control import controller, TAPS, ref

FLOOR = (132,952)


def load_switches(m):
    p=m.P
    # Retain the isolated Brine references. Convert only editable sockets.
    for x,y in ([(176+136*i,131) for i in range(8)] +
                [(214+136*i,131) for i in range(8)] +
                [(72,151),(116,167),(756,445),(742,445)] +
                [(x,y) for x in (65,128) for y in (483,586)]):
        for dy,r in enumerate((0,1,2,1,0)):
            if p.a[y-2+dy,x]==24:
                p.rect(x-r,y-2+dy,1+2*r,1,'oil')
        for dx in range(-2,3):
            if p.a[y+3,x+dx]==287: p.rect(x+dx,y+3,1,1,'oil-float')


def upper(m):
    end=arithmetic(m)
    for row in (SUB,LOGIC,CARRY):
        east(m.P,end,row,1261)
    display(m)
    loom(m)
    for bit in range(4):
        south(m.P,214+136*bit,457,659)
    for i in range(2):
        y=458+i*103
        register_frames(m,40,y,i)
        bank(m,40,y,i)
    plant(m,780,458)
    reflux_control(m)
    load_switches(m)


def skin(m):
    dress(m,BAYS[:1]+[Bay(40,458,694,202,'02  /  REGISTER FILE','white'),BAYS[2]])
    m.lighting.update(ambient=.68,shafts=.26,haze=.025,bloom=.075,placed=.78,contrast=1.02)
    _bay(m,Bay(51,690,695,221,'','rose'))
    _bay(m,Bay(817,937,656,306,'06  /  DUAL PRESS   /   ONE RECEIPT','amber'))
    m.lights=m.lights[:9]+[m.lights[-2],m.lights[-1]]
    m.D.rect(549,10,83,42,PANEL).text(559,15,'II',AM,5)
    x=m.w-517
    m.D.rect(x-13,9,501,49,PANEL)
    m.D.text(x,14,'P  RUN',AM,3)
    m.D.text(x+143,14,'OIL  1',CY,3)
    m.D.text(x+323,14,'ERASE  0',AM,3)
    m.D.text(x+3,42,'LIVE SOCKETS    /    OIL 16    /    RADIUS 2    /    PAUSE FOR WIRING',EDGE,1)
    m.B.rect(49,943,760,309,MATTE).rect(52,946,754,303,SOOT)
    m.D.rect(45,931,414,20,PANEL).text(55,934,'05  /  RECEIPT MEMORY    9 FRAMES',CY,2)
    for x,txt in [(40,'07   PRICE   /   ALL DELIVERIES'),(770,'08   HEAT   /   BRINE ONLY')]:
        m.B.rect(x,1283,720,17,VENT)
        m.D.rect(x,1283,425,17,PANEL).text(x+6,1285,txt,AM if x>40 else CY,2)


def console(m):
    p,d=m.P,m.D
    d.rect(50,664,692,43,SOOT)
    d.text(266,667,'04  /  BATCH PROGRAM',AM,2)
    d.rect(830,863,632,34,PANEL)
    d.text(839,874,'OIL 16    /    RADIUS 2    /    SET L    CLEAR R',CY,2)
    for x,y,txt in [(113,689,'AUTO'),(155,689,'STEP')]:
        d.text(x-12,y-21,txt,CY if txt=='STEP' else AM,1)
    d.text(245,687,'Q0    /    PERMIT',CY,2)
    mark(m,214,676,21,9)
    d.text(531,686,'SWAP IF B1',CY,1)
    d.text(57,708,'LOOP',CY,1)
    d.text(77,741,'ZERO',AM,1)
    d.text(105,726,'LOOP = TAR RESET',CY,1)
    d.text(610,687,'AUTO REPEAT',EDGE,1)
    p.rect(557,701,15,7,LG)
    for x in range(240,560,40):
        p.rect(x,716,28,4,LG)
    for x in range(134,500,53):
        p.rect(x+3,750,19,4,LA)
    d.text(212,730,'ONE COUNT PER DELIVERY   /   NO RECEIPT   NO ADVANCE',EDGE,1)
    for i,t in enumerate(TAPS):
        d.rect(t+2,769,47,62,PANEL).rect(t+4,799,43,31,MATTE)
        d.text(t+21,767,str(i+1),CY,2)
        p.rect(t+6,789,34,8,LG)
        east(p,t+19,820,t+27)
        p.rect(t+28,814,11,8,LA)
        d.rect(t+11,852,41,42,MATTE)
        east(p,t+26,883,t+32)
        p.rect(t+33,876,11,9,LG)
        p.rect(t+9,867,6,8,LA)
    d.text(53,789,'FILLED',CY,1)
    d.text(53,809,'LIMIT',CY,2)
    d.text(53,871,'MIX',AM,2)
    d.text(53,891,'1 BATH',CY,1)
    d.rect(582,729,149,63,PANEL)
    d.text(594,736,'ORDER',AM,2)
    d.text(594,756,'WET LIMIT = LAST',CY,1)
    d.text(594,768,'MIX 0 TAR  1 BATH',CY,1)
    # A high permit lights RUN. Its complement lights the limit stop.
    south(p,598,836,859)
    ref(p,586,860)
    east(p,586,860,597)
    p.rect(598,860,1,1,MASK)
    p.rect(583,837,14,7,LG)
    east(p,598,860,602)
    p.rect(603,860,18,7,LA)
    d.text(580,820,'RUN',CY,1)
    d.text(583,874,'LIMIT',AM,1)
    d.text(693,871,'READ',EDGE,1)
    p.rect(695,912,32,4,LG)
    p.rect(653,926,45,4,LA)
    for i,x in enumerate((818,1154)):
        d.rect(x+3,1197,300,46,PANEL)
        d.text(x+12,1203,'TAR' if i==0 else 'BATH',AM if not i else CY,2)
        d.text(x+12,1223,'WAIT FOR RECEIPT',EDGE,1)
        d.text(x+205,1209,'WAIT',AM,2)
        p.rect(x+30,1195,122,4,LG)
    d.text(58,987,'ACK',CY,2)
    for y in range(1020,1245,41):
        d.rect(70,y,3,14,AM)
        for j in range(5):
            d.rect(70-j,y+j,3+2*j,1,AM)


def build():
    m=Map('foundry2','The Logic Foundry II',1536,1664,version=2)
    m.view=[0,626,m.w,908]
    m.about='P to run. Zoom out for the ALU. Live Oil 16 at radius 2. Q0 permits production. LIMIT picks the last count. MIX selects Tar (dry) or Bath (wet).'
    skin(m)
    upper(m)
    press(m,818,938,'oil')
    press(m,1154,938,'brine')
    controller(m)
    matrix(m,*FLOOR)
    accumulator(m,40,1302,initial=5,feeds=PRICE,label='PRICE')
    accumulator(m,770,1302)
    console(m)
    return m


if __name__=='__main__':
    print(write(build(),Path(__file__).resolve().parents[2]/'godot/data/exemplar_maps'))
