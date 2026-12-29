// The Red Line works. Gravity storage on the north lip, a maintenance cut through the
// pumphouse, and a crown suspended over the old volcanic feed. All fluids, firing
// circuits and load paths are Play. The visible gear, shift furniture and service
// skins are drawings on separate planes. No plant-specific tick or actor.
namespace editions {
int works_grade(int x, bool xl) {
    if (xl) {
        if (x < 176) return 666 - x;
        if (x < 466) return 490;
        if (x < 934) return 692;
        if (x >= 2560 && x < 3072) return 740;
        if (x >= 3072 && x < 3320) return 880;
        if (x >= 3320 && x < 3620) return 1020;
        if (x >= 3620 && x < 3970) return 1180;
        if (x >= 3970) return 882 + (x - 3970) / 2;
        return works_grade(x - 400, false) + 280;
    }
    if (x < 228) return 638 - x;
    if (x < 534) return 410;
    if (x < 868) return 535;
    if (x < 1048) return 625;
    if (x < 1240) return 792;
    if (x < 1380) return 941;
    if (x < 1760) return 1060;
    if (x < 2070) return 907;
    if (x < 2390) return 689;
    if (x < 2610) return 486;
    if (x < 2800) return 440;
    return 440 + (x - 2800) * 3 / 2;
}

namespace redline {
using namespace ink;
constexpr P enamel = look(63,111), red = look(63,110), rivet = look(62,114), patch = look(62,115),
    panel = look(64,105), flake = look(64,106), cable = look(314,99), splice = look(314,100),
    coil = look(68,108), vent = look(68,109), iris = look(231,113), lens = look(231,112),
    spall = look(311,93), cast = look(311,94), black = look(311,92), wet = look(313,97),
    jade = look(57,103), plum = look(57,104), dirty = look(310,90), prism = look(310,89),
    porcelain = look(312,95), scorched = look(312,96), weld = look(62,45), tread = look(62,44);

struct Works {
    Canvas& c;
    Pen p;
    uint64_t seed;
    bool xl;
    int width, height;
    explicit Works(Canvas& canvas, uint64_t s, bool large)
        : c(canvas), p{&canvas,0}, seed(s), xl(large), width(large ? 4224 : 3072), height(large ? 1792 : 1408) {}

    void ground() const {
        // A section through folded clinker beds. The uncut wall on the other side
        // has its own receding ridges, lift shafts and long steam lines.
        const int middle = xl ? 1970 : 1570;
        for (int x = 0; x < width; x += 8) {
            const int top = (xl ? 890 : 620) - std::abs(middle-x)/6 + R(noise1(seed,x,310,793)*73 + noise1(seed,x,83,795)*31);
            p.box(FAR,x,top,8,height-top,DEEP).box(FAR,x,top,8,37,SOOT);
            const int crest = top - 148 + R(noise1(seed,x,180,796)*101);
            p.box(FAR,x,crest,8,top-crest,SLATE);
            if (x%88 == 0) p.box(FAR,x,top+68,7,height-top-68,BASALT);
        }
        for (int x = 0; x < width; x += 212) {
            const int y = (xl ? 700 : 525) - R(150 * unit(hash(seed,x)));
            p.box(FAR,x,y,28,height-y,SOOT).box(FAR,x-3,y,34,8,MATTE)
                .box(FAR,x+15,y+9,4,153,BOARD).box(FAR,x+4,y-24,4,24,IRON)
                .box(FAR,x+4,y-27,4,3,red);
        }
        for (int x = std::max(c.x0,0); x < std::min(c.x0+c.w,width); ++x) {
            const int top = works_grade(x,xl);
            const int bend = R(noise1(seed,x,164,712)*14 + noise1(seed,x,35,711)*5);
            const int dip = (x-middle)*(x-middle)/5300 + bend;
            p.box(PLAY,x,top,1,height-top,DEEP);
            for (int y = top - fmod_(top-dip,89); y < height; y += 89) {
                const auto h = hash(seed,y-dip);
                const int y0 = std::max(y,top);
                p.box(PLAY,x,y0,1,y+89-y0,h%4 == 1 ? BASALT : DEEP);
                if (y >= top) p.box(PLAY,x,y,1,5+(h%3 == 0 ? 8 : 0),h%6 == 1 ? vulcan::CINDER : FACET);
            }
            p.box(PLAY,x,top,1,6,SOOT);
        }
    }

    // A geologic throat with a permanent refractory shell. The sacrificial inner
    // faces are on the shoulders, where spatter reaches a jacket after a breach.
    void cone(int x,int y) const {
        for (int row=y-28; row<height; ++row) {
            const int b = std::clamp(row-y-45,0,160);
            const int half = 190 - 154*b/160;
            const int a = x - half + R(noise1(seed,row,51,744)*b*0.06);
            p.box(PLAY,a-23,row,2*half+46,1,row%34<5 ? MATTE : BASALT)
                .box(PLAY,a-12,row,2*half+24,1,FIREBRICK)
                .box(PLAY,a,row,2*half,1,row < y ? P{0} : vulcan::LAVA);
            if (row < y-8) p.box(PLAY,a-4,row,4,1,scorched).box(PLAY,a+2*half,row,4,1,porcelain);
        }
        for (const int u : {x-231,x+190}) p.box(PLAY,u,y-32,41,9,black).box(PLAY,u,y-33,41,2,HAZARD);
    }

    void rotor(int plane,int x,int y,int radius,P metal) const {
        p.disc(plane,x,y,radius,MATTE).ring(plane,x,y,radius,4,metal).ring(plane,x,y,radius-5,2,BRASS);
        const int s = radius-6, d = s*7/10;
        p.line(plane,x-s,y,x+s,y,3,metal).line(plane,x,y-s,x,y+s,3,metal)
            .line(plane,x-d,y-d,x+d,y+d,3,metal).line(plane,x-d,y+d,x+d,y-d,3,metal)
            .disc(plane,x,y,radius/4+2,IRON).disc(plane,x,y,radius/4,EDGE).disc(plane,x,y,3,BRASS);
    }
    void railings(int x,int y,int w) const {
        p.box(REAR,x,y-14,w,2,BRASS).box(REAR,x,y-8,w,1,OXIDE);
        for (int a=x; a<x+w; a+=22) p.box(REAR,a,y-14,2,14,MATTE);
    }
    // Gate centreline is the datum. A bare synaptic button on a brass plinth,
    // two memory cells and a 12-wide head open the hanging slats down into an
    // open spill channel. The incoming water is continuous to the upstream pool.
    void valve(int x,int y) const {
        space(c,"Cold forebay",x-740,y-332,291,126);
        space(c,"Rising screen intake",x-708+(xl ? 63 : 0),y-407,95,75);
        space(c,"Trip and winding loft",x-160,y-102,206,95);
        space(c,"Isolation chamber",x-197,y-7,244,70);
        space(c,"Open spill race",x-20,y+63,138,89);
        const int a=x-740, b=x-449, bottom=y-206;
        p.box(PLAY,a-15,y-332,b-a+30,141,black).box(PLAY,a-6,y-332,b-a+12,132,wet)
            .box(PLAY,a,y-332,b-a,126,WATER).box(MID,a,y-332,b-a,126,jade);
        const int pier=a+(xl?63:0);
        p.box(PLAY,pier+32,y-407,95,75,panel).clear(pier+40,y-399,79,59)
            .box(REAR,pier+40,y-399,79,59,plum).box(PLAY,pier+27,y-411,105,6,tread)
            .box(PLAY,pier+64,y-350,24,134,rivet).box(PLAY,pier+68,y-332,16,116,WATER);
        for (int i=0; i<4; ++i) p.box(PLAY,pier+62,bottom-18-i*17,28,7,GRATE).box(PLAY,pier+68,bottom-18-i*17,16,7,WATER);
        rotor(REAR,pier+79,y-370,25,red);
        p.box(PLAY,xl?pier+127:a-30,y-332,xl?120:65,6,tread);
        railings(xl?pier+127:a-30,y-332,xl?120:65);
        // Rectangular head race followed by a welded downhill penstock and saddle collars.
        for (int u=b-52; u<x-161; ++u) {
            const int d = std::clamp(u-b,0,236);
            const int q = y-231+252*d/236;
            const bool collar = d>3 && d<234 && d%46<6;
            p.box(PLAY,u,q-30,1,60,collar ? rivet : MATTE).box(PLAY,u,q-24,1,48,collar ? BRASS : weld)
                .box(REAR,u,q-15,1,30,SLATE).box(PLAY,u,q-15,1,30,WATER);
        }
        p.box(PLAY,x-160,y-102,206,104,black).clear(x-151,y-94,188,84)
            .box(MID,x-151,y-94,188,84,plum).box(PLAY,x-164,y-104,214,6,rivet)
            .box(PLAY,x-164,y-12,214,5,tread);
        conduit(c,MID,x-154,y-92,193,9,cable,coil);
        rotor(REAR,x-101,y-51,33,red);
        p.box(REAR,x+4,y-73,5,71,BRASS).box(REAR,x-6,y-76,25,9,MATTE)
            .box(REAR,x-5,y-69,23,4,HAZARD).box(REAR,x+19,y-71,3,65,IRON);
        for (int u=0;u<5;++u) p.box(REAR,x+4,y-60+u*10,8,4,EDGE);
        placard(c,REAR,x-64,y-58,36,red,lens);
        p.box(PLAY,x-197,y-7,244,75,black).box(PLAY,x-191,y-5,228,67,weld)
            .box(PLAY,x-199,y+6,199,41,WATER).box(PLAY,x-52,y+1,52,6,WATER)
            .box(PLAY,x-23,y+47,49,51,rivet).box(PLAY,x-14,y+51,34,41,MATTE)
            .box(PLAY,x-13,y+89,25,12,black).box(PLAY,x-13,y+89,25,3,EDGE)
            .clear(x-8,y+63,20,26).box(MID,x-8,y+63,20,26,jade);
        for(int u=12;u<118;++u) {
            const int t=(u-12)/2, q=y+89+t;
            p.clear(x+u,y+63,1,26+t).box(PLAY,x+u,q,1,12,black).box(PLAY,x+u,q,1,3,EDGE)
                .box(MID,x+u,q-26,1,26,jade);
            if(u%29<8) p.box(REAR,x+u,q-14,1,4,CYAN);
        }
        p.box(PLAY,x+111,y+144,7,10,HAZARD);
        p.box(PLAY,x-20,y-25,8,15,BRASS).box(PLAY,x-18,y-27,3,2,vulcan::WIRE)
            .box(PLAY,x-17,y-25,1,19,vulcan::WIRE).box(PLAY,x-17,y-6,23,1,vulcan::WIRE)
            .box(PLAY,x+5,y-5,1,3,vulcan::WIRE).box(PLAY,x+5,y-2,1,2,vulcan::LATCH)
            .box(PLAY,x,y,12,1,vulcan::SHUTTER).box(PLAY,x,y+1,12,88,vulcan::SLAT);
        for (int q=y+8;q<y+61;q+=11) p.box(PLAY,x+12,q,8,3,HAZARD);
    }

