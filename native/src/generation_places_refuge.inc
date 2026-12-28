// Last Shelter. The old blast vaults are embedded in the limestone. Everything added
// since the evacuation has to hang from a pour, reach a ledge, or stand on its own feet.
namespace editions {
int refuge_grade(int x, bool xl) {
    const int yard = xl ? 308 : 248;
    if (x >= 220 && x <= (xl ? 1260 : 1210)) return yard;
    if (xl && x >= 3060 && x < 4030) return 458;
    const int tilt = xl ? std::clamp((x - 1260) / 5, 0, 150) : std::clamp((x - 1210) / 8, 0, 94);
    const int ragged = R(22 * noise1(720, x, 78, 4) + 4 * noise1(720, x, 11, 9));
    return yard + tilt + ragged;
}

namespace refuge_detail {
constexpr P Cast = look(311, 94), Scar = look(311, 93), Soot = look(311, 92), Grit = look(58, 101),
    Rods = look(58, 102), Brick = look(57, 104), Glaze = look(57, 103), Felt = look(313, 97), Salt = look(313, 98),
    Pitted = look(64, 106), Ribs = look(64, 105), Storm = look(72, 107), Laminate = look(310, 90),
    Splice = look(314, 100), Lead = look(314, 99), Flue = look(68, 108), Fins = look(68, 109),
    Red = look(63, 110), Blue = look(63, 111), Warm = look(231, 112), Cool = look(231, 113),
    Bolt = look(62, 114), Patch = look(62, 115), SaltWater = 24;
enum Shell { Civil, Salvage, Sluice, Camp, Mine };
enum Use {
    Radio, Plot, Books, Filter, Vent, Diesel, Battery, Engine, Kiln, Lathe, Press, Winch,
    Sleep, Galley, Table, Linen, Stage, Shop, Distil, Lock, Bleach, Clinic, Bed, Ward,
    Sprout, Seed, Store, Tool, Cable, Cage, Valve, SaltPan, Tank, Bath, Pontoon, Time
};
struct Lot { const char* name; Use use; int width; };

struct Works {
    Canvas& c;
    uint64_t seed;
    bool xl;
    Pen p{&c, 0};
    // Cut a valley through successive beds, with seams that end on the cave wall.
    void hillside() const {
        const int end = xl ? 4288 : 3008, height = xl ? 1728 : 1280;
        constexpr std::array<P, 8> stone{ink::FACET,ink::SLATE,ink::DRESS,ink::DEEP,ink::FACET,ink::DRESS,ink::DEEP,ink::BASALT};
        for (int x = std::max(0,c.x0); x < std::min(end,c.x0+c.w); ++x) {
            const int top = refuge_grade(x, xl);
            int a = top;
            for (int i = 0; a < height; ++i) {
                const int skew = R(x * 0.041 + 17 * noise1(seed,x,144,12) + 4 * noise1(seed,x,17,i+23));
                const int b = (xl ? 336 : 276) + skew + i*84;
                if (b <= a) continue;
                p.box(PLAY,x,a,1,b-a,stone[static_cast<std::size_t>(i)%stone.size()],Ground)
                    .box(PLAY,x,b-4,1,4,ink::BASALT,Ground);
                a = b;
            }
            p.box(PLAY,x,top,1,9,ink::EARTH,Ground).box(PLAY,x,top+9,1,13,ink::CLAY,Ground);
            if ((x >= 220 && x < (xl ? 1260 : 1210)) || (xl && x >= 3060 && x < 4030))
                p.box(PLAY,x,top,1,12,ink::ASPHALT).box(PLAY,x,top+12,1,9,Scar);
            else p.box(PLAY,x,top,1,2,ink::MOSSDRY,Ground);
        }
        // Wrecked viaduct on the horizon, evaporator shells and the half pylons of the grid.
        for (int x = 10; x < end; x += 244) {
            const int h = refuge_grade(x,xl)-42-static_cast<int>(hash(seed,x)%120U);
            p.box(FAR,x,h,35,228,ink::SOOT).box(FAR,x-32,h,99,13,ink::BOARD);
            if (hash(seed,x)%3U) p.box(FAR,x+18,h,235,12,ink::BOARD);
            else p.line(FAR,x+24,h+4,x+140,h+49,11,ink::SOOT);
            if (x%5 != 0) continue;
            p.box(MID,x-26,h+35,104,177,Soot).box(MID,x-28,h+29,108,10,Pitted);
            p.box(MID,x,h-22,10,59,ink::IRON).box(MID,x+28,h+4,11,28,ink::IRON);
        }
    }

    // The rock face, the old adit behind it, and finally a lower wall behind that.
    // Each cave has a flat low point so the lakes do not start in motion.
    void cave(int x,int y,int w,int h,int depth) const {
        const int floor = y+h;
        p.box(FAR,x-12,y-10,w+24,h+20,ink::DEEP);
        for (int j=x; j<x+w; j+=52) {
            const int len = 42+static_cast<int>(hash(seed,j)%105U);
            p.box(MID,j,y,52,len,ink::BASALT).box(MID,j,floor-len,52,len,ink::FACET);
            if (j%13 < 4) p.box(MID,j+8,y,20,h,ink::BASALT).box(MID,j+4,y+len,28,18,ink::DRESS);
        }
        for (int j=x; j<x+w; ++j) {
            const double m = std::abs(2.0*(j-x+0.5)/w-1);
            const int shoulder = R((m*m*m)*(m*m*m)*h*0.32);
            const int a = y+shoulder+R(noise1(seed,j,80,13)*26+noise1(seed,j,13,22)*10);
            const int b = floor-std::max(0,shoulder/2+R(noise1(seed,j,94,33)*22)-11);
            p.clear(j,a,1,b-a).box(PLAY,j,a-9,1,9,ink::DEEP,Ground)
                .box(PLAY,j,b,1,9,ink::BASALT,Ground);
            if (b>floor-depth) p.box(PLAY,j,floor-depth,1,b-floor+depth,ink::WATER,Wet);
        }
        for (int j=12; j<w-12; j+=30) {
            const int a=static_cast<int>(hash(seed,x+j)%64U)+18;
            p.box(MID,x+j,y,7,a,ink::DRESS).box(MID,x+j+3,y+a,3,a/2,ink::FACET);
            if (j%9==0) p.box(MID,x+j,floor-77,5,77,ink::MOSSD);
        }
        p.box(MID,x,floor-depth-16,w,6,ink::MOSS).box(MID,x,floor-depth,w,depth,ink::SLATE);
    }
    // Three-way seam, enamel room stripe and the old cabinet doors on the other side.
    void lining(int u,int v,int w,int h,Shell shell,uint64_t n) const {
        const bool wet = shell==Sluice, old = shell==Civil;
        const P stock = old ? Grit : wet ? Felt : shell==Camp ? ink::OAK : shell==Mine ? Brick : Pitted;
        const P band = wet ? Glaze : old ? ink::BOARD : shell==Camp ? ink::PALE : Ribs;
        const P light = wet ? Cool : Warm;
        const int foot = v+h;
        p.box(MID,u-7,v-8,w+14,h+16,ink::SOOT);
        conduit(c,MID,u-5,v+h/2,w+10,12,wet ? Fins : ink::CUPIPE,Bolt);
        p.box(MID,u+18,v,7,h,ink::IRON).box(MID,u+12,v+26,20,7,ink::EDGE);
        p.box(REAR,u,v,w,h,stock).box(REAR,u,foot-23,w,23,band)
            .box(REAR,u,foot-25,w,2,wet ? Blue : Red).box(REAR,u,foot-2,w,2,ink::IRON);
        for (int a=u+13; a<u+w-15; a+=47) {
            p.box(REAR,a,v,2,h,ink::MATTE).box(REAR,a+2,v+7,1,h-14,ink::EDGE);
            const int d = 6+static_cast<int>(hash(n,a)%26U);
            p.box(REAR,a+3,v+1,4,d,wet ? Salt : old ? ink::SOOT : ink::RUST);
        }
        if (old && n%3==1) scab(c,REAR,u+6,v+16,32,17);
        if (n%4 || shell==Salvage) {
            const int x = u+w-46;
            p.box(REAR,x,v+13,36,27,ink::MATTE).box(REAR,x+3,v+16,30,21,0)
                .box(REAR,x+16,v+15,3,22,ink::RUST).box(REAR,x+1,v+38,39,3,Patch);
        }
        // Steam wakes and shell scars. Keep the runs coarse enough that a
        // torn face exposes a pattern as well as a material change.
        if (shell==Sluice || shell==Mine || shell==Salvage) {
            for(int j=u+14;j<u+w-28;j+=61) {
                const int d=static_cast<int>(hash(n,j)%27U)+9;
                p.box(REAR,j,v+4,8,d,wet ? Salt : Soot).box(REAR,j+4,v+4,2,d+11,wet ? ink::VERDI : ink::RUST);
            }
        }
        if (old && w>165) {
            p.box(REAR,u,v,14,h,Soot).box(REAR,u+2,v+22,8,21,Fins)
                .box(REAR,u+3,foot-9,7,4,Patch);
            p.line(REAR,u+9,v+21,u+29,v+2,6,Soot);
        }
        p.box(REAR,u,v+2,w,4,wet ? Fins : Splice).box(REAR,u,v+6,w,1,ink::RUBBER);
        placard(c,REAR,u+8,v+5,26,wet ? Blue : Red,light);
        if (w>142) p.box(REAR,u+w/2-4,v+7,28,4,ink::IRON)
            .box(REAR,u+w/2-2,v+11,23,3,wet ? ink::CYAN : ink::LAMP);
    }

