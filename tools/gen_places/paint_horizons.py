"""Paint the three distant Strata plates. Requires Python 3 and Pillow.

Run from a source checkout or portable evaluator. Pass a different output
folder to audition a PNG in Strata > Layers before replacing a stock plate.
Nothing here reads the playable maps. Silhouettes never contribute cells.
"""
import math
import random
from pathlib import Path
import sys

from PIL import Image, ImageDraw

W,H = 1536,768
R = random.Random()
n = R.randint
choose = R.choice


def tone(a,b,t):
    t=max(0,min(1,t))
    return tuple(round(x*(1-t)+y*t) for x,y in zip(a,b))


def sky(*bands):
    image=Image.new("RGB",(W,H))
    global art
    art=ImageDraw.Draw(image)
    for (y0,c0),(y1,c1) in zip(bands,bands[1:]):
        for y in range(y0,y1):
            art.line((0,y,W,y),tone(c0,c1,(y-y0)/(y1-y0)))
    return image


def mist(image,y,depth,color,opacity):
    # A few broad temperature inversions separate the silhouettes. The dither
    # belongs to this plate, independent of lighting and motion on the set.
    veil=Image.new("RGB",image.size,color)
    mask=Image.new("L",image.size)
    brush=ImageDraw.Draw(mask)
    for a in range(max(0,y-depth),min(H,y+depth)):
        f=(1-abs(y-a)/depth)**1.5
        brush.line((0,a,W,a),max(0,int(f*255*opacity)+n(-2,2)))
    image.paste(veil,(0,0),mask)