    // Built-up late additions sit on thin steel trays. Wet rooms are tile over
    // blue-green brick. Heat process rooms have heavy jambs and a ceramic sill.
    enum Trade { Shift, Control, Water, Furnace, Service, Depot, Medical };
    enum Fit { Bunks, Charts, Books, Table, Stove, FirstAid, Locker, Desk, Screen, Relay, Panel, Bench,
        Pump, Bottle, Compressor, Filter, Vessel, Bath, Lathe, Cart, Spools, Boiler, FurnaceDoor, Pack,
        Gauge, PipeRun, Press, Shaft, Battery, Radar, Ventilator, Scale, Glassware, Lift, Hoist, Cellar };
    struct Room { const char* name; int w; Fit fit; };
    void cabinet(int x,int f,P colour) const {
        p.box(REAR,x,f-32,14,32,MATTE).box(REAR,x+1,f-31,12,30,colour)
            .box(REAR,x+3,f-28,8,1,IRON).box(REAR,x+9,f-17,2,3,BRASS);
    }
    void desk(int x,int f,int n,P colour,bool screens) const {
        p.box(REAR,x,f-16,n,3,colour).box(REAR,x+2,f-13,5,13,MATTE)
            .box(REAR,x+n-9,f-13,7,13,MATTE).box(REAR,x+12,f-12,18,4,OXIDE)
            .box(REAR,x+19,f-9,4,9,IRON).box(REAR,x+16,f-2,10,2,IRON);
        for (int u=x+4; u<x+n-13;u+=18) {
            if (screens) p.box(REAR,u+4,f-23,4,7,BRASS).box(REAR,u,f-33,15,12,MATTE)
                .box(REAR,u+2,f-31,11,7,enamel).box(REAR,u+4,f-30,5,1,CYAN);
            else p.box(REAR,u,f-18,12,2,BONE).box(REAR,u+9,f-24,5,6,EDGE);
        }
    }
    void service(int x,int f,int n,bool relay) const {
        for (int u=x; u+15<x+n; u+=20) {
            p.box(REAR,u,f-40,18,40,MATTE).box(REAR,u+2,f-38,14,36,relay ? panel : EDGE);
            for (int y=f-35; y<f-7; y+=9) p.box(REAR,u+3,y,12,6,IRON)
                .box(REAR,u+4,y+1,3,2,((u+y)&3)==0 ? LAMP : enamel);
        }
    }
    void dress(Fit fit,int x,int y,int w,int h,P colour) const {
        const int f=y+h, m=x+w/2, q=std::min(h-24,65);
        switch (fit) {
        case Bunks: case FirstAid:
            for (int u=x+1; u<x+w-42;u+=49) {
                p.box(REAR,u,f-40,2,40,IRON).box(REAR,u+38,f-40,2,40,IRON);
                for (int z=f-8; z>=f-(fit==FirstAid ? 9 : 29);z-=19)
                    p.box(REAR,u,z,40,3,IRON).box(REAR,u+2,z-5,36,5,BONE)
                        .box(REAR,u+12,z-7,26,6,fit==FirstAid ? jade : FLAKE)
                        .box(REAR,u+3,z-8,8,3,WHITE);
                if (fit==FirstAid) p.box(REAR,u+15,f-33,12,4,red).box(REAR,u+19,f-37,4,12,red);
            }
            break;
        case Books: case Pack: case Cellar:
            for(int u=x; u<x+w-27; u+=30) {
                p.box(REAR,u,f-q,2,q,IRON).box(REAR,u+26,f-q,2,q,IRON);
                for(int v=f-2;v>f-q+10;v-=15) {
                    p.box(REAR,u,v,28,2,MATTE);
                    const int stride=fit==Books ? 4 : fit==Pack ? 12 : 8;
                    for (int j=u+2;j<u+25;j+=stride) {
                        const auto r=hash(seed,j,v);
                        const int a=7+static_cast<int>(r%6);
                        p.box(REAR,j,v-a,stride-1,a,(r&8U) ? (fit==Books ? OXIDE : OAK) : (r&16U) ? ZINC : colour);
                    }
                }
            }
            break;
        case Table: case Stove:
            desk(x+2,f,w-6,fit==Table ? WALNUT : EDGE,false);
            if(fit==Stove) p.box(REAR,m-24,f-43,48,6,MATTE).box(REAR,m-5,y,10,h-43,vent)
                .box(REAR,m-8,f-24,16,8,IRON).box(REAR,m-10,f-26,20,2,ZINC);
            break;
        case Locker: for (int u=x;u+14<=x+w;u+=16) cabinet(u,f,colour); break;
        case Charts: case Screen: case Radar:
            p.box(MID,x+3,y+7,w-6,h-26,MATTE).box(MID,x+5,y+9,w-10,h-30,fit==Charts?DRESS:jade);
            if (fit==Radar) p.ring(MID,m,y+(h-13)/2,12,1,CYAN).line(MID,m,y+(h-13)/2,m+9,y+(h-13)/2-8,1,CYAN);
            else for(int u=x+9;u<x+w-13;u+=12) {
                const int bar=4+static_cast<int>(hash(seed,u,y)%static_cast<uint64_t>(std::max(1,h-39)));
                p.box(MID,u,f-24-bar,7,bar,u%5==0 ? red : enamel);
            }
            desk(x+3,f,w-8,colour,false);
            break;
        case Desk: desk(x+4,f,w-10,colour,true); break;
        case Relay: case Battery:
            service(x,f,w,fit==Relay);
            conduit(c,REAR,x,y,w,4,fit==Battery ? cable : splice,IRON);
            break;
        case Panel: case Gauge: case Scale:
            for (int u=x+2;u<x+w-24;u+=26) {
                p.box(REAR,u,f-35,24,35,colour).disc(REAR,u+12,f-23,9,MATTE).disc(REAR,u+12,f-23,7,BONE)
                    .line(REAR,u+12,f-23,u+8+static_cast<int>(hash(seed,u,y)%10),f-28,2,IRON)
                    .box(REAR,u+5,f-9,13,4,fit==Scale ? red : MATTE).box(REAR,u+6,f-8,5,2,fit==Gauge ? LAMP : LGREEN);
            }
            break;
        case Bench: case Lathe: case Glassware:
            p.box(REAR,x,f-15,w,4,EDGE).box(REAR,x+4,f-11,13,11,IRON).box(REAR,x+w-16,f-11,13,11,IRON);
            if (fit==Lathe) p.box(REAR,x+3,f-37,16,22,colour).box(REAR,x+w-18,f-30,13,15,colour)
                .box(REAR,x+18,f-26,w-34,6,BRASS).box(REAR,m,f-32,4,17,MATTE);
            else for(int a=x+6;a<x+w-7;a+=11) {
                if(fit==Glassware) p.box(REAR,a+2,f-36,3,10,prism).box(REAR,a,f-28,7,13,COOL)
                    .box(REAR,a+1,f-24,5,8,((a/11)&1) ? CYAN : AMBER);
                else p.box(REAR,a,f-38,3,13,ZINC).box(REAR,a-2,f-40,8,5,MATTE);
            }
            break;
        case Pump: case Hoist: case Ventilator: {
            const int r=std::min(w/2-4,(h-7)/2);
            conduit(c,MID,x,f-r-9,w,14,coil,OXIDE);
            rotor(REAR,m,f-r-3,r,fit==Pump ? enamel : fit==Hoist ? BRASS : EDGE);
            if(fit==Hoist) p.box(REAR,m-r,y,2,h-r-2,BRASS).box(REAR,m+r,y,2,h-r-2,BRASS);
            p.box(PLAY,m-r,f-4,r*2,4,rivet);
            break;
        }
        case Compressor: case Boiler:
            p.box(REAR,x+7,f-q,w-14,q,IRON).box(REAR,x+13,f-q+4,w-26,q-9,colour)
                .box(REAR,x+6,f-11,w-12,5,BRASS);
            for (int a=x+16; a<x+w-17;a+=13)
                p.box(REAR,a,f-q+5,8,q-19,fit==Boiler ? CUPIPE : EDGE).box(REAR,a+3,f-q+4,2,q-15,MATTE);
            if(fit==Boiler) p.box(PLAY,x+3,f-14,w-6,14,scorched).box(PLAY,m-16,f-10,32,8,MATTE).box(PLAY,m-13,f-9,26,2,LAMP);
            break;
        case Bottle: case Filter: case Vessel:
            for(int a=x+5; a<x+w-17; a+=(fit==Bottle?15:27)){
                const int size=fit==Bottle?11:21;
                if(a+size>x+w) break;
                p.box(REAR,a+size/2-1,f-q,3,8,BRASS).box(REAR,a,f-q+7,size,q-8,fit==Vessel ? dirty : colour)
                    .box(REAR,a+2,f-q+9,3,q-14,ZINC).box(REAR,a-1,f-8,size+2,5,MATTE);
                if(fit==Filter) p.box(REAR,a+8,f-q+11,9,q-21,jade);
            }
            break;
        case Bath:
            p.box(PLAY,x+2,f-21,w-4,21,wet).box(PLAY,x+6,f-21,w-12,17,WATER);
            conduit(c,REAR,x+5,y,8,h-25,coil,MATTE);
            p.box(REAR,x+5,y+8,24,5,coil);
            break;
        case Cart:
            p.box(REAR,x+3,f-28,w-6,17,colour).box(REAR,m,f-39,25,11,panel)
                .box(REAR,m+3,f-37,19,7,prism).box(REAR,x+2,f-13,w-4,9,MATTE);
            for(int u=x+11;u<x+w-8;u+=14) p.disc(REAR,u,f-8,6,IRON).disc(REAR,u,f-8,3,BRASS);
            break;
        case Spools:
            for(int u=x+17;u<x+w-16;u+=37) p.disc(REAR,u,f-18,17,IRON)
                .ring(REAR,u,f-18,14,8,cable).disc(REAR,u,f-18,4,BRASS);
            break;
        case FurnaceDoor:
            p.box(PLAY,x+6,f-q,w-12,q,porcelain).box(PLAY,x+10,f-q+4,w-20,q-4,KILN)
                .box(PLAY,x+16,f-24,w-32,24,scorched).box(PLAY,x+21,f-20,w-42,18,MATTE);
            for(int u=x+24;u<x+w-22;u+=8) p.box(PLAY,u,f-15,3,9,LAMP);
            break;
        case PipeRun:
            for(int v=y+5;v<f-8;v+=18) conduit(c,REAR,x,v,w,11,(v/18)%2 ? coil : vent,colour);
            break;
        case Press: case Shaft: case Lift:
            p.box(REAR,x+8,y,5,h,IRON).box(REAR,x+w-13,y,5,h,IRON);
            if(fit==Lift) p.frame(REAR,x+13,f-39,w-26,39,4,HAZARD).box(REAR,m-2,y,4,h-39,BRASS);
            else p.box(REAR,x+6,y,w-12,10,colour).box(REAR,m-6,y+10,12,h-37,EDGE)
                .box(REAR,m-20,f-28,40,9,colour).box(REAR,x+15,f-12,w-30,12,MATTE);
            if(fit==Shaft) p.box(REAR,m-1,y,2,h,CYAN);
            break;
        }
    }