    void rotor(int x,int y,int r,P stock) const {
        p.disc(REAR,x,y,r,ink::MATTE).ring(REAR,x,y,r,3,stock).ring(REAR,x,y,r-4,1,ink::EDGE)
            .box(REAR,x-r+4,y-2,2*r-8,4,stock).box(REAR,x-2,y-r+4,4,2*r-8,stock)
            .disc(REAR,x,y,5,ink::BRASS);
    }

    // Small parts are dressed on the wall. Tall plant, dry goods, beds, and vats
    // touch the slab on Play so a cut can take them away with it.
    void fit(int u,int v,int w,int h,Use use,uint64_t n) const {
        const int f=v+h, m=u+w/2, r=u+w;
        Rng roll(n);
        switch (use) {
        case Radio: case Plot: case Books: case Time: {
            const int y=f-39;
            p.box(REAR,u+9,y-6,w-18,29,ink::MATTE);
            if (use==Plot) {
                p.box(REAR,u+13,y-4,w-26,24,ink::TILE);
                for(int j=u+16;j<r-23;j+=11) {
                    const int tall=roll.in(6,12);
                    const int offset=roll.in(0,8);
                    p.box(REAR,j,y+offset,10,tall,j%3 ? ink::MOSSD : ink::CUPIPE);
                }
            } else if (use==Time) {
                for (int j=u+30;j<r-20;j+=45)
                    p.disc(REAR,j,y+8,12,ink::PALE).line(REAR,j,y+8,j+4,y+1,2,ink::MATTE).box(REAR,j-7,y+8,9,2,ink::IRON);
            } else for (int j=u+12;j<r-33;j+=32) {
                if (use==Radio) p.box(REAR,j,y-3,29,18,ink::NAVY).box(REAR,j+3,y,20,9,ink::CYAN).box(REAR,j+24,y+8,3,3,Warm);
                else for (int i=0;i<4;++i) p.box(REAR,j+i*7,y+roll.in(2,5),6,15,i%3 ? Brick : ink::PALE);
            }
            p.box(PLAY,u+14,f-14,w-28,4,ink::OAK);
            for (int j=u+17;j<=r-16;j+=35) p.box(PLAY,j,f-10,4,10,ink::TAR).box(REAR,j+4,f-19,14,5,ink::IRON);
            break;
        }
        case Vent: case Diesel: case Engine: case Winch: case Valve: {
            const int radius=std::min({26,(w-34)/3,(h-21)/2});
            const int axle=use==Vent ? m : u+w*2/3;
            const int y=f-7-radius;
            const P body = use==Vent || use==Valve ? Blue : Red;
            if (use!=Vent) {
                const int s=axle-radius-u-11;
                p.box(PLAY,u+8,f-30,s,30,body).box(PLAY,u+8,f-8,s,8,Bolt);
                for (int j=u+12;j<u+s-3;j+=11)
                    p.box(PLAY,j,f-35,7,8,ink::IRON).box(PLAY,j,f-25,5,14,Fins);
                if (use==Diesel || use==Engine) conduit(c,PLAY,u+13,v,7,h-30,Flue,ink::MATTE);
                if (use==Winch) p.box(PLAY,r-18,v,5,h-8,Lead).box(PLAY,r-20,f-9,9,9,Bolt);
            }
            rotor(axle,y,radius,body);
            p.box(PLAY,u+4,f-6,w-8,6,Bolt);
            if (use==Valve) p.box(REAR,r-12,v,10,h,Flue).box(REAR,axle,y,r-axle-10,4,ink::VERDI);
            if (use==Vent) for (int j : {m-radius-17,m+radius+3}) p.box(REAR,j,v,13,h-6,Fins);
            break;
        }
        case Filter: case Distil: case Battery: case Bleach: {
            const P skin = use==Filter ? Salt : use==Battery ? Red : use==Bleach ? ink::BONE : ink::VERDI;
            conduit(c,REAR,u,v+16,w,6,use==Battery ? Lead : Flue,Bolt);
            for (int j=u+10;j<r-24;j+=30) {
                const int high = std::min(h-24,roll.in(29,56));
                p.box(REAR,j+6,v+21,6,h-21,Fins).box(PLAY,j,f-high,20,high,skin)
                    .box(PLAY,j+2,f-high+2,2,high-4,ink::EDGE).box(PLAY,j+14,f-high,6,high,ink::MATTE)
                    .box(PLAY,j-1,f-8,22,4,Bolt).box(PLAY,j-1,f-high+4,22,3,Patch);
                if (use==Battery) p.box(PLAY,j+7,f-high+10,4,4,Warm);
                if (use==Bleach) p.box(PLAY,j+6,f-high+12,6,high-24,Laminate);
            }
            break;
        }
        case Lathe: case Press: case Kiln: {
            const int head=std::min(h-16,50);
            p.box(PLAY,u+13,f-19,w-26,19,Ribs).box(PLAY,u+16,f-19,w-32,4,Bolt);
            if (use==Kiln) {
                p.box(PLAY,m-28,f-head,56,head-18,look(312,96)).box(PLAY,m-17,f-head+5,34,head-23,ink::CHAR)
                    .box(PLAY,m-12,f-27,24,8,ink::LAMBER).box(PLAY,m-5,v,10,h-head,ink::PIPE);
            } else if (use==Lathe) {
                p.box(PLAY,u+18,f-39,26,23,ink::NAVY).box(PLAY,r-43,f-34,22,16,ink::NAVY)
                    .box(PLAY,u+44,f-29,w-87,5,ink::ZINC).box(PLAY,m,f-26,7,10,Red);
                p.box(REAR,m-10,v+12,21,12,ink::IRON).box(REAR,m-7,v+14,14,6,ink::COOL);
            } else {
                p.box(PLAY,m-28,f-head,8,head,ink::IRON).box(PLAY,m+20,f-head,8,head,ink::IRON)
                    .box(PLAY,m-28,f-head,56,7,Red).box(PLAY,m-8,f-head+7,16,12,ink::HAZARD);
            }
            for(int j=u+20;j<r-24;j+=30) p.box(PLAY,j,f-12,22,8,Fins);
            break;
        }
        case Sleep: case Bed: case Ward: case Clinic: {
            const int count = (w-12)/46;
            for (int j=0;j<count;++j) {
                const int a = m-count*23+j*46;
                const int tiers = use==Sleep ? std::clamp((h-20)/18,1,3) : 1;
                const int high = 18*tiers;
                const P metal = use==Sleep ? ink::RUST : ink::ZINC;
                p.box(PLAY,a,f-high,3,high,metal).box(PLAY,a+36,f-high,3,high,metal);
                for (int i=0;i<tiers;++i) {
                    const int y=f-i*18-8;
                    p.box(PLAY,a+2,y,35,4,ink::OAK).box(PLAY,a+3,y-5,32,5,j%2 ? ink::BONE : ink::PALE)
                        .box(PLAY,a+4,y-7,7,3,ink::PLASTER);
                    if (use==Sleep || use==Bed) p.box(PLAY,a+15,y-6,20,6,j%2 ? Red : ink::NAVY);
                }
                if (use==Ward || use==Clinic) {
                    p.box(REAR,a+2,f-40,19,14,ink::IRON).box(REAR,a+4,f-38,14,7,ink::COOL)
                        .box(REAR,a+23,f-33,2,20,ink::RUBBER);
                    p.box(PLAY,a+34,f-42,3,26,ink::ZINC).box(PLAY,a+27,f-42,7,12,ink::PANE);
                }
            }
            if (use==Clinic || use==Ward) {
                p.box(REAR,m-3,v+12,6,18,ink::PALE).box(REAR,m-9,v+18,18,6,ink::PALE);
                if (use==Ward) p.box(REAR,u+12,v+14,8,h-15,Blue);
            }
            break;
        }
        case Galley: case Table: case Shop: case Stage: {
            const bool canteen = use==Galley || use==Shop;
            const int count = std::max(1,w/80);
            if (canteen) {
                p.box(REAR,u+4,f-38,w-8,5,ink::TAR);
                for(int j=u+8;j<r-19;j+=18) p.box(REAR,j,f-47,12,9,j%5 ? ink::VERDI : ink::BRASS);
                if (use==Galley) p.box(PLAY,u+6,f-33,28,33,ink::RUST)
                    .box(PLAY,u+14,v,9,h-33,ink::PIPE).box(PLAY,u+12,f-26,17,9,ink::AMBER);
            }
            for (int j=0;j<count;++j) {
                const int a= m-count*39+j*78;
                p.box(PLAY,a+14,f-16,48,4,ink::OAK).box(PLAY,a+18,f-12,4,12,ink::TAR)
                    .box(PLAY,a+53,f-12,4,12,ink::TAR);
                if (!canteen) {
                    p.box(PLAY,a+7,f-9,6,9,ink::TAR).box(PLAY,a+63,f-9,6,9,ink::TAR);
                    p.box(REAR,a+24,f-23,9,7,ink::BRASS);
                } else for (int i=0;i<3;++i) p.box(PLAY,a+16+i*14,f-24,8,8,i%2 ? Red : ink::BONE);
            }
            if (use==Stage) p.box(REAR,u+18,v+12,w-36,h-36,ink::TILE)
                .box(REAR,m-26,v+17,52,5,ink::MATTE).box(REAR,m-7,v+22,14,10,ink::RUST);
            break;
        }
        case Cage: case Cable: case Linen: case Lock: {
            if (use==Cage) {
                p.box(REAR,m-31,v,62,h,ink::MESH);
                p.box(PLAY,m-30,v,5,h,ink::IRON).box(PLAY,m+25,v,5,h,ink::IRON)
                    .box(PLAY,m-25,f-49,50,3,Bolt).box(PLAY,m-25,f-9,50,9,Bolt);
                p.box(PLAY,m-5,v,10,h-49,Lead);
                p.box(REAR,m-22,f-45,44,38,Storm).box(REAR,m-2,f-45,4,38,ink::IRON);
                break;
            }
            if (use==Lock) {
                p.box(PLAY,m-8,v,16,h,ink::IRON).box(PLAY,m-5,v,10,h,Bolt)
                    .box(PLAY,m-8,f-46,16,8,ink::HAZARD).box(PLAY,m-6,f-31,12,7,Laminate);
                p.box(PLAY,m-16,f-26,8,12,Red).box(PLAY,m-14,f-23,4,3,Warm);
            }
            if (use==Cable) {
                conduit(c,PLAY,u,v+8,w,6,Lead,Patch);
                for (int j=u+30;j<r-22;j+=48) rotor(j,f-21,19,ink::CUPIPE);
            } else {
                p.line(REAR,u,v+17,r-12,v+22,2,ink::RUBBER);
                for (int j=u+8;j<r-21;j+=22) {
                    if (use==Linen) p.box(REAR,j,v+17+(j-u)*5/w,16,roll.in(17,26),j%4 ? ink::BONE : Blue);
                    p.box(PLAY,j,f-27,18,27,j%4 ? ink::NAVY : Pitted).box(PLAY,j+3,f-21,9,2,Fins)
                        .box(PLAY,j+13,f-14,3,3,ink::BRASS);
                }
            }
            break;
        }
        case Sprout: case Seed: {
            const int beds=std::max(1,(w-8)/56);
            for (int j=0;j<beds;++j) {
                const int a = m-beds*28+j*56;
                p.box(PLAY,a,f-13,48,13,ink::TAR).box(PLAY,a+4,f-13,40,6,ink::PEAT)
                    .box(PLAY,a,f-7,48,2,Bolt).box(REAR,a+2,f-46,44,6,ink::MATTE)
                    .box(REAR,a+6,f-41,34,2,use==Sprout ? ink::LGREEN : ink::LAMBER);
                for (int i=0;i<4;++i) {
                    const int l=roll.in(9,21), q=a+6+10*i;
                    p.box(PLAY,q,f-13-l,3,l,ink::MOSSD).box(PLAY,q-3,f-13-l,10,7,use==Sprout ? ink::MOSSF : ink::MOSSDRY);
                }
            }
            break;
        }
        case Store: case Tool: {
            for (int j=u+8;j<r-28;j+=38) {
                const int tiers=roll.in(1,std::max(1,(h-18)/20));
                for (int i=0;i<tiers;++i) {
                    const int y=f-(i+1)*20;
                    p.box(PLAY,j,y,29,20,use==Store ? ink::OAK : Pitted).frame(PLAY,j,y,29,20,3,use==Store ? ink::TAR : ink::IRON)
                        .box(PLAY,j+9,y+6,11,5,use==Store ? ink::BONE : Red);
                }
                if (use==Tool) p.box(REAR,j,v+20,32,4,ink::MATTE).box(REAR,j+6,v+17,5,16,ink::BRASS);
            }
            break;
        }
        case Bath: case Tank: case SaltPan: case Pontoon: {
            const int depth=use==Tank ? h-24 : use==Bath ? 16 : use==Pontoon ? 10 : 28;
            const int wall=r-16;
            p.box(PLAY,u,f-depth,w,depth,use==SaltPan ? SaltWater : ink::WATER,Wet)
                .box(PLAY,u,f-depth-3,7,depth+3,Glaze).box(PLAY,wall,f-depth-4,6,depth+4,use==Tank ? Laminate : Felt)
                .clear(wall+6,f-depth,10,depth);
            if (use==Tank) {
                for (int j=u+24;j<wall-12;j+=42)
                    p.box(REAR,j,v+9,9,h-9,Fins).box(REAR,j-4,v+15,17,5,ink::ZINC);
                p.box(PLAY,wall-3,f-depth-7,12,6,ink::HAZARD);
            } else if (use==SaltPan) {
                // Under the white tide mark there is one capillary leak. The salt
                // lining arrests it. Open a second row to defeat this seal.
                p.box(PLAY,wall,f-depth-4,16,4,Bolt).clear(wall,f-8,6,1).box(PLAY,wall,f-9,6,1,Salt).box(PLAY,wall,f-7,6,1,Salt);
            } else if (use==Bath) {
                for (int j=u+20;j<wall-16;j+=36) p.box(REAR,j,v,5,22,Flue).box(REAR,j-5,v+21,15,4,ink::BRASS);
            } else {
                p.box(PLAY,u+2,f-depth-1,w/2,3,ink::OAK).box(PLAY,m-7,f-depth,6,depth,ink::TAR);
                p.box(REAR,m+6,f-21,32,9,ink::RUST).box(REAR,m+11,f-12,23,3,ink::OAK);
            }
            break;
        }
        }
    }

