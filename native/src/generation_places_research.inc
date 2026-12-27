// Meridian Research. A storey is a program of individually fitted bays,
// read west to east. Capitals denote public or controlled spaces. Lowercase
// rooms have a dirty return plenum. Widths change with services and equipment.
// Fittings on REAR can fall. The plant chase on MID and skyline on FAR are
// separate drawings. Only brackets, floor stock and live equipment in PLAY
// can hold up a building.
namespace editions {
int research_grade(int, bool) { return 1744; }
namespace meridian {
using namespace ink;
constexpr P SMUT = look(311,92), SOUND = look(311,94), STONE = look(58,101), JOINT = look(62,114),
    TRAY = look(64,105), SCALE = look(64,106), WRAP = look(314,99), SPLICE = look(314,100),
    RINSE = look(57,103), MAUVE = look(57,104), ICE = look(231,113), HOT = look(231,112),
    INLET = look(68,108), FIN = look(68,109), MARK = look(63,110), LOGO = look(63,111),
    VITREOUS = look(312,95), SHADE = look(310,90), SKIN = look(310,89), PITCH = look(72,107);

struct Room { char code; const char* name; int span; };
constexpr Room program[]{
    {'A',"public atrium",6}, {'B',"board room",5}, {'C',"clean bench",4}, {'D',"display gallery",6},
    {'E',"exposure cell",5}, {'F',"cold transfer",4}, {'G',"culture suite",4}, {'H',"hazard store",4},
    {'I',"instrument lab",5}, {'K',"sterile gowning",3}, {'L',"laser range",6}, {'M',"mask aligner",5},
    {'N',"net operations",4}, {'P',"patent library",4}, {'Q',"inspection",4}, {'R',"reception",4},
    {'S',"sample carousel",4}, {'T',"test chamber",5}, {'V',"visitor lounge",4}, {'W',"wash station",3},
    {'a',"air scrubbers",5}, {'b',"battery cage",4}, {'c',"chiller",5}, {'d',"distribution",3},
    {'e',"exhaust manifold",5}, {'f',"filter press",4}, {'g',"loading gallery",6}, {'h',"heat cell",4},
    {'j',"change room",3}, {'k',"mess",4}, {'l',"supply lift",3}, {'m',"millwright",5},
    {'p',"process water",4}, {'r',"retentate sump",5}, {'s',"salvage",4}, {'t',"turbine",6},
    {'v',"vacuum line",5}, {'w',"work bench",5}
};
const Room& profile(char which) {
    for (const auto& r : program) if (r.code == which) return r;
    throw std::logic_error("unknown laboratory suite");
}

// The maintenance face hangs off a single orange dog. A shallow blast at the
// dog drops the glass and its panel but cannot cut the columns on either side.
void cassette(Canvas& c, int x, int top, int w, int h, bool patched) {
    const int pin = x + 24, y = top + 15, depth = h - 46;
    c.box(PLAY,pin-3,top,6,16,HAZARD).box(PLAY,pin-5,top+5,10,4,MARK)
        .box(PLAY,x,y,w,depth,patched ? look(310,91) : SHADE)
        .box(PLAY,x,y,w,10,patched ? SCALE : TRAY)
        .box(PLAY,x,y+depth-8,w,8,JOINT);
    for (int u = 0; u < w - 4; u += 27) {
        c.box(PLAY,x+u,y,3,depth,JOINT).box(PLAY,x+u+1,y+11,1,depth-21,ZINC);
        if (u + 24 < w) c.box(PLAY,x+u+4,y+11,19,3,patched ? look(62,115) : SKIN);
    }
    c.box(PLAY,x+w-4,y,4,depth,EDGE).box(PLAY,x+3,y+2,w-6,2,patched ? MARK : LOGO);
}

// The wall behind every set of equipment has its own switchgear, return
// riser, insulation and distribution trays. Leave inspection gaps between
// the front lining and the service chase.
void fit(Canvas& c, int x, int y, int w, int h, char ch, uint64_t seed, int sector) {
    const int mid = x + w/2, f = y+h, r = x+w;
    const bool dirty = ch >= 'a', public_ = ch=='A' || ch=='B' || ch=='D' || ch=='V' || ch=='R';
    const P badge = public_ ? BRASS : dirty ? MARK : sector==1 ? MAUVE : LOGO;
    const P light = public_ ? AMBER : dirty ? HOT : ICE;
    const P wall = public_ ? MARBLE : dirty ? (seed%3==0 ? SCALE : SMUT) :
        (ch=='H' || ch=='W' || ch=='S' ? RINSE : sector==2 ? look(70,59) : BONE);
    const int d = dirty ? 21 : 13, gap = dirty ? 24 : 12;
    Pen p{&c,0};
    Rng rand(seed);
    c.box(MID,x,y,w,h,SOOT).box(MID,x+2,y+6,w-4,h-9,dirty ? BOARD : TRAY);
    conduit(c,MID,x+2,y+3,w-4,d-4,dirty ? FIN : INLET,JOINT);
    c.box(MID,x,y+d,w,3,seed%3==1 ? SPLICE : WRAP).box(MID,x,y+d+4,w,2,COPPER);
    for (const int u : {x+5,r-gap+2}) {
        c.box(MID,u,y+d,5,h-d,PIPE).box(MID,u+1,y+d+6,1,h-d-11,ZINC);
        if (gap > 17) c.box(MID,u+7,y+d,5,h-d,WRAP).box(MID,u+6,f-26,7,9,JOINT);
    }
    c.box(MID,x+gap,y+d+7,w-2*gap,h-d-7,wall).box(MID,x+gap,f-15,w-2*gap,15,dirty ? OXIDE : badge)
        .box(MID,x+gap,y+d+8,w-2*gap,3,MATTE).box(MID,x,f-3,w,3,EDGE);
    // Sequence every draw from the random stream. Function argument order
    // is different on GCC and Clang.
    if (dirty && w>140) {
        const int sw=rand.in(17,34), sh=rand.in(11,24);
        scab(c,MID,x+gap+6,y+d+14,sw,sh);
    }
    // Instrument backs and the lateral supply rail. The conduit continues
    // past the lining behind a knocked-out bay.
    if (!public_) {
        const int line=y+d+23;
        c.box(MID,x+3,line,w-6,5,dirty?COPPER:INLET);
        c.box(MID,x+gap,line,w-2*gap,3,dirty?RUST:TRAY);
        const int u=seed%2==0 ? x+gap+4 : r-gap-33;
        c.box(MID,u,line+2,27,22,dirty?SCALE:INLET).box(MID,u+3,line+5,21,9,MATTE)
            .box(MID,u+6,line+7,11,3,dirty?AMBER:COOL).box(MID,u+3,line+17,19,3,badge);
        if (w>196) {
            const int a=u<mid ? r-gap-24 : x+gap+11;
            c.box(MID,a,line+3,4,f-line-10,dirty?SPLICE:EDGE)
                .box(MID,a+6,line+3,3,f-line-12,WRAP);
        }
    }
    if (public_) {
        c.box(REAR,x+20,y+24,w-40,h-43,PITCH);
        for (int u=x+26; u<r-21; u+=39) c.box(REAR,u,y+24,2,h-43,BRASS);
        c.box(REAR,x+16,f-19,w-32,3,BRASS);
    }
    placard(c,REAR,mid-22,y+d+7,44,badge,light);
    const auto rack = [&](int u, int b, int wide, int high, P stock) {
        c.box(REAR,u,b-high,wide,high,MATTE).box(REAR,u+2,b-high+3,wide-4,high-5,stock);
        for (int v=b-high+7; v<b-3; v+=10) c.box(REAR,u+2,v,wide-4,2,EDGE).box(REAR,u+4,v-3,3,2,light);
    };
    const auto console = [&](int u, int len) {
        c.box(REAR,u,f-17,len,14,dirty ? TRAY : INLET).box(REAR,u-2,f-19,len+4,3,MATTE);
        for (int a=u+2; a<u+len-18; a+=29)
            c.box(REAR,a+6,f-25,3,6,EDGE).box(REAR,a,f-33,17,10,MATTE)
                .box(REAR,a+2,f-31,13,6,dirty ? AMBER : COOL).box(REAR,a+3,f-30,7,1,WHITE);
    };
    const auto fan = [&](int u, int b, int radius) {
        const int v = b-radius;
        p.disc(REAR,u,v,radius,EDGE).disc(REAR,u,v,radius-3,MATTE);
        for (int i=-1; i<=1; i+=2)
            c.box(REAR,u-2,v+(i<0?4-radius:1),4,radius-5,INLET).box(REAR,u+(i<0?4-radius:1),v-2,radius-5,4,INLET);
        p.disc(REAR,u,v,5,badge);
    };
    const auto tank = [&](int u, int wide, int high, P fluid) {
        // A leak follows the glass, not the silhouette painted behind it.
        c.box(PLAY,u,f-high,wide,high,VITREOUS).box(PLAY,u+4,f-high+4,wide-8,high-8,0)
            .box(PLAY,u+4,f-high+10,wide-8,high-14,fluid,Wet)
            .box(PLAY,u,f-high+6,4,high-13,SKIN).box(PLAY,u+wide-4,f-high+6,4,high-13,SKIN);
        // Laminate holds fragments. Only the inset chemical return and
        // glazed sill can keep acid out of the load-bearing plinth.
        if (fluid==12U) {
            c.box(PLAY,u+3,f-high+3,wide-6,2,210).box(PLAY,u+3,f-5,wide-6,2,210)
                .box(PLAY,u+3,f-high+3,2,high-6,look(71,60))
                .box(PLAY,u+wide-5,f-high+3,2,high-6,look(71,60));
        }
        c.box(REAR,u+2,f-high-7,wide-4,8,badge).box(REAR,u+wide/2-3,y+4,6,h-high-4,PIPE);
    };
    const int high = std::min(h-d-13,72), span = std::min(58,w/3);
    switch (ch) {
    case 'A': case 'D': { // corporate halo presented at two scales
        const int radius = std::min((h-d-19)/2,w/5), cy = f-radius-13;
        p.ring(REAR,mid,cy,radius,6,BRASS).ring(REAR,mid,cy,radius-8,2,ICE);
        for (int i : {-1,0,1}) c.box(REAR,mid-4+i*14,cy-15-i*7,8,30,LOGO);
        c.box(PLAY,mid-49,f-9,98,9,MARBLE).box(PLAY,mid-51,f-11,102,2,BRASS);
        if (ch=='D') { rack(x+15,f,29,37,BRONZE); rack(r-44,f,29,37,BRONZE); }
        break;
    }
    case 'V': case 'B': case 'k':
        for (int u=x+23; u<r-22; u+=26) {
            c.box(REAR,u,f-22,5,20,BRONZE).box(REAR,u,f-12,15,4,ch=='k' ? OAK : MAUVE);
            c.box(REAR,u+9,y+9,2,h/4,EDGE).box(REAR,u+5,y+8+h/4,10,4,AMBER);
        }
        c.box(PLAY,x+26,f-17,w-52,4,ch=='B' ? WALNUT : MARBLE);
        for (int a : {x+32,r-36}) c.box(PLAY,a,f-13,4,13,BRASS);
        if (ch=='B') c.box(REAR,mid-32,f-49,64,13,LOGO);
        break;
    case 'R': case 'N': case 'Q': case 'w':
        if (ch=='N') for (int i=0;i<3;++i) c.box(REAR,x+21+i*(w-42)/3,y+23,(w-48)/3,22,MATTE)
            .box(REAR,x+24+i*(w-42)/3,y+26,(w-66)/3,15,COOL);
        if (ch=='w') { rack(r-49,f,34,high,SCALE); c.box(REAR,x+16,y+9,4,h-36,WRAP); }
        if (ch=='Q') fan(x+30,f-2,21);
        console(x+w/4,w/2);
        c.box(PLAY,x+15,f-10,w-30,10,ch=='R' ? MARBLE : TRAY);
        break;
    case 'e': case 'a': case 't':
        for (int u=x+29;u<r-28;u+=41) conduit(c,REAR,u-7,y+1,15,h-4,ch=='e' ? SCALE : FIN,JOINT);
        if (ch!='e') fan(mid,f-6,std::min(high/2,w/4));
        if (ch=='t') { fan(mid-64,f-10,18); fan(mid+64,f-10,18); }
        c.box(PLAY,x+11,f-7,w-22,7,JOINT);
        break;
    case 'c': case 'p': case 'H': case 'r':
        tank(mid-span/2,span,high,ch=='H' ? 12U : ch=='r' ? 24U : WATER);
        rack(x+10,f,21,32,SCALE); rack(r-31,f,21,37,RINSE);
        if (ch=='c') fan(x+37,f-12,22);
        break;
    case 'S': case 'G': case 'C': case 'W': {
        const int count = std::clamp((w-38)/31,2,7);
        for (int i=0; i<count; ++i) {
            const int u=mid-15*count+i*30, size=rand.in(21,std::max(24,high-9));
            c.box(REAR,u,f-size-9,23,size+6,EDGE).box(REAR,u+3,f-size-6,17,size-3,SKIN)
                .box(REAR,u+6,f-size+2,11,size-12,ch=='G'?MOSSF:ch=='S'?AMBER:COOL)
                .box(REAR,u+1,f-size-10,21,3,VITREOUS);
            if (ch=='G') c.box(REAR,u+10,f-25,3,15,OAK).box(REAR,u+8,f-29,10,8,MOSS);
        }
        c.box(PLAY,x+14,f-10,w-28,10,ch=='W'?look(313,97):VITREOUS);
        if (ch=='C') c.box(PLAY,mid-16,y,32,10,INLET).box(PLAY,mid-3,y+10,6,15,PLATE);
        break;
    }
    case 'E': case 'M': case 'T': case 'm': case 'f':
        // Travelling head over the work bed, with a different tool carriage.
        c.box(PLAY,mid-11,y,22,high/3,TRAY).box(PLAY,mid-25,y+high/3,50,7,JOINT)
            .box(PLAY,mid-7,y+high/3+7,14,ch=='M'?15:9,BRASS);
        c.box(PLAY,mid-42,f-12,84,12,SMUT).box(PLAY,mid-47,f-16,94,4,PLATE);
        for (int i : {-1,1}) c.box(REAR,mid+i*36-3,y+13,6,h-25,EDGE);
        if (ch=='T' || ch=='E') {
            const int v=f-high/2-7;
            p.ring(REAR,mid,v,high/3,5,ch=='T'?LOGO:MARK);
            for (int i : {-1,0,1}) c.box(REAR,mid+i*8-2,v-8+i*3,4,14,BRASS);
        }
        if (ch=='f') rack(mid-31,f-16,62,high/2,FIN);
        console(x+9,38);
        break;
    case 'L': case 'v': case 'h':
        c.box(REAR,x+15,f-41,w-30,17,JOINT).box(REAR,x+20,f-35,w-40,4,ch=='L' ? LRED : WRAP);
        for (int i=0;i<3;++i) c.box(REAR,mid-25+i*20,f-50,11,35,ch=='h'?look(312,96):RINSE);
        for (int u : {x+14,r-42}) c.box(PLAY,u,f-52,28,52,ch=='h'?FIREBRICK:SOUND)
            .box(PLAY,u+2,f-37,24,7,BRASS);
        if (ch=='h') c.box(PLAY,x+42,f-8,w-84,8,VITREOUS);
        break;
    case 'I': case 'F': case 'l': case 'g': case 's': {
        const int dx=rand.in(-w/6,w/6), u=mid+dx;
        c.box(REAR,x+8,y+12,w-16,6,JOINT).box(REAR,u-19,y+12,38,8,badge);
        for (int a : {-14,14}) c.box(REAR,u+a,y+19,2,h-51,WRAP);
        c.box(REAR,u-18,f-33,38,7,MATTE).box(REAR,u-24,f-26,48,24,ch=='I'?RINSE:ch=='F'?PANE:SCALE)
            .box(REAR,u-24,f-23,48,4,HAZARD);
        for (int i=0; i<(ch=='s'?4:2); ++i) c.box(PLAY,x+9+19*(i%2),f-14-14*(i/2),18,14,ch=='F'?VITREOUS:OAK);
        if (ch=='I') console(r-50,39);
        if (ch=='g') c.box(PLAY,mid-38,f-5,76,5,JOINT);
        break;
    }
    default: { // lockers, dry records, switch banks and battery cabinets
        const P stock = ch=='P'?WALNUT:ch=='b'?BRONZE:ch=='K'?VITREOUS:ch=='j'?MAUVE:TRAY;
        for (int u=x+17;u<r-36;u+=33) rack(u,f,30,rand.in(high-15,high),stock);
        if (ch=='b'||ch=='d') c.box(PLAY,x+11,f-9,w-22,9,SPLICE);
        break;
    }
    }
}

// No floor list is repeated. Each line sets width, clear storey pitch,
// service mix, partition bonds and which bay carries an outer cassette.
struct Estate {
    Canvas& c;
    uint64_t seed;
    Pen p;
    void floor(int x, int right, int f, int pitch, std::string_view row, int skin, int sector) const {
        const int w = right-x, y=f-pitch;
        int sum=0;
        for (const char ch : row) sum+=profile(ch).span;
        const P stock = sector==0 ? STONE : sector==1 ? SOUND : SMUT;
        c.box(PLAY,x,y,w,10,stock).box(PLAY,x,y+8,w,2,EDGE).box(PLAY,x,y,w,2,sector==0 ? MARBLE : JOINT);
        int done=0, i=0;
        for (const char ch : row) {
            const auto& b=profile(ch);
            const int start=x+done*(w-14)/sum;
            done+=b.span;
            const int end=x+done*(w-14)/sum, clear=end-start-14;
            const uint64_t key=hash(seed,start,y);
            if (clear<104) throw std::logic_error("bay too narrow for "+std::string(b.name)+" on "+std::string(row));
            space(c,b.name,start+14,y+10,clear,pitch-10);
            fit(c,start+14,y+10,clear,pitch-10,ch,key,sector);
            if (skin==i) {
                // The hung panel must clear every fixture, including the
                // moving head of a press and the sides of a chemical vat.
                const int edge = (ch=='H'||ch=='p'||ch=='r'||ch=='c'||ch=='E'||ch=='M'||
                                  ch=='T'||ch=='m'||ch=='f'||ch=='C') ? (clear-103)/2 : clear-23;
                if (edge>=48 && ch!='L' && ch!='v' && ch!='h')
                    cassette(c,start+24,y+10,std::min(126,edge),pitch-10,sector==2 || key%3==0);
            }
            c.box(PLAY,start,y+10,14,pitch-10,stock).box(PLAY,start+2,y+10,2,pitch-10,sector==0 ? BRASS : MATTE)
                .box(PLAY,start,y+10,14,6,JOINT).box(PLAY,start,f-14,14,14,sector==0 ? WALNUT : BOARD);
            if (sector==2 || key%7==3) c.box(PLAY,start+5,y+23,6,26,look(58,102)).box(PLAY,start+2,y+45,11,7,look(62,115));
            ++i;
        }
        c.box(PLAY,right-14,y+10,14,pitch-10,stock).box(PLAY,right-4,y+10,4,pitch-10,sector==0 ? BRASS : TRAY);
    }
    // The three visible saddles are the only physical paths between the
    // canopy and the stack. Cables continue behind the shear line.
    void transfer(int x, int right, int y) const {
        const int w=right-x;
        c.box(PLAY,x,y,w,13,JOINT).box(PLAY,x,y+50,w,10,PLATE);
        for (int i=0;i<10;++i) {
            const int a=x+i*(w-12)/10, b=x+(i+1)*(w-12)/10;
            p.line(PLAY,a+6,i%2?52+y:10+y,b+6,i%2?10+y:52+y,9,STONE);
            c.box(PLAY,a,y+10,12,44,JOINT).box(PLAY,a+2,y+21,8,12,BRASS);
        }
        c.box(PLAY,right-12,y,12,54,JOINT);
        conduit(c,MID,x,y+17,w,13,MARK,EDGE);
        c.box(REAR,x,y+38,w,5,WRAP);
        for (int u : {x+90,x+w/2,right-90}) {
            c.box(PLAY,u-13,y+60,26,76,PLATE).box(PLAY,u-19,y+60,38,13,JOINT)
                .box(PLAY,u-16,y+92,32,12,HAZARD).box(PLAY,u-5,y+95,10,6,HOT)
                .box(PLAY,u-23,y+122,46,14,JOINT);
            c.box(MID,u+21,y+21,9,116,INLET).box(MID,u+33,y+26,4,112,SPLICE);
        }
        space(c,"transfer manifold",x,y+13,w,37);
    }
    void bridge(int a,int b,int f,bool low) const {
        c.box(PLAY,a,f,b-a,10,JOINT).box(PLAY,a,f-64,b-a,6,TRAY);
        c.box(REAR,a,f-58,b-a,58,low ? PITCH : SHADE);
        for (int u=a;u<b;u+=32) c.box(REAR,u,f-58,2,58,MATTE);
        c.box(REAR,a,f-15,b-a,3,low?MARK:ICE);
        for (int i=0;i<4;++i)
            p.line(PLAY,a+i*(b-a)/4,i%2 ? f+1 : f-61,a+(i+1)*(b-a)/4,i%2 ? f-61 : f+1,6,low?OXIDE:ZINC);
        conduit(c,MID,a,f+12,b-a,8,FIN,JOINT);
        space(c,low?"goods crossing":"enclosed skyway",a,f-58,b-a,58);
    }
    void spine(int x,int bottom,int top,int width,int flues) const {
        c.box(PLAY,x,top,width,bottom-top,SMUT);
        c.box(PLAY,x+10,top+9,width-20,bottom-top-9,0);
        c.box(REAR,x+10,top+9,width-20,bottom-top-9,TRAY);
        for(int u=x+16;u<x+width-25;u+=24) {
            conduit(c,REAR,u,top+9,11,bottom-top-9,u%5==0?RUST:FIN,JOINT);
            c.box(REAR,u+15,top+12,4,bottom-top-12,WRAP);
        }
        for (int v=bottom-96;v>top+24;v-=96) {
            c.box(PLAY,x+10,v,width-20,6,GRATE);
            c.box(REAR,x+10,v-20,width-20,2,HAZARD);
            placard(c,REAR,x+12,v-39,28,MARK,HOT);
        }
        for(int i=0;i<flues;++i) {
            const int a=x+7+i*(width-12)/flues, h=83+i%2*52;
            c.box(PLAY,a,top-h,17,h,IRON).box(PLAY,a+3,top-h,4,h,ZINC)
                .box(PLAY,a-3,top-h,23,7,TRAY).box(PLAY,a,top-h+13,17,8,MARK)
                .box(PLAY,a-4,top-24,25,24,SMUT);
        }
        space(c,"fume riser",x+10,top+9,width-20,bottom-top-9);
    }
    void crown(int x,int y,int w,bool aerial) const {
        // Luminous Meridian insignia bolted to a louvred cooling hood.
        c.box(PLAY,x,y-64,w,64,TRAY).box(PLAY,x,y-65,w,6,JOINT);
        for (int u=x+12;u<x+w-118;u+=32)
            c.box(PLAY,u,y-54,25,46,FIN).box(PLAY,u,y-55,25,3,ZINC);
        for(int i=0;i<3;++i) c.box(PLAY,x+w-92+i*23,y-34-i*10,15,30,i==2?ICE:LOGO);
        if (aerial) {
            c.box(PLAY,x+38,y-129,9,65,IRON).box(PLAY,x+39,y-156,3,27,ZINC).box(PLAY,x+37,y-158,7,4,LRED);
            p.line(PLAY,x+42,y-128,x+5,y-61,4,EDGE).line(PLAY,x+42,y-128,x+79,y-61,4,EDGE);
        }
    }
    void city(int width) const {
        // Distant buildings share neither the perspective nor the window
        // grid of the labs. Leave a night sky between rooftop equipment.
        Rng g(hash(seed,0,13));
        for (int a=-30;a<width;) {
            const int w=g.in(61,215), top=g.in(325,1364), lift=g.in(20,80);
            const P v=g.pick(std::array{SOOT,MATTE,SLATE,DEEP});
            c.box(FAR,a,top,w,1744-top,v).box(FAR,a+15,top-lift,w-36,lift,v)
                .box(FAR,a+21,top-lift-80,4,80,IRON).box(FAR,a+21,top-lift-81,4,3,LRED);
            for (int y=top+20;y<1710;y+=38)
                if (g.chance(0.55)) {
                    const int len=g.in(12,w-12);
                    const P light=g.chance(0.27)?AMBER:NAVY;
                    for (int i=0;i<len;i+=16)
                        c.box(FAR,a+6+i,y,10,5,light).box(FAR,a+6+i,y+11,7,4,light);
                }
            a+=w+g.in(3,34);
        }
        c.box(PLAY,0,1984,width,64,BASALT).box(PLAY,0,1984,width,14,STONE);
        for (int u=13;u<width;u+=63) c.box(PLAY,u,1995,18,53,SMUT);
        const int west=84, east=width-84;
        for (int a : {0,east}) c.box(PLAY,a,1744,84,240,EARTH).box(PLAY,a,1744,84,12,ASPHALT)
            .box(PLAY,a,1803,84,45,DEEP).box(PLAY,a,1930,84,30,CLAY);
        c.box(PLAY,west,1744,east-west,12,STONE);
        for (int a : {west,east-23}) c.box(PLAY,a,1744,23,240,SMUT);
    }
    void works_lab() const {
        // A terraced public exchange. A wide piercing in the upper profile
        // separates it from the emissions plant on its eastern shoulder.
        city(2496);
        floor(107,2389,1984,122,"gsmlphrdtw",2,2);
        floor(107,2389,1862,118,"blpcjvgfka",7,2);
        floor(107,2389,1744,156,"RAPDVBAR",0,0);
        floor(192,2389,1588,120,"PKQNlGSch",5,0);
        floor(192,2389,1468,112,"NBKFCSSHep",1,1);
        floor(264,1652,1356,122,"WISQGH",0,1);
        floor(264,1652,1234,115,"MLFKSC",4,1);
        floor(264,1652,1119,147,"avtfd",2,2);
        floor(340,1652,972,113,"KTISWE",1,1);
        floor(340,1652,859,113,"GCFHL",3,1);
        floor(340,1652,746,110,"pcdbja",5,2);
        transfer(460,1420,500);
        floor(460,1420,500,124,"EIQS",1,1);
        floor(460,1420,376,112,"SLKM",0,1);
        floor(550,1330,264,98,"BPN",2,0);
        crown(672,166,510,true);
        spine(1652,1356,570,120,4);
        floor(1860,2389,1356,110,"scl",-1,2);
        floor(1860,2389,1246,126,"aet",1,2);
        floor(1860,2389,1120,109,"rhb",-1,2);
        floor(1860,2282,1011,124,"vf",0,2);
        spine(2282,1011,796,107,3);
        bridge(1772,1860,1170,true);
        bridge(1772,1860,939,false);
    }
    void campus() const {
        city(4096);
        // Freight spine and the public forum below three unrelated stacks.
        floor(107,3989,1984,124,"gplbjrwctsvfmeghad",3,2);
        floor(107,3989,1860,116,"pcfjalmgsdtrvbhekw",14,2);
        floor(107,3989,1744,148,"RADVPBQKLRNDAVB",1,0);
        floor(107,3989,1596,128,"PQNEVCWKSIKLHBFG",10,0);
        floor(214,3910,1468,112,"dprghmvajbctewlf",7,2);
        // West: fab. Closed clean floors. The projecting mass spectrometer
        // deck rides a narrower pair of wings below a tall extraction stack.
        floor(214,1260,1356,112,"WKMIC",3,1);
        floor(214,1260,1244,105,"SLQGF",0,1);
        floor(214,1260,1139,110,"apfbc",1,2);
        floor(112,1260,1029,130,"ETILC",3,1);
        floor(112,1260,899,110,"MHCFK",0,1);
        floor(112,1260,789,108,"eavtm",2,2);
        floor(112,1146,681,116,"WQMSG",4,1);
        floor(112,1146,565,128,"ELHT",1,1);
        floor(246,1146,437,111,"CISK",0,1);
        floor(246,1146,326,99,"dfea",3,2);
        crown(320,227,602,false);
        spine(1146,681,202,114,4);
        // Central stack. Only the three saddles below the suspended
        // optics wing can release it. Both crossings land below this joint.
        floor(1480,2700,1356,136,"AKPGR",3,0);
        floor(1480,2700,1220,119,"TWSCI",1,1);
        floor(1480,2700,1101,112,"QMGFN",2,1);
        floor(1480,2700,989,117,"bpcjev",4,2);
        floor(1480,2700,872,110,"GHCSE",0,1);
        floor(1480,2700,762,118,"MTKFL",3,1);
        transfer(1540,2640,508);
        floor(1540,2640,508,120,"QIESN",0,1);
        floor(1540,2640,388,112,"LMTW",2,1);
        floor(1690,2510,276,110,"PVBQ",2,0);
        crown(1770,166,691,true);
        // East: desalination and hot cells behind sacrificial skin, loads
        // picked up by external diagonal frames instead of a transfer floor.
        floor(2920,3910,1356,136,"gftm",2,2);
        floor(2920,3910,1220,110,"rsphd",0,2);
        floor(2920,3910,1110,122,"HCWTG",3,1);
        floor(2920,3910,988,132,"veac",2,2);
        floor(2920,3810,856,122,"rthf",0,2);
        floor(2920,3810,734,108,"SIHE",3,1);
        floor(3050,3810,626,132,"vcp",-1,2);
        floor(3050,3810,494,116,"aej",1,2);
        spine(3810,856,359,100,3);
        for (int v : {734,988,1220})
            p.line(PLAY,2925,v,2832,v+115,12,OXIDE).line(PLAY,2832,v+115,2926,v+231,12,JOINT);
        c.box(PLAY,2826,845,13,511,OXIDE);
        bridge(1260,1480,1301,true);
        bridge(1260,1480,913,false);
        bridge(1260,1480,737,true);
        bridge(2700,2920,1170,true);
        bridge(2700,2920,807,false);
    }
};
}
void research(Canvas& c, uint64_t seed, bool xl) {
    const meridian::Estate estate{c,seed,Pen{&c,0}};
    if (xl) estate.campus(); else estate.works_lab();
}
}