    void bay(const Room& room,int x,int y,int h,Trade trade) const {
        const auto [name,w,fit] = room;
        space(c,name,x,y,w,h);
        const auto kind=hash(seed,x,y);
        const bool luxury=trade==Shift || trade==Control || trade==Medical;
        const bool hot=trade==Furnace;
        const bool cold=trade==Water || trade==Medical;
        const P wall = cold ? jade : hot ? KILN : luxury ? (trade==Shift ? WALNUT : NAVY) : (kind%3==0 ? plum : black);
        const P colour = cold ? enamel : hot ? OXIDE : luxury ? BONE : (kind%2==0 ? OXIDE : panel);
        const P slab = hot ? FIREBRICK : cold ? cast : luxury ? rivet : spall;
        const int f=y+h-7;
        p.box(PLAY,x,y,w,h,slab).clear(x+5,y+6,w-10,h-13)
            .box(PLAY,x,y,w,2,hot ? OXIDE : EDGE).box(PLAY,x,f,w,2,luxury ? COPPER : tread)
            .box(PLAY,x+1,y+4,3,h-8,black).box(PLAY,x+w-4,y+4,3,h-8,black)
            .box(MID,x,y,w,h,wall).box(MID,x+3,f-19,w-6,19,hot ? scorched : cold ? wet : MATTE);
        if (luxury) {
            p.box(MID,x+11,y+11,w-22,h-34,trade==Control ? COOL : dirty);
            for (int u=x+18;u<x+w-11;u+=19) p.box(MID,u,y+11,2,h-34,IRON);
        } else {
            conduit(c,MID,x,y+8,w,6,(kind&2U) ? splice : cable,rivet);
            if ((kind%3)==1) scab(c,MID,x+6,y+14,28,17);
            if(w>110) conduit(c,MID,x+w-24,y+7,12,h-15,vent,BRASS);
        }
        const int aw=w-22;
        if (aw>135 && fit!=Cart && fit!=PipeRun && fit!=Charts && fit!=Table && fit!=Radar && fit!=Bunks) {
            const int q=aw/3;
            const Fit other=trade==Shift ? Locker : trade==Depot ? Pack : hot ? Bottle : cold ? Gauge : trade==Service ? Bench : Relay;
            const int left=(kind&1U) ? q : aw-q-7;
            dress((kind&1U)?other:fit,x+11,y+15,left,h-22,colour);
            dress((kind&1U)?fit:other,x+18+left,y+15,aw-left-7,h-22,colour);
        } else dress(fit,x+11,y+15,aw,h-22,colour);
        // One-sided cladding overlaps the jamb. The apparatus and the cable tray
        // remain separate drawings when a few cells of skin are cut away.
        if (w>=107 && kind%5 != 0) {
            const int u=(kind&1U) ? x+5 : x+w-23;
            p.box(PLAY,u,y+6,18,h-17,hot ? flake : luxury ? prism : panel)
                .box(PLAY,u,y+6,18,9,colour).box(PLAY,u,f-11,18,6,rivet);
            if (kind%4==1) p.box(PLAY,u+2,y+24,14,15,patch);
        }
        if ((trade == Furnace || trade == Depot) && w>95) {
            // Old kiln openings retain a low segmental brick head behind the newer tray.
            const int depth = std::min(24,h/3);
            p.arc(PLAY,x+w/2,y+depth,w/2-3,depth-3,5,trade==Depot?BASALT:OXIDE,-1,0)
                .box(PLAY,x+4,y+depth-5,7,8,spall).box(PLAY,x+w-11,y+depth-5,7,8,spall);
        }
        if (trade==Shift || trade==Medical) {
            p.box(REAR,x+5,f-36,16,36,IRON).box(REAR,x+7,f-35,12,34,trade==Shift ? WALNUT : BONE)
                .box(REAR,x+9,f-32,8,8,dirty).box(REAR,x+9,f-18,3,2,BRASS);
            // A little enamel locker or hanging coat at the bunk end.
            if (fit==Bunks || fit==FirstAid) cabinet(x+w-22,f,fit==Bunks ? OXIDE : BONE);
        }
        if (w>=110 && (kind & 2U)) {
            // A riveted reveal. On old service bays the insulation has slumped away.
            const int u=(kind & 1U) ? x+w-8 : x+4;
            p.box(PLAY,u,y+4,4,h-10,MATTE).box(PLAY,u,y+8,4,8,(kind & 8U) ? splice : OXIDE);
            if(!luxury) p.box(PLAY,u,f-15,4,13,patch);
        }
        if (kind%4==2 && !luxury) {
            p.box(PLAY,x+5,f-8,17,8,SOOT).box(PLAY,x+8,f-14,11,6,spall)
                .box(PLAY,x+20,f-4,14,4,look(58,102));
        }
        const int centre=x+w/2;
        p.box(REAR,centre-12,y+6,24,6,MATTE).box(REAR,centre-9,y+11,18,2,cold?CYAN:hot?LAMP:WHITE);
        if (w>120 && kind%3==0) placard(c,REAR,x+28,y+7,29,colour,cold?iris:lens);
        if (kind%4==1 && !luxury) p.box(PLAY,x+1,y+13,3,21,look(58,102));
    }
    void deck(int x,int y,int h,Trade t,std::initializer_list<Room> rooms) const {
        for(const auto& room:rooms) {
            bay(room,x,y,h,t);
            x+=room.w;
        }
    }