    // A row is a set of neighbouring bays, with its own depth and framing. The
    // heavy cast row is waterproofed outside the rebar. The later rows use paired
    // light rails and bolt to the old concrete without extending its width.
    void row(int x,int y,int h,Shell shell,std::initializer_list<Lot> lots) const {
        const int t = shell==Civil ? 12 : shell==Sluice ? 9 : shell==Mine ? 8 : 5;
        const bool cast = shell==Civil || shell==Sluice;
        int width=t;
        for (const auto& lot:lots) width+=lot.width+t;
        const P wall = shell==Civil ? Cast : shell==Sluice ? Felt : shell==Mine ? Brick : shell==Salvage ? Bolt : ink::TAR;
        const P trim = shell==Civil ? Rods : shell==Sluice ? Salt : shell==Mine ? ink::RUST : Patch;
        p.box(PLAY,x,y,width,h+t,wall).box(PLAY,x,y,width,2,trim).box(PLAY,x,y+h,width,2,trim);
        p.box(REAR,x,y,width,h+t,cast ? Soot : ink::MATTE);
        int a=x+t;
        for (const auto& lot:lots) {
            const auto n=hash(seed,a,y);
            const int b=a+lot.width;
            space(c,lot.name,a,y+t,lot.width,h-t);
            p.clear(a,y+t,lot.width,h-t);
            lining(a,y+t,lot.width,h-t,shell,n);
            fit(a,y+t,lot.width,h-t,lot.use,n);
            if (cast) {
                p.box(PLAY,a-3,y+5,2,h,trim).box(PLAY,b+1,y+5,2,h,trim);
                // Cornice plates, waterline and a barrable door in each cross wall.
                p.box(PLAY,a,y+t,6,5,trim).box(PLAY,b-6,y+t,6,5,trim);
                if (b<x+width-t)
                    p.box(PLAY,b,y+h-42,t,42,ink::IRON).box(PLAY,b+1,y+h-39,t-2,35,shell==Civil ? Pitted : Glaze)
                        .box(PLAY,b,y+h-38,t,4,ink::HAZARD).box(PLAY,b+2,y+h-28,t-4,6,Laminate);
                if (lot.use==Tank || lot.use==SaltPan) p.box(PLAY,a,y+h-2,lot.width,2,Glaze);
            } else {
                p.box(PLAY,a-t,y,2,h,trim).box(PLAY,b,y,2,h,trim);
                p.box(PLAY,a-t,y,10,5,Bolt).box(PLAY,b-6,y,10,5,Bolt);
                // Awning broken back to its stiles in some bays, intact in others.
                const int drop=7+static_cast<int>(n%9U);
                p.box(PLAY,a,y+t,lot.width/3,drop,shell==Camp ? ink::OAK : Pitted)
                    .box(PLAY,a,y+t+drop,lot.width/3,2,trim);
                if (n%4==1) p.box(PLAY,b-7,y+t,4,h/2,Laminate);
            }
            a=b+t;
        }
    }