def sun(image,x,y,r,color):
    halo=ImageDraw.Draw(image,"RGBA")
    for k in range(39,10,-1):
        a=int(r*k*.1)
        halo.ellipse((x-a,y-a,x+a,y+a),(*color,(39-k)//2+1))
    art.ellipse((x-r,y-r,x+r,y+r),color)


def wind(y,depth,color,count):
    for _ in range(count):
        x=n(-100,W)
        a=y+n(-depth,depth)
        w=n(19,118)
        d=choose((1,1,1,2,4))
        art.polygon([(x,a),(x+w//3,a-d),(x+w,a),(x+w//2,a+d)],color)


def ridge(x0,y0,x1,y1,kick,roughness=.56):
    if x1-x0<=3:return [(x0,y0),(x1,y1)]
    x=(x1+x0)//2
    y=round((y0+y1)/2+R.uniform(-kick,kick))
    return ridge(x0,y0,x,y,kick*roughness,roughness)[:-1]+ridge(x,y,x1,y1,kick*roughness,roughness)


def silhouette(points,color,kick,ground=H):
    line=[]
    for (x,y),(u,v) in zip(points,points[1:]):
        line+=ridge(x,y,u,v,kick)[:-1]
    line.append(points[-1])
    art.polygon(line+[(W,ground),(0,ground)],color)
    return line


def city_row(y,width,reach,face,rim,lights):
    x=-14
    while x<W:
        w=n(width//2,width*2)
        roof=y-n(3,reach)
        side=tone(face,rim,.32)
        art.rectangle((x,roof,x+w,H),face)
        art.rectangle((x,roof,x+w//4,H),side)
        art.line((x,roof,x+w,roof),rim)
        if n(0,2):
            a=x+w//4
            top=roof-n(4,14)
            art.rectangle((a,top,a+w//2,roof),face)
            if n(0,2)==0:
                art.line((a+3,top-n(12,38),a+3,top),face)
        for _ in range(w//5):
            a=x+n(1,w-2)
            t=roof+n(5,43)
            art.line((a,t,a,t+n(9,126)),side)
        for level in range(roof+3,min(H,roof+246),7):
            if n(0,4):continue
            lamp=choose(lights)
            for a in range(x+3,x+w-3,5):
                if n(0,2):art.line((a,level,a+1,level),lamp)
        x+=w+n(1,8)


def railway(y,x0,x1,color):
    # Seen across the valley, interrupted by nearer towers.
    for x in range(x0,x1,109):
        foot=y+13
        art.polygon([(x,y),(x+36,y),(x+16,foot+5),(x+12,H),(x+6,H),(x+5,foot)],color)
        art.line((x+8,foot,x+10,H),tone(color,(96,114,117),.23),2)
    art.rectangle((x0,y-1,x1,y+7),color)
    art.line((x0,y-5,x1,y-5),color)
    for x in range(x0,x1,13):art.line((x,y-5,x,y),color)


def skyline():
    R.seed(7251)
    img=sky((0,(15,25,47)),(123,(43,52,79)),(248,(103,83,104)),
            (308,(149,102,92)),(457,(51,64,80)),(H,(21,28,43)))
    for _ in range(280):
        x,y=n(0,W),n(0,136)
        art.point((x,y),choose([(73,86,104),(73,86,104),(93,98,112)]))
    sun(img,923,168,40,(185,167,157))
    wind(174,47,(84,74,99),67)
    wind(236,36,(102,82,107),55)
    city_row(364,21,119,(76,70,96),(104,92,108),[(98,86,108),(126,109,99)])
    dark=(46,50,72)
    # Three asymmetrical development sites dotted across the basin.
    for x,y,w in ((109,141,67),(487,119,46),(1096,160,42),(1334,76,58)):
        art.polygon([(x,y+72),(x+13,y),(x+w,y),(x+w+11,H),(x+5,H)],dark)
        art.rectangle((x+w-8,y+63,x+w+23,H),dark)
        for i in range(2):
            a=x+20+i*13
            art.line((a,y+4,a,y-24-i*29),dark,2)
            art.point((a,y-24-i*29),(175,91,87))
        for a in range(x+14,x+w,8):
            art.line((a,y+3,a,y+n(54,148)),(74,71,95),3)
        art.line((x+14,y+7,x+w-1,y+7),(152,117,103),2)
        for t in range(y+69,y+251,5):
            art.line((x+10,t,x+w-6,t),choose([(59,62,82),(59,62,82),(66,88,103)]))
    mist(img,362,136,(182,126,112),.53)
    city_row(474,34,203,(48,54,73),(77,85,104),[(75,106,119),(123,109,98)])
    railway(405,-12,1204,(40,44,64))
    mist(img,452,163,(118,111,137),.54)
    city_row(593,52,232,(29,42,57),(50,63,85),[(85,121,129),(86,78,96),(139,104,76)])
    mist(img,572,148,(52,77,90),.59)
    city_row(734,72,161,(19,29,46),(36,48,68),[(69,94,102),(46,67,90)])
    # Thin light trails above the haze. No readable signage or gameplay marks.
    for _ in range(14):
        x,y=n(1,W-40),n(186,400)
        art.line((x,y,x+n(6,29),y),(107,103,120))
        art.point((x,y),(164,143,125))
    return img


def stacks(x,y,color,hot):
    for j in range(n(1,4)):
        a=x+j*13
        b=y+n(-29,24)
        art.polygon([(a,b),(a+5,b),(a+7,H),(a-4,H)],color)
        art.line((a-1,b+9,a+6,b+9),hot,2)
        art.point((a+3,b-1),hot)
        for t in range(b+42,b+92,19):
            art.line((a-12,t,a+18,t),color)


def basin():
    R.seed(2649)
    img=sky((0,(29,32,48)),(82,(60,48,61)),(211,(133,70,59)),
            (340,(195,103,65)),(H,(32,31,40)))
    sun(img,603,222,47,(213,138,95))
    wind(137,69,(91,54,61),61)
    wind(214,47,(133,71,65),70)
    silhouette([(0,139),(242,237),(433,191),(558,275),(776,286),
                (1015,189),(1232,237),(1390,126),(W,188)],(86,58,70),45)
    for x,y in ((72,94),(329,162),(810,191),(1145,158),(1339,143)):
        stacks(x,y,(75,54,65),(142,81,79))
    mist(img,310,118,(178,95,72),.7)
    edge=silhouette([(0,199),(201,303),(305,297),(512,373),(701,351),
                     (907,407),(1141,254),(1210,352),(W,202)],(52,42,58),47)
    for x,y in edge[::5]:
        w=n(3,16)
        art.polygon([(x,y+12),(x+w,y+28),(x+w+34,y+176),(x+21,y+154)],(68,47,59))
    for x,y in ((563,286),(974,279),(1445,207)):
        stacks(x,y,(54,41,52),(198,102,67))
    mist(img,410,144,(163,78,52),.7)
    edge=silhouette([(0,335),(235,400),(467,468),(602,519),(753,637),
                     (1028,515),(1193,422),(1376,392),(W,274)],(32,30,44),45)
    for x,y in edge[::7]:
        h=n(54,185)
        art.polygon([(x,y+17),(x+11,y+22),(x+15,y+h),(x+11,y+h)],(49,37,46))
    for _ in range(224):
        x,y=n(0,W),n(275,734)
        art.line((x,y,x+n(0,3),y),choose(((92,57,55),(97,56,45),(163,85,49))))
    mist(img,655,170,(133,55,34),.39)
    return img


def hollow():
    R.seed(873)
    img=sky((0,(30,47,58)),(105,(90,100,106)),(153,(109,109,98)),
            (252,(47,61,74)),(453,(27,48,61)),(H,(8,16,29)))
    wind(74,33,(67,83,91),53)
    silhouette([(0,94),(241,131),(412,114),(766,168),(982,130),
                (1207,161),(1377,127),(W,102)],(59,72,77),16)
    # The interrupted grid and the remains of a rail bridge on the horizon.
    railway(130,-54,417,(48,60,67))
    railway(131,522,839,(48,60,67))
    railway(107,1075,1400,(51,65,72))
    for x in (168,682,773,1070,1340):
        y=n(64,129)
        art.line((x,y,x+6,y+98),(47,56,64),4)
        art.line((x,y,x-27,y+101),(47,56,64),2)
        art.line((x-12,y+10,x+15,y+10),(47,56,64),2)
    mist(img,161,72,(93,107,103),.55)
    wall=silhouette([(0,191),(193,160),(435,184),(672,171),
                      (901,188),(1210,157),(W,194)],(29,40,51),21)
    # Mineral curtains run down the far wall behind the occupied galleries.
    for x,y in wall[::3]:
        w=n(7,37)
        a=n(215,684)
        shade=choose(((25,42,56),(28,49,59),(31,44,54),(24,37,48)))
        art.polygon([(x,y+23),(x+w,y+44),(x+w-5,a),(x+3,a+22)],shade)
        if w>27:art.line((x+2,y+32,x+6,a),(43,58,65),3)
    mist(img,414,142,(42,69,78),.65)
    for _ in range(45):
        x=n(0,W)
        y=n(372,672)
        w=n(4,43)
        art.polygon([(x-w//3,y),(x,y-6),(x+w,y+13),(x+w+24,H),(x-21,H)],(21,38,49))
        art.line((x-1,y+4,x-5,y+n(48,94)),(32,53,63),2)
    mist(img,574,147,(34,72,80),.48)
    silhouette([(0,510),(244,603),(419,582),(669,651),(835,617),
                (995,681),(1270,586),(W,544)],(12,26,39),30)
    for _ in range(125):
        x,y=n(0,W),n(467,670)
        art.point((x,y),(55,95,94))
    return img


if __name__=='__main__':
    dest=Path(sys.argv[1]) if len(sys.argv)>1 else Path(__file__).resolve().parents[2]/'godot/data/horizons'
    dest.mkdir(exist_ok=True,parents=True)
    for painter in (skyline,hollow,basin):
        painter().save(dest/(painter.__name__+'.png'),compress_level=9)