    void mast(int x,int y,int h) const {
        p.box(PLAY,x-4,y-h,8,h,rivet).box(PLAY,x-1,y-h-31,3,31,IRON)
            .box(PLAY,x-1,y-h-33,3,3,LAMP).box(PLAY,x-30,y-h+16,61,3,OXIDE);
        for (int u=-24;u<=24;u+=12) p.box(PLAY,x+u,y-h+4,2,26,ZINC);
        p.line(PLAY,x,y-h+25,x-34,y,3,IRON).line(PLAY,x,y-h+25,x+34,y,3,IRON);
    }
    void stack(int x,int y,int h,int w) const {
        const int u=x-w/2;
        p.box(PLAY,u,y-h,w,h,KILN).box(PLAY,u+7,y-h,w-14,h-8,0)
            .box(MID,u+7,y-h,w-14,h-8,black).box(REAR,u+9,y-h,w-18,h-8,vent)
            .box(PLAY,u-6,y-h-5,w+12,8,red).box(PLAY,u-4,y-h+6,w+8,3,EDGE);
        for(int z=y-h+17;z<y-12;z+=43)
            p.box(PLAY,u-1,z,w+2,6,OXIDE).box(PLAY,u-1,z,5,6,BRASS);
        p.box(PLAY,u-4,y-52,w+8,52,spall).box(PLAY,u-1,y-47,w+2,6,HAZARD)
            .box(REAR,u+w+1,y-h+20,3,h-26,IRON).box(REAR,u+w+10,y-h+20,2,h-26,IRON);
        for(int z=y-14;z>y-h+18;z-=9) p.box(REAR,u+w+3,z,7,1,BRASS);
    }
    void bridge(int x,int y,int w,int h,P finish) const {
        p.box(PLAY,x,y,w,7,tread).box(PLAY,x,y+h-7,w,7,rivet).box(PLAY,x,y+h-2,w,2,EDGE);
        const int n=std::max(2,w/66);
        for(int i=0;i<n;++i) {
            const int a=x+i*w/n, b=x+(i+1)*w/n;
            p.line(PLAY,a,y+(i%2?4:h-4),b,y+(i%2?h-4:4),7,finish)
                .box(PLAY,a,y,4,h,rivet).box(PLAY,a,y+3,10,6,patch);
            if (i%3==0) p.box(PLAY,a,y+h-7,10,3,LAMP);
        }
        p.box(PLAY,x+w-4,y,4,h,rivet);
        railings(x,y,w);
        conduit(c,MID,x,y+h/2-6,w,12,coil,IRON);
    }
    void deckhouse(int x,int y,int w,P paint) const {
        p.box(PLAY,x-12,y-4,w+24,6,paint).box(PLAY,x-8,y-9,w+16,5,MATTE)
            .box(PLAY,x-1,y-12,w+2,3,EDGE);
        const int n=std::max(1,w/105);
        for (int i=0;i<n;++i) {
            const int a=x+i*w/n, b=x+(i+1)*w/n;
            p.arc(MID,(a+b)/2,y-10,(b-a)/2,23,0,dirty,-1,0)
                .arc(PLAY,(a+b)/2,y-10,(b-a)/2,24,4,paint,-1,0)
                .box(PLAY,(a+b)/2-12,y-38,24,6,MATTE)
                .box(REAR,(a+b)/2-1,y-29,3,19,BRASS);
        }
    }
    void crane(int x,int y,int reach,int drop) const {
        p.box(PLAY,x-21,y-20,42,20,black).box(PLAY,x-12,y-112,24,96,rivet)
            .box(PLAY,x-4,y-98,8,77,OXIDE).box(PLAY,x-54,y-68,reach+60,10,OXIDE)
            .box(PLAY,x-54,y-58,32,27,spall)
            .line(PLAY,x-53,y-63,x,y-110,4,IRON).line(PLAY,x,y-110,x+reach,y-63,4,IRON)
            .box(PLAY,x+9,y-58,31,25,panel).box(PLAY,x+15,y-52,23,16,prism)
            .box(PLAY,x+reach-13,y-58,3,drop,IRON).box(PLAY,x+reach,y-58,3,drop,IRON)
            .box(PLAY,x+reach-16,y-59+drop,22,8,HAZARD).box(PLAY,x+reach-11,y-51+drop,5,9,BRASS);
    }
    // In the cold cutting the downcomer crosses the power room, not through it.
    // The stacks of isolators and the ceramic frame either side of the saddle
    // point to the brine bypass below.
    void pump_cut(int x,int y) const {
        space(c,"High pressure pumps",x,y,390,138);
        space(c,"Salt screen",x+390,y,196,138);
        p.box(PLAY,x,y,586,138,cast).clear(x+10,y+10,370,116).clear(x+403,y+10,172,116)
            .box(MID,x,y,586,138,jade).box(MID,x,y+83,586,55,wet)
            .box(PLAY,x+1,y+127,583,4,tread).box(PLAY,x+391,y+1,10,135,spall);
        for(int i=0;i<3;++i){
            const int u=x+32+i*119;
            p.box(PLAY,u,y+108,83,18,black).box(PLAY,u+8,y+102,67,6,EDGE);
            rotor(PLAY,u+41,y+67,36,i==0?enamel:i==1?OXIDE:BRASS);
            conduit(c,REAR,u+29,y,23,78,coil,MATTE);
            p.box(PLAY,u+33,y+58,16,18,MATTE).box(PLAY,u+38,y+61,6,11,CYAN);
        }
        conduit(c,MID,x+12,y+16,368,12,vent,BRASS);
        // Two catch wings either side of a single throat. The central salt seal
        // stops a pore. A cut two cells wider reaches the service end.
        p.box(PLAY,x+403,y+44,172,82,wet).clear(x+412,y+44,154,74)
            .box(PLAY,x+412,y+61,90,57,24).box(PLAY,x+502,y+9,4,109,wet)
            .box(PLAY,x+502,y+98,4,1,24).box(PLAY,x+527,y+49,11,69,272);
        conduit(c,REAR,x+442,y+6,14,47,coil,BRASS);
        placard(c,REAR,x+509,y+18,44,enamel,iris);
    }

    // Full-span flywheel with bolted foot and two independently cut couplings.
    // Behind the rotor a cable trench carries the output up the service side.
    void generator(int x,int y) const {
        space(c,"Alternator",x,y,156,194);
        space(c,"Flywheel vault",x+156,y,222,194);
        space(c,"Hot steam turbine",x+378,y,152,194);
        p.box(PLAY,x,y,530,194,spall).clear(x+11,y+12,508,169)
            .box(MID,x,y,530,194,plum).box(MID,x+5,y+145,520,43,black)
            .box(PLAY,x,y+181,530,4,tread);
        for(int i=0;i<6;++i) {
            const int a=x+17+i*84;
            p.box(MID,a,y+19,77,88,dirty).box(MID,a,y+57,77,4,IRON)
                .box(REAR,a+8,y+14,41,5,MATTE).box(REAR,a+13,y+17,31,2,LAMP);
            for(int u=a+4;u<a+76;u+=16) p.box(MID,u,y+19,2,88,IRON);
        }
        conduit(c,REAR,x+8,y+125,510,15,cable,BRASS);
        conduit(c,REAR,x+31,y+6,14,129,splice,IRON);
        conduit(c,REAR,x+466,y+6,25,137,coil,OXIDE);
        for(int u:{x+22,x+381}) {
            p.box(PLAY,u,y+135,129,46,black).box(PLAY,u+3,y+134,123,7,EDGE)
                .box(PLAY,u+8,y+68,113,66,u==x+22 ? panel : flake)
                .box(PLAY,u+4,y+61,121,11,rivet);
            for(int j=u+13;j<u+117;j+=10) p.box(PLAY,j,y+71,4,59,u==x+22?COPPER:OXIDE);
            for(int j=u+6;j<u+118;j+=16) p.box(PLAY,j,y+147,11,27,vent);
        }
        p.box(PLAY,x+115,y+95,307,17,weld).box(PLAY,x+130,y+96,270,3,BRASS)
            .box(PLAY,x+185,y+169,166,12,black).box(PLAY,x+197,y+163,142,6,tread);
        rotor(PLAY,x+267,y+101,70,OXIDE);
        // Open spokes let the cast ribs show through. A service cut at the toe
        // and each coupling frees the wheel without sacrificing the whole hall.
        for(int j=0;j<8;++j) {
            constexpr int dx[]{16,39,39,16,-16,-39,-39,-16};
            constexpr int dy[]{39,16,-16,-39,-39,-16,16,39};
            p.disc(PLAY,x+267+dx[j],y+101+dy[j],12,0);
        }
        p.disc(PLAY,x+267,y+101,16,rivet).disc(PLAY,x+267,y+101,8,BRASS);
        railings(x+6,y+181,518);
    }

    // The observation car only hangs from these two rods. The tapered sides
    // and enamelled bottom shoe are separate from the service gallery.
    void control_car(int x,int y,int drop) const {
        for(int u:{x+67,x+377}) {
            p.box(PLAY,u-14,y,28,10,rivet).box(PLAY,u-5,y+9,10,drop-9,IRON)
                .box(PLAY,u-2,y+10,4,drop-12,OXIDE).box(PLAY,u-8,y+drop-8,16,9,HAZARD);
            p.box(REAR,u-9,y+9,3,drop,cable);
        }
        const int v=y+drop;
        p.box(PLAY,x-20,v,490,10,black).box(PLAY,x-16,v,482,3,red);
        deck(x,v+10,82,Control,{{"Observation bridge",176,Screen},{"Firing desk",141,Desk},{"Telegraph",133,Relay}});
        deck(x+48,v+92,72,Shift,{{"Officers' chart table",185,Table},{"Briefing theatre",169,Charts}});
        for (int i=0;i<2;++i) {
            const int a=i==0 ? x : x+450, d=i==0 ? 1 : -1;
            p.line(PLAY,a,v+90,a+52*d,v+163,8,rivet)
                .line(PLAY,a-16*d,v+8,a,v+90,6,EDGE)
                .line(REAR,a-16*d,v+8,a,v+90,16,dirty);
        }
        p.box(PLAY,x+37,v+164,376,8,MATTE).box(PLAY,x+53,v+172,344,3,red)
            .box(PLAY,x+199,v+175,52,10,rivet).box(PLAY,x+210,v+185,30,3,CYAN);
    }