    // A short shaft of daylight with the remains of a winding platform on one lip.
    void throat(int x,int mouth,int foot) const {
        const int top=refuge_grade(x,xl);
        for (int y=top-75;y<foot;++y) {
            const int lip=std::max(0,y-top-42);
            const int m=x+R(noise1(seed,lip,46,314)*19)+(lip/6);
            const int width=mouth+lip/5+R(noise1(seed,lip,19,315)*11);
            p.clear(m-width/2,y,width,1);
        }
        p.box(PLAY,x-mouth/2-125,top-5,147,17,Scar).box(PLAY,x-mouth/2-125,top+12,55,45,Soot)
            .box(PLAY,x-mouth/2-96,top-112,12,110,Bolt)
            .box(PLAY,x-mouth/2-44,top-112,12,110,ink::IRON)
            .line(PLAY,x-mouth/2-93,top-12,x-mouth/2-36,top-105,5,Pitted)
            .box(PLAY,x-mouth/2-115,top-121,144,13,Patch)
            .box(PLAY,x-mouth/2+16,top-111,4,91,Lead)
            .box(PLAY,x-mouth/2+11,top-23,14,8,ink::HAZARD);
        p.box(REAR,x-mouth/2-95,top-75,58,46,Ribs)
            .box(REAR,x-mouth/2-83,top-71,39,19,ink::PANE);
        rotor(x-mouth/2-60,top-97,15,Red);
    }
    void vent(int x,int y,int stop,bool wet) const {
        p.box(PLAY,x,y,36,stop-y,wet ? Felt : Soot).box(PLAY,x+7,y,22,stop-y,Fins)
            .box(PLAY,x-8,y,52,10,Bolt).box(PLAY,x-5,y+7,46,4,ink::HAZARD);
        conduit(c,PLAY,x+7,y+22,22,stop-y-22,wet ? Flue : Pitted,Patch);
        p.box(PLAY,x-3,y+11,42,14,ink::GRATE).box(PLAY,x+2,y+12,4,12,ink::IRON)
            .box(PLAY,x+31,y+12,4,12,ink::IRON);
        p.box(PLAY,x+8,y-4,4,4,ink::LRED);
    }
    // Outriggers bridge an active void. Bearings on the Play layer are
    // separated from the catenary drawing and the high-pressure line in back.
    void viaduct(int x,int y,int w,int depth) const {
        const int n=std::max(2,w/84);
        p.box(PLAY,x,y,w,9,Bolt).box(PLAY,x,y+depth,w,6,Pitted)
            .box(PLAY,x,y+1,w,3,ink::HAZARD).box(REAR,x,y,w,depth,ink::MESH);
        for (int j=0;j<n;++j) {
            const int a=x+j*w/n, b=x+(j+1)*w/n;
            p.line(PLAY,a,y+6,(a+b)/2,y+depth,5,ink::IRON)
                .line(PLAY,(a+b)/2,y+depth,b,y+6,5,ink::IRON)
                .box(PLAY,(a+b)/2-7,y+depth-2,14,8,Patch)
                .box(PLAY,a,y+6,5,depth-6,ink::RUST);
        }
        conduit(c,MID,x,y+depth+10,w,12,Flue,Ribs);
        for (int j=0;j<w;j+=14) {
            const double frac=2.0*j/w-1;
            const int sag=R((1-frac*frac)*57);
            p.box(REAR,x+j,y+depth+8,3,sag,ink::IRON).box(REAR,x+j,y+depth+7+sag,14,4,Lead);
        }
    }
    void strut(int x,int y,int end,int w) const {
        p.box(PLAY,x,y,9,end-y,Bolt).box(PLAY,x+w-9,y,9,end-y,Bolt)
            .box(PLAY,x-11,y,w+22,14,Rods).box(PLAY,x-8,end-21,w+16,21,Grit);
        for(int j=y+13;j<end-14;j+=68) {
            const int stop=std::min(j+68,end-12);
            p.line(PLAY,x+4,j,x+w-4,stop,5,ink::RUST)
                .line(PLAY,x+w-4,j,x+4,stop,4,Patch)
                .box(PLAY,x-2,j,w+4,6,ink::HAZARD);
        }
    }
    // Asymmetric outer caisson. The roof has two separate pours, and a
    // waterproof seam. At the overhang the old bottom beam has lost its cover.
    void caisson(int x,int y,int w,int h) const {
        p.box(PLAY,x-18,y,w+36,h,Scar).box(PLAY,x,y-24,w,24,Grit)
            .box(PLAY,x,y-12,w,4,ink::ASPHALT).box(PLAY,x-8,y+h,w+16,23,Cast)
            .box(PLAY,x+4,y+h+23,w-8,7,ink::SOOT);
        for (int i=0;i<18;++i) {
            const int a=R(std::sqrt(18.0*18.0-i*i));
            p.box(PLAY,x-a,y-i-1,w+2*a,1,i>=8 && i<12 ? ink::ASPHALT : Grit);
        }
        for (int a=x+22;a<x+w-12;a+=77) {
            p.box(PLAY,a,y+h,10,21,Rods).box(PLAY,a-6,y+h+17,22,7,Patch)
                .box(PLAY,a-6,y-23,25,5,ink::SOOT);
            if (hash(seed,a)%4U==1U) scab(c,PLAY,a-15,y+h+3,42,21);
        }
        for (int j=y+12;j<y+h-14;j+=37)
            p.box(PLAY,x-18,j,17,4,ink::RUST).box(PLAY,x+w,j,18,4,Rods);
    }
    // A broad stencil big enough to read across the chamber.
    void badge(int x,int y,int scale,int number) const {
        constexpr std::array<int,10> digits{119,36,93,109,46,107,123,37,127,111};
        p.box(REAR,x-2*scale,y-scale,13*scale,9*scale,ink::NAVY)
            .frame(REAR,x-2*scale,y-scale,13*scale,9*scale,2,ink::EDGE);
        for(int i=0;i<2;++i) {
            const int mask=digits[static_cast<std::size_t>(i ? number%10 : number/10)];
            for(int j=0;j<7;++j) if(mask & (1<<j)) {
                const int a=x+5*i*scale;
                if(j%3==0) p.box(REAR,a,y+j*scale,4*scale,scale,ink::BONE);
                else p.box(REAR,a+(j%3==1 ? 0 : 3*scale),y+3*(j/3)*scale,scale,4*scale,ink::BONE);
            }
        }
    }
    void straps(int x,int y,int bottom,int width) const {
        for (int a : {x+16,x+width/2,x+width-16}) {
            p.box(PLAY,a-3,y,6,bottom-y,ink::IRON)
                .box(PLAY,a-10,y,20,12,Patch).box(PLAY,a-7,y+12,14,8,ink::HAZARD)
                .box(PLAY,a-9,bottom-9,18,11,Bolt).box(PLAY,a-1,y+19,2,bottom-y-28,ink::RUST);
        }
        // An old cradle still visible behind the ward. No material on Play.
        p.box(MID,x+width/2-36,y,72,bottom-y+124,ink::SOOT);
        for(int a : {x+width/2-39,x+width/2+31})
            conduit(c,MID,a,y,8,bottom-y+139,Fins,ink::RUST);
    }
    void breakwater(int x,int y,int w,int h) const {
        p.box(PLAY,x,y,w,h,Scar).box(PLAY,x+9,y,w-18,h,Soot)
            .box(PLAY,x-8,y,w+16,15,Grit).box(PLAY,x+4,y+12,w-8,6,ink::HAZARD);
        for (int j=y+32;j<y+h-48;j+=48) {
            p.box(PLAY,x-4,j,w+8,6,Patch).box(PLAY,x+8,j-4,w-16,4,Rods);
            if(j%7<2) scab(c,PLAY,x+12,j+7,23,18);
        }
    }