    // The west works was bored into the blue beds. The return crosses UNDER the
    // main in a wet culvert. Winches and tool storage face the open north ramp.
    void west() const {
        deck(232,340,70,Shift,{{"Guard post",114,Desk},{"Time clock",87,Locker},{"First shift",98,Table}});
        deck(266,266,74,Service,{{"Rescue winch",132,Hoist},{"Ascent controls",96,Panel}});
        deck(312,189,77,Control,{{"Rim seismograph",138,Charts}});
        mast(375,189,101);
        crane(485,266,141,102);
        deck(187,410,87,Depot,{{"Tow garage",184,Cart},{"Decontamination",160,Bath}});
        deck(108,497,92,Service,{{"Rail shops",169,Lathe},{"Wheel and rope",122,Spools},{"Freight lift",129,Lift}});
        deck(135,589,86,Water,{{"Main filter",153,Filter},{"Cooling agents",124,Bottle},{"Sludge press",119,Press}});
        deck(292,675,70,Control,{{"Pump dispatch",167,Desk},{"Breaker board",162,Relay},{"Head monitor",138,Gauge},{"Salt balance",114,Scale}});
        pump_cut(297,745);
        deck(299,883,82,Water,{{"Recirculation trench",229,PipeRun},{"Deaerator",149,Vessel},{"Supply tower base",125,Shaft},{"Instrument shop",93,Bench}});
        deck(617,965,74,Service,{{"Emergency isolators",151,Battery},{"Condensate return",200,PipeRun}});
        // Tall saddles climb beside the conduit. Each shell is cut on a different
        // bench so the reservoir remains legible in section.
        deck(863,533,67,Water,{{"Non-return gallery",167,PipeRun}});
        deck(888,461,72,Control,{{"Bypass station",145,Panel},{"Operator shelter",138,Bunks}});
        deck(966,391,70,Service,{{"Court compressor",129,Compressor},{"Bridge cable store",135,Spools}});
        p.box(PLAY,1013,598,18,27,cast).box(PLAY,1023,625,8,97,black);
        deck(1137,624,114,Service,{{"Stem transport",156,Hoist}});
        p.box(PLAY,1142,738,147,19,spall).box(PLAY,1148,739,135,12,vent);
        p.line(PLAY,1138,628,1027,594,8,rivet).line(PLAY,1138,685,1026,594,8,OXIDE);
        deck(887,760,75,Depot,{{"Packing crates",87,Pack}});
        deck(897,839,69,Service,{{"Hand tools",115,Bench},{"Hydraulic press",77,Press}});
        deck(972,975,82,Water,{{"Lower bypass",160,PipeRun},{"Knife valve",118,Pump}});
        deck(1250,1014,72,Control,{{"Cold eye",104,Screen}});
        deck(1077,1086,74,Furnace,{{"Slag probes",134,Bottle},{"Low tap inspection",144,Panel}});
        conduit(c,REAR,948,911,14,119,vent,OXIDE);
        conduit(c,REAR,948,1016,104,14,vent,OXIDE);
    }
    void crown() const {
        // A very long single launch girder, its rods exposed at row 464.
        bridge(1103,327,1110,65,OXIDE);
        space(c,"Crane and coolant bridge",1235,327,776,65);
        control_car(1367,392,141);
        deck(1211,249,78,Service,{{"Hoist drum room",164,Hoist},{"Retarder",121,Spools}});
        deckhouse(1211,249,285,flake);
        deck(1901,253,74,Control,{{"Cable test",122,Gauge},{"Weather plot",156,Radar}});
        mast(2084,253,137);
        for(int x:{1168,2150}) {
            const int m=x<1500 ? 1:-1;
            p.box(PLAY,x-10,191,20,136,rivet).box(PLAY,x-15,180,30,15,OXIDE)
                .box(PLAY,x-3,162,6,18,IRON).box(PLAY,x-3,159,6,3,LAMP)
                .line(REAR,x,191,x+464*m,327,5,OXIDE).line(REAR,x,191,x+385*m,327,4,IRON)
                .line(PLAY,x,191,x-63*m,327,5,IRON);
        }
        // No hidden load path through the display wall or supply loops.
        for (int i=0;i<3;++i) {
            const int u=1384+i*148;
            p.box(REAR,u,382,4,156,i==1?splice:cable).box(REAR,u,515,111,6,MATTE);
        }
        // A suspended back-wall condenser, all on dressing planes.
        conduit(c,MID,1240,731,678,19,vent,OXIDE);
        conduit(c,MID,1387,741,20,210,coil,MATTE);
        conduit(c,MID,1702,722,18,258,coil,MATTE);
        for(int u=1450;u<1695;u+=67) {
            p.box(MID,u,751,43,85,vent).box(MID,u-3,764,49,5,BRASS)
                .box(MID,u,821,43,7,IRON).box(MID,u+17,834,9,68,IRON);
        }
    }
    void east() const {
        // Furnace system sunk into an undisturbed high lip. A bank of separately
        // insulated heat boxes sits immediately over the open lava.
        deck(1796,923,99,Furnace,{{"Hot leg",152,FurnaceDoor},{"Superheater",157,Boiler},
            {"Economiser",137,Compressor},{"Cold leg",126,Vessel}});
        deck(1840,1022,79,Furnace,{{"Thermal break",129,PipeRun},{"Spent tile crusher",153,Press},
            {"Clinker gauge",105,Gauge},{"Brick cache",106,Pack}});
        deck(1822,1101,86,Service,{{"Ash tram",174,Cart},{"Bottom repair shop",156,Lathe}});
        generator(1826,706);
        deckhouse(1826,706,530,flake);
        p.box(PLAY,1826,900,530,23,rivet).box(PLAY,1833,904,516,15,KILN);
        conduit(c,PLAY,1840,904,500,10,cable,BRASS);
        deck(1969,598,70,Service,{{"Insulator fitting",132,Bench},{"Power conversion",164,Battery},{"Current transformer",134,Relay}});
        deck(2010,532,66,Shift,{{"Meal hall",189,Table},{"Mountain kitchen",116,Stove},{"Cold food",95,Cellar}});
        deck(2036,458,74,Shift,{{"Operator bunks",170,Bunks},{"Quiet room",109,Books},{"Change room",94,Locker}});
        deck(2021,392,66,Service,{{"Bridge landing",167,Cart},{"Hose scales",124,Scale}});
        p.box(PLAY,2036,456,316,6,EDGE);
        // Ash recovery stands above the east sill. The shoulders and staggered
        // red bands distinguish the stacks from the distant skyline.
        deck(2424,393,97,Furnace,{{"Hot gas cleaning",151,Filter},{"Burner dampers",115,Panel},{"Fly ash bins",107,Vessel}});
        deck(2411,291,102,Furnace,{{"Induced draught",183,Ventilator},{"Flue access",126,Lift}});
        stack(2468,291,218,43);
        stack(2541,291,158,38);
        stack(2656,291,183,58);
        crane(2762,393,136,139);
        deck(2450,503,100,Service,{{"Upper crane shed",151,Cart},{"Repair forge",142,FurnaceDoor},{"Motor rewind",149,Spools}});
        deck(2416,603,86,Control,{{"Boiler dispatch",183,Desk},{"Samples",136,Glassware},{"Log book",99,Books}});
        deck(2385,689,81,Medical,{{"Burns station",143,FirstAid},{"Sterile water",116,Bath},{"Oxygen",94,Bottle}});
        deck(2400,770,90,Depot,{{"Battery service",114,Relay},{"Fire brigade",186,Cart},
            {"Rescue lockers",96,Locker},{"Rope lift",132,Lift}});
        deck(2405,860,81,Depot,{{"Dry goods",124,Pack},{"Tankers",167,Bottle},{"Staff tram",173,Cart}});
        deck(2411,941,92,Furnace,{{"Retort",149,Boiler},{"Steam separation",143,Filter},{"Hot gas compressor",163,Compressor}});
        deck(2369,1033,73,Water,{{"Drain sampler",118,Glassware},{"Drain lift",131,Pump}});
        // A short crane cantilever with a sampling cup above the throat.
        bridge(1615,863,213,36,rivet);
        space(c,"Sampling derrick",1615,825,211,74);
        p.box(PLAY,1667,825,19,39,OXIDE).box(PLAY,1644,825,76,5,IRON)
            .box(PLAY,1647,830,2,33,BRASS).box(PLAY,1650,899,2,63,BRASS)
            .box(PLAY,1643,960,16,12,scorched);
    }

    // Wet pipe and dry service chase. The lower wall has continuous steel
    // reinforcement. Inspection bells are in the middle distance, not supports.
    void chase(int x,int y,int w,P outer,P wire) const {
        p.box(PLAY,x,y,w,31,black).clear(x+5,y+4,w-10,21)
            .box(MID,x,y,w,29,KILN).box(PLAY,x,y+26,w,3,rivet);
        conduit(c,REAR,x+4,y+7,w-8,11,outer,IRON);
        conduit(c,REAR,x+4,y+19,w-8,4,wire,BRASS);
        for (int a=x+37;a<x+w-29;a+=113) p.box(PLAY,a,y+2,7,24,rivet)
            .box(PLAY,a-1,y+6,9,7,OXIDE);
    }
    void lift(int x,int y,int h,P stock) const {
        p.box(PLAY,x,y,46,h,stock).clear(x+6,y+6,34,h-12)
            .box(MID,x+4,y+3,38,h-7,black)
            .box(REAR,x+12,y+4,2,h-9,BRASS).box(REAR,x+33,y+4,2,h-9,BRASS)
            .box(REAR,x+22,y+7,1,h-8,cable);
        const int stops=std::max(1,h/72);
        for (int i=0;i<stops;++i) {
            const int v=y+(i+1)*h/stops-7;
            p.box(PLAY,x-3,v,52,5,tread).box(PLAY,x-5,v-7,9,7,HAZARD)
                .box(PLAY,x+37,v-7,9,7,EDGE);
            if(i==stops/2) p.frame(REAR,x+7,v-42,32,41,3,OXIDE)
                .box(REAR,x+12,v-38,21,24,prism).box(REAR,x+12,v-14,21,9,OXIDE);
            else p.line(REAR,x+9,v-47,x+37,v-3,3,IRON);
        }
    }
    void apron(int x,int y,int w,int height_,P stock) const {
        p.box(PLAY,x,y,w,7,stock).box(PLAY,x,y,w,2,rivet);
        for (int u:{x+7,x+w-11}) p.box(PLAY,u,y+6,6,height_,MATTE).box(PLAY,u+2,y+6,2,height_,BRASS);
        p.line(PLAY,x+9,y+height_,x+w/2,y+3,4,stock).line(PLAY,x+w-8,y+height_,x+w/2,y+3,4,stock);
        railings(x,y,w);
    }
    void armature() const {
        // West district. The sloping goods incline is carried through the rock
        // on one plane only. Both ends are open to the bench it serves.
        lift(61,475,216,panel);
        p.box(PLAY,104,539,6,22,tread).box(PLAY,104,644,32,6,rivet)
            .box(PLAY,55,470,59,6,OXIDE).box(REAR,76,657,8,19,red);
        p.line(PLAY,121,497,224,397,15,MATTE).line(PLAY,128,498,228,403,8,red)
            .box(PLAY,186,398,48,13,rivet).box(PLAY,210,408,20,27,dirty);
        apron(164,407,68,74,OXIDE);
        deckhouse(270,266,216,panel);
        railings(292,675,183);
        p.box(PLAY,265,672,580,6,rivet).box(PLAY,277,743,603,5,cast);
        lift(238,679,307,black);
        chase(289,968,322,coil,splice);
        chase(957,922,310,vent,cable);
        conduit(c,PLAY,934,907,17,59,rivet,BRASS);
        p.box(PLAY,939,926,46,14,vent).box(PLAY,1201,945,13,29,coil);
        p.box(PLAY,1125,755,212,6,rivet).box(PLAY,1127,753,193,2,OXIDE);
        p.box(PLAY,1130,741,38,16,black);
        p.box(PLAY,814,663,62,8,rivet).box(PLAY,819,671,49,4,spall);
        // Visual continuation of the pressure main on the far wall.
        conduit(c,MID,825,492,69,20,coil,MATTE);
        conduit(c,MID,825,490,21,116,coil,OXIDE);
        conduit(c,MID,1048,520,18,177,coil,BRASS);
        conduit(c,MID,1048,692,97,18,coil,OXIDE);
        p.box(PLAY,867,589,6,37,black).box(PLAY,1043,665,8,132,OXIDE);
        apron(1093,738,61,71,rivet);
        mast(1003,391,74);
        // East. The early cooling hall was too short for the tall clutches,
        // so the new stores and a stair tower ride outside the original gable.
        lift(1788,696,222,flake);
        lift(2357,692,232,panel);
        p.box(PLAY,1788,696,632,9,black).box(PLAY,1790,696,624,3,OXIDE)
            .box(PLAY,1812,701,16,207,rivet).box(PLAY,1807,870,20,36,OXIDE);
        apron(1811,650,130,48,rivet);
        p.line(PLAY,1851,696,1973,594,12,rivet).line(PLAY,1860,693,1972,601,5,red)
            .box(PLAY,1881,663,83,9,tread).box(PLAY,1961,661,458,7,rivet);
        conduit(c,PLAY,2002,670,371,16,vent,BRASS);
        p.box(PLAY,2399,596,20,93,MATTE).box(PLAY,2410,511,13,94,black);
        p.box(PLAY,1921,588,104,11,OXIDE).box(PLAY,1977,508,34,92,black);
        p.line(PLAY,1960,592,1988,516,8,rivet).line(PLAY,1994,515,2040,463,9,OXIDE);
        p.box(PLAY,2413,438,12,82,black);
        chase(2427,1108,403,vent,splice);
        conduit(c,PLAY,2790,1018,17,97,coil,BRASS);
        lift(2870,589,180,flake);
        p.box(PLAY,2786,701,97,8,OXIDE).box(PLAY,2780,760,121,11,black)
            .line(PLAY,2768,774,2876,704,8,rivet);
        p.box(PLAY,2892,597,60,5,rivet).line(PLAY,2895,667,2949,600,6,rivet);
        // The hot return crosses into the ash works; a damaged refractory nose
        // can be cut back without touching the main turbine.
        chase(2172,1110,243,coil,cable);
        p.box(PLAY,1776,984,19,87,black).box(PLAY,1760,1008,18,18,porcelain)
            .box(PLAY,1762,1015,39,9,scorched);
    }

    // XL. A later district salvaged water from the snowfields above the
    // left lip. The upper store can overfeed the original emergency pond.
    void cascade() const {
        space(c,"Snowmelt settling tank",507,472,335,137);
        space(c,"Stepped overflow race",711,615,266,174);
        p.box(PLAY,507,472,335,137,black).box(PLAY,516,480,318,120,wet)
            .box(PLAY,523,487,304,108,WATER)
            .box(PLAY,748,595,29,14,look(240,67)).box(PLAY,744,602,4,7,HAZARD)
            .box(PLAY,777,602,4,7,HAZARD);
        p.box(PLAY,511,608,13,86,cast).box(PLAY,700,604,12,89,cast)
            .box(PLAY,826,609,16,66,cast);
        // The tank and race are separate. A blast at the striped glass seat
        // reaches the water, which has an unobstructed fall to the forebay.
        for(int u=712;u<974;++u) {
            const int q=664+(u-712)*131/262;
            p.box(PLAY,u,q,1,13,(u-712)%44<5?rivet:wet)
                .box(PLAY,u,q+13,1,4,black).clear(u,611,1,q-611)
                .box(MID,u,q-38,1,38,jade);
        }
        p.box(PLAY,703,614,9,57,wet);
        for(int u=726;u<967;u+=49) {
            const int v=640+(u-712)/2;
            p.box(REAR,u,v,9,4,CYAN).box(REAR,u+6,v+3,5,4,enamel);
        }
        p.box(PLAY,454,467,410,7,tread);
        railings(470,468,374);
        conduit(c,REAR,486,414,140,20,coil,OXIDE);
        conduit(c,REAR,607,416,18,66,coil,OXIDE);
    }
    void aqueduct() const {
        deck(173,397,93,Water,{{"Intake vanes",119,Press},{"Inlet motor",134,Pump},{"Mountain filters",78,Filter}});
        deck(225,311,86,Control,{{"Glacier radar",151,Radar},{"Lift telemetry",115,Gauge}});
        deck(256,222,89,Service,{{"Avalanche siren",132,Ventilator}});
        mast(315,222,114);
        deckhouse(392,397,146,panel);
        lift(121,385,446,black);
        apron(113,370,96,40,OXIDE);
        p.line(PLAY,122,512,202,399,10,OXIDE).box(PLAY,155,451,52,6,rivet);
        deck(177,490,92,Furnace,{{"Thaw kettle",153,Boiler},{"Pellet grate",136,Filter}});
        deck(177,582,88,Service,{{"Glacier tram",181,Cart},{"Runout tools",144,Bench}});
        deck(178,670,102,Water,{{"Screen reclamation",148,Press},{"Valve stand",125,Gauge},
            {"Sump",116,Bath},{"Alum dosing",126,Scale}});
        deck(196,772,76,Depot,{{"Grit bunker",113,Pack},{"Additive stock",108,Bottle},
            {"Recovery slings",148,Spools},{"Sanitation store",141,Locker}});
        deck(62,848,79,Water,{{"Assay bench",142,Glassware},{"Bleach reactor",110,Vessel},
            {"Diffuser",137,Compressor},{"Titration desk",149,Desk}});
        deck(145,927,80,Shift,{{"North dining hall",198,Table},{"Bread kitchen",126,Stove},{"Kitchen stores",133,Cellar}});
        deck(221,1007,79,Shift,{{"Survey crew bunks",146,Bunks},{"Kit room",97,Locker},{"Wash block",118,Bath}});
        lift(599,841,253,flake);
        p.box(PLAY,591,897,14,12,OXIDE).box(PLAY,574,1024,33,7,rivet);
        chase(88,1099,541,coil,splice);
        conduit(c,PLAY,92,916,17,191,vent,rivet);
        pump_cut(653,989);
        deck(678,1127,86,Water,{{"Pressuriser",148,Compressor},{"Blending tower",129,Vessel},
            {"Descaling coils",127,PipeRun},{"Clean side bench",105,Bench},{"Salt probe",78,Panel}});
        deck(711,1213,88,Service,{{"Turbine winder",150,Spools},{"Shaft press",126,Shaft},
            {"Pressure repairs",135,Lathe},{"Drive racks",90,Relay}});
        deck(798,1301,79,Depot,{{"Coolant drums",118,Bottle},{"Maintenance buggy",145,Cart},
            {"Gasket shop",119,Press},{"Spare valves",112,Pack}});
        deck(732,829,82,Water,{{"Bypass drum",108,Vessel},{"Supply sampling",92,Glassware}});
        deck(728,911,78,Control,{{"Return pump desk",120,Desk},{"Outflow trip",92,Panel}});
        chase(951,953,281,coil,cable);
        chase(671,768,228,coil,splice);
        // A line of exposed headers from the old pump to the repair trench.
        conduit(c,PLAY,687,827,23,162,coil,OXIDE);
        p.box(PLAY,704,849,31,21,rivet);
        cascade();
    }

    // A narrow pier at each end of a bow-string carrier. The back-wall cooling
    // drums and stair are deliberately independent of the two physical pins.
    void cable_city() const {
        deck(1004,653,78,Service,{{"North carriage",177,Hoist},{"Capstan shed",139,Spools}});
        deck(1102,569,84,Control,{{"Tower dispatch",126,Desk},{"Span annunciator",127,Relay},
            {"Flight plot",151,Charts}});
        deck(1148,482,87,Service,{{"Main cable drum",154,Hoist},{"Haul motor",116,Compressor}});
        deck(1166,410,72,Shift,{{"Rope crew",126,Bunks},{"Mountain mess",98,Table}});
        lift(1096,429,169,panel);
        deckhouse(1166,410,224,flake);
        crane(1172,410,184,85);
        p.box(PLAY,1121,730,32,81,black).box(PLAY,1279,734,23,145,rivet)
            .line(PLAY,1142,797,1276,739,8,OXIDE).box(PLAY,1268,873,48,44,black);
        bridge(531,413,620,47,rivet);
        space(c,"Feeder span",552,413,532,47);
        p.line(PLAY,587,412,337,345,6,OXIDE).line(PLAY,634,413,333,330,5,IRON);
        p.box(PLAY,862,457,15,224,spall).box(PLAY,848,462,43,12,black);
        deck(656,318,94,Service,{{"Wagon unloading",173,Cart},{"Cold room brakes",113,Hoist}});
        deckhouse(656,318,286,panel);
        p.box(PLAY,828,410,24,7,rivet);
        // Sloping red chords. The glazing and back-wall field ducts run below.
        bridge(1304,655,1087,60,rivet);
        space(c,"Gross load rail",1320,655,901,60);
        for (int i=0;i<2;++i) {
            const int a=i==0 ? 1480 : 2248, d=i==0?1:-1;
            p.box(PLAY,a-15,275,30,380,MATTE).box(PLAY,a-7,289,14,354,red)
                .box(PLAY,a-24,256,48,22,rivet).box(PLAY,a-4,234,8,22,BRASS)
                .box(PLAY,a-3,230,6,6,LAMP).line(PLAY,a,298,a-245*d,652,8,OXIDE);
            for (int q=0;q<4;++q)
                p.line(PLAY,a,307+q*34,a+d*(372-79*q),654,6,q%2==0?OXIDE:IRON);
            for(int q=0;q<5;++q) p.box(PLAY,a-22,322+q*60,44,8,EDGE);
        }
        control_car(1642,715,88);
        p.line(MID,1456,794,1731,1022,12,vent).line(MID,2160,796,1961,1022,12,vent);
        conduit(c,MID,1348,1002,848,20,vent,MATTE);
        deck(1307,829,76,Water,{{"Intake regulators",132,Gauge},{"Diver lock",103,Locker}});
        deck(1418,745,84,Service,{{"Nozzle bench",143,Lathe}});
        deck(1489,913,96,Service,{{"South clutch",128,Hoist}});
        p.box(PLAY,1496,898,18,24,cast).box(PLAY,1529,1007,13,51,OXIDE);
        deck(1269,1172,85,Service,{{"Bellows workshop",97,Bench},{"Stem spares",116,Pack}});
        deck(1305,1257,80,Water,{{"Relief channel",192,PipeRun},{"Emergency pumps",142,Pump}});
        deck(1639,1293,68,Control,{{"Intake lock",101,Panel}});
        deck(1336,1361,78,Furnace,{{"West tap",142,FurnaceDoor},{"Shielding bench",119,Press},{"Sight tubes",127,Vessel}});
        deck(1245,1439,79,Furnace,{{"Slag collectors",138,Cart},{"Extract fans",126,Ventilator},{"Blast shelter",145,Bunks}});
        chase(867,1392,362,vent,cable);
        conduit(c,PLAY,1219,1414,12,47,coil,rivet);
    }