    void first_settlement() const {
        cave(504,369,2060,800,74);
        throat(1650,155,445);
        anchors(983,634,296,489);
        anchors(1760,372,316,677);
        caisson(188,302,1184,364);
        vent(304,119,302,false);
        vent(1218,155,302,false);
        vent(2770,185,392,true);
        gantry(2438,342,199,170);
        scar_rail(1092,695,246);
        scar_rail(2351,984,135);
        // The checkpoint and improvised drying court on the camouflaged roof.
        row(481,164,79,Salvage,{{"Weather post",Radio,164},{"Scavenger intake",Lock,153},{"Rag sorters",Linen,232}});
        p.box(PLAY,475,248,588,11,Scar).box(PLAY,439,155,639,11,ink::RUST)
            .box(PLAY,514,94,8,62,ink::IRON).box(PLAY,492,109,48,3,Patch)
            .box(PLAY,518,88,3,8,Warm);
        // Four levels of the civil defence shell. Command and air above,
        // quarters and infirmary between, then diesel and food under the raft.
        row(188,302,82,Civil,{{"Decontamination lock",Lock,162},{"Radio exchange",Radio,204},{"Roll call",Time,240},
            {"Command map",Plot,322},{"Positive air filters",Filter,184}});
        row(188,384,92,Civil,{{"Officers' quarters",Bed,215},{"Sanitary stores",Store,195},{"Canteen",Table,276},
            {"Galley",Galley,174},{"Resident bunks",Sleep,252}});
        row(188,476,88,Civil,{{"Hand crank lift",Cage,122},{"Rations",Shop,198},{"Cots",Sleep,166},
            {"Civil registry",Books,229},{"Ward waiting room",Bed,190},{"Surgery",Clinic,195}});
        row(188,564,90,Civil,{{"Emergency cells",Battery,210},{"Station diesel",Diesel,268},{"Air return",Vent,163},
            {"Seed trays",Seed,189},{"Fungal nursery",Sprout,282}});
        // The east refrigeration cut is higher than the wet works and sits
        // within bedrock. An independent brine vessel seals a pinhole on start.
        caisson(2138,392,706,268);
        row(2138,392,78,Civil,{{"Pressure suits",Linen,153},{"East lock",Lock,118},{"Wound dressing",Clinic,161},{"Cold-chain archive",Store,214}});
        row(2138,470,95,Civil,{{"Respirator cages",Filter,218},{"Clinic generator",Engine,253},{"Quarantine",Ward,187}});
        row(2138,565,83,Civil,{{"Incinerator",Kiln,181},{"Rescue coil",Cable,133},{"Service lockers",Tool,160},{"Decon shower",Bath,172}});
        // The first railway ran under the road. Its transfer truss carries a
        // covered street and, much later, the two-storey ward over the lake.
        viaduct(1368,555,776,44);
        row(1372,487,68,Salvage,{{"Scrap market",Shop,206},{"Water ration counter",Table,157},
            {"Bedroll exchange",Linen,155},{"Cable rewind",Cable,223}});
        straps(1440,602,734,510);
        row(1440,734,72,Camp,{{"Ward night desk",Radio,135},{"Rebuilt sick bay",Ward,216},{"Sterile bay",Bleach,139}});
        row(1440,806,78,Camp,{{"Sheltered sleeping loft",Bed,239},{"Convalescence",Clinic,256}});
        badge(1691,638,7,17);
        // The western rail crew welded their shop right under the old raft.
        strut(646,694,755,60);
        strut(978,694,755,72);
        strut(799,921,1172,72);
        row(419,754,80,Salvage,{{"Frame cutters",Lathe,186},{"Stamping",Press,179},{"Swage shop",Kiln,162},{"Jig stock",Tool,195}});
        row(419,834,89,Mine,{{"Rail winch",Winch,203},{"Runner overhaul",Engine,302},{"Reclaimed axles",Store,210}});
        // The wet side grew down to the lake. The high brine pan sits
        // directly over the treated water with a single slab between them.
        breakwater(2160,952,91,221);
        row(2080,688,96,Sluice,{{"East saline pan",SaltPan,251},{"Distillers",Distil,230},{"Resin exchange",Filter,221}});
        row(1995,784,102,Sluice,{{"Treated water header",Tank,230},{"Pump governor",Valve,206},
            {"Potable station",Bleach,165},{"Filter spares",Tool,177}});
        row(2060,886,91,Sluice,{{"Lake lift pump",Engine,217},{"Settling beds",Bath,235},{"Greywater return",Filter,250}});
        strut(1175,1055,1171,52);
        row(1104,984,72,Salvage,{{"Lower ferry mooring",Pontoon,155},{"Net repair loft",Tool,130}});
        // No false support between the ward and shore. The old lake main
        // and access ladder pass behind the straps and stay after their cut.
        conduit(c,MID,959,931,1141,16,Flue,Patch);
        conduit(c,MID,1300,656,20,323,Ribs,Bolt);
        for(int j=679;j<977;j+=15) p.box(REAR,1293,j,39,3,ink::RUST);
        p.box(REAR,1294,681,3,293,ink::IRON).box(REAR,1327,681,3,293,ink::IRON);
        badge(992,697,5,4);
        shutter(994,314,121,35);
        washing(1096,674,1341,719);
        washing(2128,632,1920,681);
        winch_way(1150,861,1388,974);
        vent_face(189,471,247);
        broken_walk(2124,1000,256,true);
        ruins(2132,341,7);
        ladder(412,653,754);
        ladder(2004,566,750);
        spill_stains(2180,984,335);
        strewn(510,946,107);
        strewn(1821,1130,142);
    }