    // The east stack stands on two rows of concrete piers. Its equipment
    // faces the lift court; the private hotel faces the crater.
    void officers() const {
        deck(2313,658,82,Depot,{{"Receiving floor",162,Cart},{"Bonded store",111,Pack},
            {"Uniforms",136,Locker},{"Cargo scale",113,Scale},{"Flame suits",135,Pack}});
        deck(2394,572,86,Shift,{{"Banquet room",192,Table},{"Ovens",129,Stove},{"Chiller",109,Cellar},
            {"Counter service",129,Desk}});
        deck(2470,490,82,Shift,{{"Pilots' berth",151,Bunks},{"Commander suite",166,Desk},
            {"Fallout charts",140,Charts},{"Spare linen",92,Locker}});
        deck(2553,412,78,Shift,{{"Library",113,Books},{"Planning board",167,Table},
            {"Recordings",132,Relay}});
        deck(2521,322,90,Control,{{"Command theatre",226,Screen},{"Approach radar",141,Radar}});
        deck(2603,243,79,Control,{{"Aerial office",116,Desk},{"Watchman",119,Gauge}});
        deckhouse(2603,243,235,panel);
        mast(2689,215,114);
        p.box(PLAY,2683,215,13,33,rivet);
        lift(2432,343,229,panel);
        p.line(PLAY,2395,570,2523,371,16,OXIDE).line(PLAY,2455,436,2528,370,10,rivet)
            .box(PLAY,2455,469,106,12,EDGE).box(PLAY,2343,560,181,12,tread);
        p.box(PLAY,2377,718,41,106,rivet).box(PLAY,2498,724,36,186,spall)
            .line(PLAY,2379,819,2493,733,16,OXIDE);
        deck(2303,825,90,Medical,{{"Triage",119,FirstAid},{"Shower lock",129,Bath},
            {"Antidote bank",129,Glassware},{"Recovery",152,Bunks}});
        deck(2573,740,85,Control,{{"Security cameras",184,Screen},{"Gatehouse",130,Desk},
            {"Dispatch tube",112,Shaft},{"Stair tower",94,Lift}});
        lift(2966,336,152,flake);
        deck(2898,336,76,Service,{{"Lookout",68,Panel}});
        // A readably different, open-air flying platform under the east beacon.
        apron(3008,411,230,68,rivet);
        crane(3069,411,162,106);
        p.line(PLAY,3023,475,2949,566,12,rivet).line(PLAY,3232,478,3105,617,12,OXIDE)
            .line(PLAY,3126,423,3003,517,8,rivet);
        bridge(2966,578,197,31,OXIDE);
        lift(3016,485,275,panel);
        p.box(PLAY,3061,655,89,8,rivet).box(PLAY,3062,729,122,12,cast);
    }
    void power_district() const {
        generator(2193,950);
        deckhouse(2193,950,530,flake);
        deck(2732,935,99,Service,{{"Bearing shop",151,Lathe},{"Arc cabinet",105,Battery},
            {"Frequency lab",135,Gauge}});
        deck(2741,1034,110,Water,{{"Feed preheater",141,Boiler},{"Flow control",123,Panel},
            {"Feedwater",151,Vessel}});
        deck(2836,825,110,Depot,{{"Relay stores",157,Pack},{"Stack hoist",129,Hoist}});
        lift(3137,819,181,flake);
        deck(2184,1144,89,Furnace,{{"Supercritical steam",170,Boiler},{"Firing apertures",132,FurnaceDoor},
            {"Shell preheat",124,PipeRun},{"Separator",128,Vessel},{"Steam screen",121,Filter},{"Makeup water",145,Pump}});
        deck(2203,1233,92,Furnace,{{"Ceramic firebox",124,FurnaceDoor},{"Heating mantle",149,Compressor},
            {"Hot gauge",118,Gauge},{"Middle bypass",177,PipeRun},{"Trip gallery",115,Panel},{"Bypass relief",148,Press}});
        deck(2223,1325,77,Service,{{"Descaling",126,Bath},{"Plate roller",123,Lathe},
            {"Repair team",103,Bench},{"Retired fire doors",148,Pack},{"Pulse charger",134,Battery}});
        deck(2503,1402,85,Water,{{"Pump primer",129,Pump},{"Injection loom",148,PipeRun},
            {"Silt trap",131,Filter},{"Salt capture",119,Scale}});
        deck(2373,1487,88,Service,{{"Clinker siding",170,Cart},{"Trolley repair",123,Bench},
            {"Tunnel crane",126,Hoist},{"Spare cable",118,Spools}});
        lift(2304,1404,175,black);
        p.box(PLAY,2348,1511,30,10,rivet);
        chase(2197,1581,789,coil,cable);
        conduit(c,PLAY,2969,1488,16,98,vent,rivet);
        bridge(2041,1179,150,38,rivet);
        space(c,"Vent lance launch",2041,1149,135,68);
        p.box(PLAY,2073,1149,23,31,IRON).box(PLAY,2036,1151,102,7,OXIDE)
            .box(PLAY,2050,1157,6,22,BRASS).box(PLAY,2050,1215,6,71,BRASS)
            .box(PLAY,2046,1286,14,16,scorched);
        // The supports stop on the old shelf. The short cantilever can go without
        // severing the steel pans over the lava.
        p.box(PLAY,2191,908,32,48,spall).line(PLAY,2179,923,2308,871,10,OXIDE)
            .box(PLAY,2175,912,133,10,tread).box(PLAY,2719,928,22,216,black);
        p.box(PLAY,2160,1290,43,24,FIREBRICK).box(PLAY,2163,1291,42,9,porcelain);
        conduit(c,PLAY,2241,1324,35,130,rivet,OXIDE);
        chase(2230,1454,73,vent,BRASS);
    }
    // XL's second hot circuit has no shutter. A ceramic furnace hangs over
    // an inclined cast runner. Losing the coloured tap at (3471,1111) sends
    // its charge to the water in the far foundry rather than the main vent.
    void caster() const {
        space(c,"Suspended melt pot",3336,953,242,167);
        space(c,"Sacrificial launder",3417,1120,301,133);
        space(c,"Granulation pool",3663,1254,267,148);
        p.box(PLAY,3336,953,242,167,black).box(PLAY,3343,959,228,154,FIREBRICK)
            .box(PLAY,3350,968,214,136,0).box(PLAY,3350,1012,214,92,vulcan::LAVA)
            .box(PLAY,3454,1104,34,16,vulcan::SHIELD).box(PLAY,3454,1115,34,5,HAZARD)
            .box(MID,3349,966,216,138,KILN);
        for(int x=3357;x<3560;x+=25)
            p.box(REAR,x,968,12,37,vent).box(REAR,x,994,12,11,OXIDE);
        p.box(PLAY,3413,1120,305,134,black).clear(3429,1120,289,120)
            .box(MID,3429,1120,290,121,KILN);
        // Stop this one step above the lid so the stream is visible as it lands.
        for (int u=3429;u<3718;++u) {
            const int v=1152+(u-3429)*77/289;
            p.box(PLAY,u,v,1,1254-v,FIREBRICK).box(PLAY,u,v,1,2,scorched)
                .box(PLAY,u,v+10,1,4,OBSIDIAN);
        }
        // Heat can open this fusible cover locally. Its reservoir is *above*
        // the runner, so the contents enter where hot material has accumulated.
        p.box(PLAY,3505,1120,76,30,weld).box(PLAY,3512,1124,62,19,WATER)
            .box(PLAY,3515,1143,56,7,vulcan::FUSIBLE);
        p.box(PLAY,3663,1254,267,148,spall).box(PLAY,3674,1264,244,126,FIREBRICK)
            .clear(3686,1270,222,110).box(PLAY,3686,1300,222,80,WATER)
            .clear(3718,1200,46,79).clear(3718,1227,136,52)
            .box(MID,3686,1270,222,110,vent);
        p.box(PLAY,3764,1202,103,25,wet).box(PLAY,3764,1204,94,7,tread)
            .box(PLAY,3861,1213,16,50,cast);
        for(int x=3772;x<3854;x+=16) p.box(PLAY,x,1221,4,6,iris);
        // Outer tension hoops and cable-wrapped uprights.
        for(int u:{3322,3578}) {
            p.box(PLAY,u,912,14,207,rivet).box(PLAY,u+3,924,6,177,cable);
            for(int y=955;y<1113;y+=44) p.box(PLAY,u-3,y,20,6,OXIDE);
        }
    }
    void foundry() const {
        deck(3166,729,94,Service,{{"Charging platform",153,Cart},{"Induction controls",123,Relay},
            {"Furnace hoist",127,Hoist}});
        deck(3184,823,101,Furnace,{{"Preheat hoppers",126,Vessel},{"Ore feeder",164,Press},
            {"Blast inlet",147,Compressor}});
        deck(3143,624,105,Depot,{{"Scrap hall",187,Pack},{"Crucible spares",107,Bottle},{"Ladle trolley",162,Cart}});
        deckhouse(3143,624,456,flake);
        deck(3337,493,94,Furnace,{{"Chimney fan",136,Ventilator},{"Hot gas traps",143,Filter}});
        deck(3311,411,82,Service,{{"Soot doors",103,Locker},{"Spark watch",109,Panel},{"Ignition",142,Relay}});
        stack(3346,411,213,47);
        stack(3458,411,271,57);
        stack(3601,411,136,41);
        p.box(PLAY,3331,586,288,11,rivet).box(PLAY,3421,587,38,37,spall);
        apron(3437,924,236,48,OXIDE);
        deck(3629,907,96,Control,{{"Melter office",132,Desk},{"Tap monitor",102,Gauge},
            {"Alloy record",116,Books}});
        deck(3670,1003,90,Service,{{"Hot repair",122,Bench},{"Ladle car",139,Cart},{"Ramming",113,Press}});
        deck(3720,1093,84,Water,{{"Granulator starter",110,Pump},{"Flow sensors",117,Gauge},{"Clean water",92,Filter}});
        deck(3930,1177,99,Water,{{"Heating station",126,Boiler},{"Cooling fan",130,Ventilator}});
        deck(3930,1276,92,Service,{{"Sample lab",122,Glassware},{"Grain test",130,Scale}});
        deck(3930,1368,98,Depot,{{"Aggregate tram",164,Cart},{"Motor oils",105,Bottle}});
        deck(3594,1466,87,Service,{{"Shot sorting",146,Scale},{"Pump and filter",164,Pump},
            {"Bin lift",106,Lift},{"Batch labels",128,Desk}});
        chase(3488,1417,408,vent,cable);
        deck(3211,1271,89,Furnace,{{"Test firing",123,FurnaceDoor},{"Mould drying",138,Boiler},{"Reclaim loop",152,PipeRun}});
        deck(3117,1360,95,Water,{{"Rinse line",126,Bath},{"Gas scrubber",156,Compressor},
            {"Scrubber outfall",120,Filter}});
        deck(3104,1455,96,Depot,{{"Casting store",123,Pack},{"Inspectors",127,Desk},
            {"Broken moulds",95,Cellar},{"Grinding",123,Lathe}});
        deck(3081,1551,92,Service,{{"Loco workshop",175,Cart},{"Mould jig",156,Press},
            {"Rescue cage",132,Lift}});
        lift(3028,1344,293,flake);
        deck(3131,934,85,Furnace,{{"Injection line",175,PipeRun}});
        deck(3159,1019,91,Furnace,{{"Lead tester",153,Glassware}});
        deck(3043,1147,105,Control,{{"Process control",166,Screen},{"Emergency panel",170,Panel}});
        deck(3084,1252,106,Service,{{"Hopper brake",116,Hoist}});
        p.box(PLAY,3307,924,304,29,black).box(PLAY,3294,928,341,6,red);
        conduit(c,REAR,3561,942,68,30,vent,OXIDE);
        lift(3598,970,192,rivet);
        p.box(PLAY,3639,1007,53,9,EDGE).box(PLAY,3641,1109,24,9,rivet);
        p.line(PLAY,3570,737,3650,913,12,OXIDE).box(PLAY,3640,844,336,28,tread);
        p.box(PLAY,3626,854,15,68,rivet).box(PLAY,3954,854,18,68,spall);
        bridge(3600,785,463,47,rivet);
        deck(3893,699,86,Control,{{"Outbound desk",119,Desk},{"Storm monitor",105,Radar}});
        mast(4028,699,144);
        crane(3950,699,146,81);
        p.box(PLAY,4009,828,26,195,spall).box(PLAY,4033,842,24,180,rivet)
            .line(PLAY,3906,832,3961,912,7,OXIDE);
        caster();
    }

    // This is an actual emergency quench bucket. Cut the two eyes and the
    // steam circuit gets a very different failure from the long controlled
    // discharge. The hoisting tackle behind those eyes is decoration only.
    void bucket() const {
        const int x=xl ? 1958:1540, y=xl ? 1217:904;
        space(c,"Emergency quench cradle",x-54,y-17,108,116);
        const int mast_x=xl?2080:1675;
        p.box(PLAY,mast_x-7,y-112,14,58,OXIDE).box(PLAY,x-57,y-79,mast_x-x+66,10,rivet)
            .line(PLAY,x-55,y-79,mast_x,y-112,5,IRON)
            .line(PLAY,x+42,y-79,mast_x,y-111,4,IRON)
            .box(PLAY,x-57,y-79,mast_x-x+66,3,red);
        // The XL sampling lance has a longer saddle.
        p.box(PLAY,mast_x-9,y-58,18,31,OXIDE);
        for(int a: {x-39,x+39}) {
            p.box(PLAY,a-5,y-73,10,11,HAZARD).box(PLAY,a-3,y-62,6,50,IRON)
                .box(PLAY,a-5,y-18,10,19,OXIDE).box(PLAY,a-3,y-14,6,8,BRASS)
                .box(REAR,a+7,y-69,2,65,splice);
        }
        p.box(PLAY,x-54,y,108,7,rivet).box(PLAY,x-48,y+7,96,72,panel)
            .box(PLAY,x-43,y+9,86,67,wet).box(PLAY,x-39,y+12,78,59,WATER)
            .box(PLAY,x-19,y+71,38,8,vulcan::FUSIBLE)
            .box(PLAY,x-51,y+3,102,3,EDGE);
        for (int a:{x-48,x+39}) {
            p.box(PLAY,a,y+14,9,25,rivet).box(PLAY,a,y+18,9,4,enamel)
                .box(PLAY,a,y+53,9,8,HAZARD);
        }
    }

    // A broken fan of roof vanes marks the steel company that took the vent.
    // Their office, the trip plinth and the old steam circuit all use the same
    // notch-and-three-bars mark. Wear follows a lintel or column edge.
    void emblem(int x,int y,P paint) const {
        p.box(REAR,x,y,39,29,MATTE).box(REAR,x+1,y+1,37,27,paint)
            .box(REAR,x+5,y+6,28,3,WHITE).box(REAR,x+5,y+6,4,15,WHITE)
            .box(REAR,x+5,y+20,28,3,WHITE).box(REAR,x+13,y+12,20,3,LAMP);
    }
    void services() const {
        const int qx=xl ? 1696:1296, qy=xl ? 1141:861;
        // A plate behind the circuit stays visible as slats retract. Graduations
        // show the open portion of the run even when liquid has reached it.
        p.box(REAR,qx,qy,12,89,MATTE);
        for(int y=6;y<87;y+=11) p.box(REAR,qx,qy+y,12,4,OXIDE);
        p.box(REAR,qx-42,qy-27,21,4,LAMP).box(REAR,qx-26,qy-31,6,12,LAMP)
            .box(PLAY,qx-15,qy-14,7,4,HAZARD);
        // Exposed bands over the sloped trunk survive only until their local
        // pressure-line skin breaks. The bore remains a full thirty cells.
        for(int i=0;i<5;++i) {
            const int u=qx-449+i*46+7, v=qy-231+(i*46+7)*252/236;
            p.line(PLAY,u,v-22,u+19,v-2,3,EDGE).line(PLAY,u,v+22,u+19,v+43,3,IRON);
        }
        const int gx=xl?2193:1826, gy=xl?950:706;
        // Another generator is visible in the dark via the eight flywheel holes.
        p.ring(MID,gx+267,gy+101,49,13,red).ring(MID,gx+267,gy+101,40,4,lens);
        for (int u : {gx+22,gx+381}) {
            p.box(PLAY,u+1,gy+53,127,6,rivet).box(PLAY,u+5,gy+58,7,6,BRASS)
                .box(PLAY,u+108,gy+58,7,6,BRASS);
            for(int i=0;i<5;++i) p.box(PLAY,u+14+19*i,gy+43,8,11,coil);
            for (int a=u+12;a<u+111;a+=26)
                p.box(PLAY,a,gy+136,14,4,patch).box(PLAY,a+3,gy+142,3,4,BRASS);
        }
        // Delamination and old anchor holes along hot process corners. These
        // are material edits in the plan, never tick-time noise or overlays.
        for(int i=0;i<32;++i){
            const int u=gx+static_cast<int>(hash(seed,i,70)%510);
            p.box(PLAY,u,gy+2,9,4,look(58,101));
            if(i%3==0) p.box(PLAY,u,gy+4,3,6,look(58,102));
        }
        const int a=xl?1642:1367, y=xl?803:533;
        for(int u:{a+8,a+395}) p.box(PLAY,u,y+6,47,5,patch).box(PLAY,u+6,y+8,31,2,CYAN);
        // Projecting instrument windows and a hanging belly radar.
        for(int u=a+5;u<a+431;u+=47) p.box(PLAY,u,y+85,19,3,OXIDE);
        p.box(PLAY,a+218,y+187,7,21,IRON).box(PLAY,a+215,y+205,13,4,BRASS)
            .box(PLAY,a+218,y+207,7,5,LAMP);
        emblem(a+153,y+119,red);
        emblem(gx+157,gy+43,OXIDE);
        const int py=xl?989:745, px=xl?653:297;
        p.box(PLAY,px+4,py+2,578,4,rivet);
        for(int i=0;i<3;++i) {
            const int u=px+35+i*119;
            p.box(PLAY,u,py+115,74,7,panel).box(PLAY,u+3,py+117,68,3,vent);
            for(int j=0;j<6;++j) p.box(PLAY,u+7+j*10,py+116,4,4,j==i ? LAMP : OXIDE);
        }
        // Patched outer cladding at the high and low sides of the forebay.
        p.box(PLAY,qx-751,qy-312,11,69,look(313,98)).box(PLAY,qx-750,qy-284,9,9,patch)
            .box(PLAY,qx-449,qy-309,12,39,look(313,98)).box(PLAY,qx-447,qy-296,10,6,patch);
        // Smaller service towers on the distant wall continue behind the
        // fractured lava beds without acquiring any gameplay function.
        for (int x=0;x<width;x+=106) {
            const int y0=works_grade(x,xl), v=y0-65-static_cast<int>(hash(seed,x)%69);
            p.box(FAR,x,v,48,height-v,SOOT).box(FAR,x+5,v+8,34,142,KILN)
                .box(FAR,x+11,v+12,7,125,OXIDE).box(FAR,x+21,v+12,13,132,BOARD);
            conduit(c,FAR,x+41,v+30,89,12,IRON,BOARD);
        }
    }
};
} // namespace redline

void works(Canvas& c, uint64_t seed, bool xl) {
    const redline::Works site(c,seed,xl);
    site.ground();
    const int x = xl ? 1696 : 1296;
    const int y = xl ? 1141 : 861;
    site.cone(x+274,y+199);
    if (!xl) { site.west(); site.crown(); site.east(); site.armature(); }
    else { site.aqueduct(); site.cable_city(); site.officers(); site.power_district(); site.foundry(); }
    site.valve(x,y);
    site.bucket();
    site.services();
}
} // namespace editions