    // A rain shutter hung from a single cheek. The bolt is the only physical
    // attachment. Behind the panel is an independently furnished room.
    void shutter(int centre,int top,int w,int h) const {
        const int x=centre-w/2,y=top+14;
        p.box(PLAY,centre-2,top,4,15,ink::RUST)
            .box(PLAY,centre-3,top+5,6,4,ink::HAZARD)
            .box(PLAY,x,y,w,h,Pitted).box(PLAY,x,y,w,4,Bolt)
            .box(PLAY,x,y+h-3,w,3,ink::IRON);
        for (int u=x+5;u<x+w-4;u+=14) {
            p.box(PLAY,u,y+4,2,h-7,ink::MATTE).box(PLAY,u+2,y+4,1,h-7,ink::ZINC);
            if(u<x+w/3) p.clear(u+4,y+9,6,h-15);
        }
        p.box(PLAY,x+17,y+6,22,7,Patch).box(PLAY,x+w-33,y+6,20,h-13,Ribs)
            .box(PLAY,x+w-32,y+7,7,6,Red).box(PLAY,x+w-24,y+7,9,6,ink::BONE);
        p.box(PLAY,x+w-12,y+h-4,5,8,ink::RUST);
    }
    void washing(int a,int y,int b,int end) const {
        const int left=std::min(a,b), right=std::max(a,b);
        Rng r(hash(seed,a,end));
        const auto sag=[&](int x) {
            const double t=static_cast<double>(x-a)/(b-a);
            return R(y+(end-y)*t+t*(1-t)*64);
        };
        for(int j=left;j<right;j+=16) {
            p.line(REAR,j,sag(j),j+16,sag(j+16),2,ink::CABLE);
            if(r.chance(0.74)) {
                const P cloth = r.in(0,1) ? ink::BONE : Red;
                p.box(REAR,j+2,sag(j),12,r.in(9,24),cloth);
            }
        }
    }
    void winch_way(int x,int y,int end,int low) const {
        p.line(MID,x,y,end,low,6,ink::RUST).line(MID,x,y+10,end,low+10,4,ink::ZINC);
        const int a=(x+end)/2,v=(y+low)/2;
        p.box(REAR,a-14,v-4,27,8,Bolt).box(REAR,a-3,v+3,6,15,Lead)
            .box(REAR,a-20,v+17,40,34,Ribs).box(REAR,a-16,v+21,32,14,ink::PANE)
            .box(REAR,a-18,v+43,36,6,ink::HAZARD);
    }
    void vent_face(int x,int y,int w) const {
        p.box(PLAY,x,y,w,10,Patch);
        for(int j=x+8;j<x+w-19;j+=23) p.box(PLAY,j,y+1,16,7,Fins);
    }
    void broken_walk(int x,int y,int w,bool left) const {
        const int d=left?-1:1;
        const int l=left?x-w:x;
        p.box(REAR,l,y,w,6,Pitted).box(REAR,l,y-1,w,2,Bolt)
            .box(REAR,l+15,y-21,w-34,2,ink::HAZARD);
        for(int j=10;j<w-34;j+=37)
            p.box(REAR,x+d*j,y-20,3,21,ink::RUST)
                .line(REAR,x+d*j,y+4,x+d*(j-24),y+33,3,ink::IRON);
        p.line(REAR,x+d*(w-15),y-20,x+d*w,y+29,4,ink::RUST)
            .line(REAR,x+d*(w-23),y+2,x+d*(w+30),y+16,3,ink::IRON);
    }
    void ruins(int x,int y,int count) const {
        Rng roll(hash(seed,x,y));
        for(int j=0;j<count;++j) {
            const int u=x+j*51,h=roll.in(34,90);
            p.box(REAR,u,y-h,11,h+32,Soot).box(REAR,u+1,y-h-12,2,26,ink::RUST)
                .box(REAR,u+8,y-h-18,1,21,ink::RUST).box(REAR,u-4,y-h+11,20,7,Scar);
            if (j%3) p.line(REAR,u-44,y-22,u+6,y-h+16,7,ink::SOOT);
            if (j%2) p.box(REAR,u-17,y-h+30,21,13,Ribs);
        }
    }
    void ladder(int x,int y,int foot) const {
        p.box(REAR,x,y,4,foot-y,ink::ZINC).box(REAR,x+18,y,4,foot-y,ink::RUST);
        for(int j=y+3;j<foot-3;j+=10) p.box(REAR,x,j,22,2,Bolt);
    }
    void spill_stains(int x,int y,int w) const {
        for (int j=0;j<w;j+=14) {
            const int h=static_cast<int>(hash(seed,x+j,y)%70U);
            p.box(REAR,x+j,y,12,h,ink::MOSSD).box(REAR,x+j+2,y,3,h+6,ink::MOSSF);
        }
    }
    // Links from old shuttering still stick out of the damaged soffit.
    void scar_rail(int x,int y,int w) const {
        Rng r(hash(seed,x,y));
        for(int j=x;j<x+w-30;j+=r.in(26,42)) {
            const int d=r.in(6,28);
            const int stop=y+d;
            p.line(PLAY,j,y,j+5,stop,3,ink::RUST);
            if(r.chance(0.7)) p.line(PLAY,j+5,stop,j+20,stop+4,2,ink::IRON);
            if(r.chance(0.45)) p.box(PLAY,j-3,y-2,14,10,Scar);
        }
    }
    void gantry(int x,int y,int w,int h) const {
        // Cantilevered mast with a counterweight. Its old power bus and rail
        // are routed behind the aerial line instead of tying the hook down.
        const int a=x+18,b=x+w;
        p.box(PLAY,x,y-9,71,11,Scar).box(PLAY,a,y-h,11,h,ink::IRON)
            .line(PLAY,a+7,y-12,a+38,y-h+31,7,Bolt)
            .line(PLAY,a+6,y-h+7,b-4,y-h+40,4,ink::IRON)
            .box(PLAY,x-36,y-h+39,w+39,8,Pitted).box(PLAY,x-37,y-h+39,w+40,2,Patch)
            .box(PLAY,x-32,y-h+46,38,27,Soot).box(PLAY,x-30,y-h+57,34,6,ink::HAZARD)
            .box(PLAY,a-3,y-h-4,16,4,Bolt).box(PLAY,a+1,y-h-8,6,4,ink::LRED);
        p.box(REAR,x+33,y-h+49,40,38,Ribs).box(REAR,x+38,y-h+53,28,19,ink::AMBER)
            .box(REAR,x+33,y-h+76,40,4,Red);
        for(int j=23;j<=w-15;j+=22)
            p.box(REAR,x+j,y-h+29,3,11,ink::IRON).box(REAR,x+j,y-h+28,22,2,ink::RUST);
        p.box(PLAY,b-14,y-h+46,3,h/2,Lead)
            .box(PLAY,b-18,y-h+45+h/2,12,7,ink::HAZARD)
            .line(PLAY,b-13,y-h+50+h/2,b-5,y-h+58+h/2,4,Bolt);
    }
    // Rock bolts turn down around a rift. A few have already sheared.
    void anchors(int x,int top,int w,int h) const {
        p.box(MID,x,top,w,h,ink::BASALT);
        for (int j=0;j<w;j+=48) {
            const int a=x+j, t=top+static_cast<int>(hash(seed,a)%53U);
            p.box(MID,a,t,19,h-40,ink::DEEP).box(MID,a+6,t+8,5,h-32,ink::DRESS)
              .box(MID,a-2,t+23,27,5,ink::RUST);
            if(j%5) p.line(MID,a+8,t+24,a+31,t-29,5,ink::IRON);
            else p.line(MID,a+10,t+23,a+28,t+42,4,ink::RUST);
        }
    }
    void strewn(int x,int y,int w) const {
        Rng r(hash(seed,x,y));
        for(int j=0;j<w;j+=11) {
            const int h = r.in(7,33);
            p.box(MID,x+j,y-h,11,h,Soot).box(MID,x+j+4,y-h-3,7,10,Scar);
            if (h>22) p.line(REAR,x+j,y,x+j+11,y-h,4,ink::RUST);
        }
    }

    // Hinge Street. Quarry to the west, the old suspension railway in the
    // centre, and an offset pair of wet tunnels in the east. Each lake has
    // a separate sill. Flooding one does not magically raise the other two.
    void hinge_street() const {
        cave(240,553,1204,947,104);
        cave(1478,513,1412,781,130);
        cave(2972,767,1160,864,73);
        throat(697,116,668);
        throat(2198,328,604);
        throat(3280,133,907);
        anchors(549,641,444,805);
        anchors(1650,617,361,568);
        anchors(2484,626,250,442);
        anchors(3451,818,416,670);
        western_quarry();
        central_station();
        eastern_baths();
    }
    void western_quarry() const {
        // The quarry had a workers' exchange at the surface and an underground
        // railway. A launch bunker was later sunk between the two. Coolant from
        // its test floor is now the only clean water in the western chamber.
        row(258,232,71,Salvage,{{"Gate clock",Time,126},{"Baggage cage",Cage,115}});
        row(752,225,78,Salvage,{{"Surface trader",Shop,164},{"Assembly shelter",Table,196},{"Watch",Radio,101}});
        p.box(PLAY,251,303,278,8,Scar).box(PLAY,728,307,518,8,Scar);
        ruins(810,302,4);
        vent(174,164,351,false);
        gantry(283,232,153,135);
        vent(1251,225,380,false);
        caisson(152,350,1140,248);
        row(152,350,77,Civil,{{"Survey board",Plot,232},{"Payroll office",Books,182},{"Field telemetry",Radio,202},
            {"Muster bell",Time,145},{"Survey stores",Store,156},{"Cage landing",Cage,139}});
        row(152,427,78,Civil,{{"Recruit bunks",Sleep,263},{"Wardrobe",Linen,205},{"Drill screen",Stage,239},
            {"Lockdown kitchen",Galley,194},{"Visiting room",Table,167}});
        row(152,505,81,Civil,{{"Pressure fan",Vent,123},{"Fire reserve",Tank,195},{"Alternator",Engine,217},
            {"Battery bank",Battery,159},{"Decon engine",Filter,209},{"Reagent stock",Bleach,153}});
        shutter(291,362,119,30);
        vent_face(320,498,255);
        strut(576,627,730,76);
        strut(1098,624,730,60);
        p.line(PLAY,414,622,605,739,11,ink::IRON).line(PLAY,1282,616,1151,731,11,ink::RUST);
        // Shift cabins cantilever out over the old siding. Scrap plate is used
        // for the roof. Below it the only dry workshops are behind an old gate.
        row(439,730,84,Salvage,{{"Western hoist",Winch,201},{"Crimp benches",Cable,137},{"Piston mill",Lathe,175},
            {"Lift cable shop",Tool,148},{"End car quarters",Bed,160}});
        row(676,814,88,Camp,{{"Lantern counter",Shop,145},{"Switchmen",Sleep,182},{"Loft kitchen",Galley,148},
            {"Spool garden",Seed,168}});
        p.box(PLAY,659,905,709,7,ink::OAK).box(PLAY,708,912,615,6,Patch)
            .line(PLAY,428,814,705,902,8,Pitted).box(PLAY,418,809,28,10,ink::RUST);
        scar_rail(942,916,139);
        strut(785,912,1192,76);
        strut(1160,913,1192,68);
        // The oldest part of the quarry is organised around a little
        // firebrick furnace. Under its buried brick vault is a wood-floor
        // haulage stage fed by the long inclined cableway to Hinge Street.
        row(78,694,89,Mine,{{"Ore sorting",Tool,163},{"Assay kiln",Kiln,144}});
        row(123,783,87,Mine,{{"Cable car sump",Tank,118},{"Brickmakers",Press,128}});
        row(94,870,77,Camp,{{"Sack scale",Table,115},{"Crate dock",Store,125},{"Ore truck garage",Winch,161}});
        strut(379,951,988,57);
        p.line(PLAY,335,934,511,988,7,ink::OAK);
        ladder(402,736,869);
        row(88,982,96,Mine,{{"Cableway engine",Engine,180},{"Railway store",Store,168},{"Boxcar smith",Kiln,169}});
        row(88,1078,87,Mine,{{"Tyre press",Press,213},{"Drift lathe",Lathe,202}});
        row(172,1165,93,Sluice,{{"Mine wash",Bath,156},{"Settling sump",SaltPan,179},{"Old vent plant",Vent,134}});
        row(674,1185,87,Salvage,{{"Underslung fish racks",Linen,166},{"Western landing",Pontoon,176},
            {"Bilge pumps",Engine,197}});
        strut(823,1273,1507,76);
        strut(1100,1274,1507,57);
        p.box(PLAY,642,1262,634,15,Bolt).box(PLAY,647,1264,625,5,ink::HAZARD);
        // An oblique incline still visible beyond the colliery and the big
        // capstan behind the upper deck. The head gear is a drawing on MID.
        p.box(MID,458,812,116,210,ink::SOOT);
        for (int a : {461,542}) conduit(c,MID,a,815,28,242,Fins,Patch);
        rotor(507,924,44,ink::RUST);
        badge(978,967,10,23);
        ladder(892,916,1187);
        winch_way(1280,943,566,1146);
        broken_walk(531,1075,234,false);
        washing(745,641,1096,684);
        washing(863,1101,1170,1087);
        spill_stains(351,1262,248);
        spill_stains(930,1277,127);
        strewn(500,1432,174);
    }

    void central_station() const {
        // A narrow strip of stone remains. The old passenger lift was
        // built into the pillar and the traders cantilevered out both sides.
        p.box(PLAY,1441,464,46,852,Rods).box(PLAY,1450,464,23,801,Bolt);
        row(1302,484,77,Salvage,{{"Rail switch",Cable,150},{"Cable car controls",Radio,178}});
        row(1302,561,82,Salvage,{{"West signal box",Radio,130},{"High ticket hall",Time,158},{"Ticket barrier",Lock,125}});
        row(1349,643,90,Mine,{{"Porter rooms",Sleep,199},{"Parcel drop",Store,170}});
        row(1366,733,93,Mine,{{"Underground print room",Books,137},{"Kettil press",Press,189}});
        row(1366,826,99,Civil,{{"Shaft governor",Valve,153},{"Motor room",Engine,236}});
        row(1327,925,81,Civil,{{"Laundry",Linen,161},{"Changing room",Lock,134},{"Cold bath",Bath,164}});
        row(1494,1006,80,Sluice,{{"Pillar cistern",Tank,216},{"Blue ward intake",Bleach,179}});
        p.box(PLAY,1364,1006,130,12,Soot).line(PLAY,1465,1172,1766,1084,15,ink::IRON)
            .line(PLAY,1460,1192,1687,1087,7,ink::RUST);
        ladder(1394,1028,1240);
        vent(1512,198,443,false);
        // One bridge for the market. Its second, older line passed behind the
        // buildings. The stone arch and broken deck have no Play authority.
        p.arc(MID,2158,972,607,308,31,ink::SOOT,-1,0);
        p.arc(MID,2158,967,608,304,8,ink::RUST,-1,0);
        p.box(MID,1538,673,1163,29,Soot).box(MID,1554,702,1085,9,Rods);
        viaduct(1715,624,1049,51);
        row(1735,552,72,Camp,{{"Oilcloth trade",Linen,159},{"Tin office",Store,132},{"Kelp kitchen",Galley,168},
            {"Soup line",Table,198},{"Shoemaker",Tool,133},{"Warm shift",Bed,171}});
        // The nursery extends past the pharmacy. Three clevises connect
        // the roof to the transfer truss, clear of both adjacent buildings.
        straps(1900,677,815,572);
        row(1900,815,81,Camp,{{"Suspended clinic",Ward,192},{"Water steriliser",Distil,146},{"Nursery",Bed,214}});
        row(1981,896,74,Salvage,{{"Emergency lighting",Battery,165},{"Low ward pharmacy",Bleach,160}});
        p.box(PLAY,1916,896,65,8,Bolt).box(PLAY,2316,896,103,8,Patch)
            .line(PLAY,1950,900,1985,958,6,ink::RUST).line(PLAY,2318,962,2387,899,5,ink::IRON);
        washing(1755,798,1897,849);
        badge(2028,723,7,12);
        conduit(c,MID,1521,1085,1210,14,Flue,ink::VERDI);
        broken_walk(1720,762,100,false);
        broken_walk(2755,1013,331,true);
        ladder(2608,691,998);
        // A treatment rack high above the lake. Its glass bottom is
        // accessible from below. Spill lands on two staggered, broken gutters.
        row(2494,730,79,Salvage,{{"Dry kitchen loft",Galley,103},{"Night clean-up",Linen,98}});
        row(2514,809,99,Sluice,{{"Suspension header",Tank,178}});
        p.box(PLAY,2523,908,163,9,Laminate).box(PLAY,2599,908,23,9,ink::HAZARD)
            .line(PLAY,2630,971,2751,989,8,Glaze).line(PLAY,2488,1012,2578,989,8,Glaze)
            .box(PLAY,2750,873,8,120,Felt).box(PLAY,2575,910,5,81,ink::IRON);
        strut(2656,681,735,44);
        p.box(PLAY,2494,679,10,52,ink::IRON);
        spill_stains(2767,902,79);
    }


    void eastern_baths() const {
        // The clinics were still civil defence. The laboratories behind them
        // were pressure-washed and converted into a desalination cooperative.
        vent(2877,261,509,true);
        gantry(2710,455,146,213);
        gantry(3918,458,222,112);
        scar_rail(3152,821,421);
        vent(3770,253,510,true);
        row(3432,383,70,Salvage,{{"East customs",Lock,125},{"Rooftop infirmary",Clinic,161},{"Damp stores",Tool,172}});
        p.box(PLAY,3420,458,506,9,Scar);
        ruins(3001,433,5);
        caisson(2728,508,1328,285);
        row(2728,508,86,Civil,{{"Diving lockers",Linen,173},{"Dry isolation",Ward,183},{"Case archive",Books,204},
            {"Company dispatch",Radio,240},{"Pressure regulation",Valve,178},{"Outer sluice",Lock,132},{"Steam purifier",Filter,122}});
        row(2728,594,93,Civil,{{"Evacuation theatre",Stage,251},{"Resident canteen",Table,257},{"Chief medic",Bed,171},
            {"Old operating rooms",Clinic,273},{"Medical compounder",Distil,203},{"East core",Cage,89}});
        row(2728,687,94,Civil,{{"Reserve power",Battery,159},{"Recirculator",Engine,268},{"Protected supply",Tank,223},
            {"Chemical store",Bleach,161},{"Air purification",Vent,215},{"Fast-response unit",Ward,218}});
        vent_face(2820,774,291);
        p.box(PLAY,2791,811,18,91,Felt).box(PLAY,2812,813,11,82,ink::CUPIPE);
        // A leak from the pressure head falls a storey into the brine trough.
        // Both sides of the line have their own retaining system.
        row(2748,893,95,Sluice,{{"Cold amine absorber",Filter,169},{"Queen valve",Valve,190},{"Media beds",Seed,173}});
        row(2803,988,89,Sluice,{{"Main salt catch",SaltPan,209},{"Amber filter bank",Filter,190},{"Plant battery",Battery,140}});
        row(2752,1077,115,Sluice,{{"First flash vessel",Distil,189},{"Brine recuperator",Bleach,211},{"Pressure head",Tank,247}});
        p.box(PLAY,3195,1192,221,9,Glaze).box(PLAY,3275,1192,21,9,ink::HAZARD);
        breakwater(2977,1201,79,442);
        strut(3133,1198,1272,53);
        // The former prisoner galleries occupy a separate, stepped ledge on
        // the right. An open steel frame now supports two greenhouses.
        strut(3779,820,936,63);
        row(3594,928,84,Mine,{{"Walled-in cells",Sleep,183},{"Warden booth",Radio,147},{"Gate mortise",Lock,148}});
        row(3659,1012,104,Mine,{{"Hanging vegetables",Sprout,207},{"Propagation bench",Seed,231}});
        row(3763,1116,93,Mine,{{"Compost store",Store,155},{"Produce counter",Shop,181}});
        p.line(PLAY,3901,1193,4069,1260,10,ink::IRON).box(PLAY,4064,1249,12,59,Patch);
        // A lined trough with a low lip on one side catches a broken header.
        // The users can cut the left spillway or rupture the glazing on the right.
        row(3196,1308,83,Salvage,{{"Brine watch",Radio,136},{"Sluice workshop",Lathe,213},
            {"Membrane repair",Tool,147},{"Barrel pantry",Store,138}});
        row(3046,1391,92,Sluice,{{"Outflow pump",Engine,213},{"Grey lagoon",Bath,172},{"Filter rinse",Bleach,129},
            {"Potable basin",Tank,194},{"Stores jetty",Pontoon,171}});
        p.box(PLAY,3155,1300,697,10,Glaze).box(PLAY,3153,1239,9,68,Felt)
            .box(PLAY,3453,1264,6,42,Laminate).box(PLAY,3162,1293,291,7,ink::WATER,Wet);
        strut(3256,1486,1635,65);
        strut(3801,1485,1639,81);
        strut(3580,1277,1310,56);
        p.line(PLAY,3851,1209,3611,1283,13,Bolt)
            .box(PLAY,3584,1274,98,9,ink::RUST);
        broken_walk(3660,1158,182,true);
        winch_way(3178,873,3660,995);
        washing(3366,1031,3748,1099);
        ladder(3561,852,1300);
        badge(3423,944,8,37);
        spill_stains(3158,1200,80);
        spill_stains(3936,1214,134);
        spill_stains(3192,1492,527);
        strewn(3341,1581,225);
        conduit(c,MID,3350,803,23,493,Fins,Bolt);
        conduit(c,MID,3095,1212,737,12,Flue,Patch);
    }
};
} // namespace refuge_detail

void refuge(Canvas& c,uint64_t seed,bool xl) {
    const refuge_detail::Works works{c,seed,xl};
    works.hillside();
    if(xl) works.hinge_street();
    else works.first_settlement();
}
} // namespace editions
