// Independent differential test for a test-only lane variant (e.g. the owner's
// LOCAL_FRONT sparse peer discovery). Build the SAME source twice: once against
// stock world_lane.hpp and once against the variant (-I order selects it), run
// both with the same arguments and compare stdout byte for byte. Every line is
// one interval of one seeded scenario: begin/finish outcome, hold counters and
// a hash of every live carrier's id, q, velocity and residuals, plus the World
// material ledger. Scenarios are adversarial for peer discovery: dense blocks,
// opposing blocks (head-on), shear, single-column stacks taller than the pass
// budget, concentrated contacts (one fast carrier into a block), small (<=64,
// 32-pass) and large (>64, 16-pass) populations, inertial chips, and static
// transient masks. No product code is changed.
#include <world_lane.hpp>
#include <cstdio>
#include <cstdlib>
#include <random>
#include <string>
#include <vector>

using namespace m5_debris;
using namespace m5_debris::world_v2;
using cybersand::World;
using cybersand::Material;

namespace {
constexpr int kSide=96,kFloor=90;
void mix(std::uint64_t& h,std::uint64_t v){h^=v;h*=1099511628211ULL;}
struct Spec {int x,y,w,h;Velocity v;bool chip;bool per_cell_jitter;};

int run(std::uint32_t seed,unsigned intervals){
    std::mt19937 rng(seed);
    auto pick=[&](int lo,int hi){return std::uniform_int_distribution<int>(lo,hi)(rng);};
    World world;world.reserve_region({0,0,kSide,kSide});world.reserve_temperature_region({0,0,kSide,kSide});
    world.set_simulation_region(cybersand::RectI64{0,0,kSide,kSide});world.configure_transient_obstacles({0,0,static_cast<std::uint16_t>(kSide),static_cast<std::uint16_t>(kSide)},true);
    for(int y=kFloor;y<kSide;++y)for(int x=0;x<kSide;++x)world.set(x,y,Material::Wall);
    // Static obstacles: a ledge and optional transient masks (owner body cells).
    const int kind=int(seed%7);
    if(seed%3==0)for(int x=pick(10,40),n=pick(4,20),i=0;i<n;++i)world.set(x+i,pick(55,80),Material::Wall);
    (void)world.tick();
    if(seed%4==1)for(int i=0,x=pick(20,60),y=pick(40,70);i<pick(3,12);++i)(void)world.set_transient_obstacle(x+i,y,7);
    std::vector<Spec> specs;
    const bool small=seed%5==0;           // <=64 carriers: 32-pass budget
    const int side=small?4:pick(6,16);
    const int q=Q;
    switch(kind){
    case 0: // head-on blocks
        specs.push_back({20,30,side,side,{pick(200,900),pick(-200,200)},bool(seed&8),false});
        specs.push_back({60,30,side,side,{-pick(200,900),pick(-200,200)},bool(seed&8),false});break;
    case 1: // tall single column (exceeds the 16-pass budget) under a fast block
        specs.push_back({40,20,1,small?16:pick(17,40),{0,pick(0,64)},bool(seed&8),false});
        specs.push_back({40,5,side,4,{0,pick(400,1600)},bool(seed&8),false});break;
    case 2: // shear: stacked blocks moving opposite ways
        specs.push_back({30,30,side,side/2+1,{pick(100,700),0},bool(seed&8),false});
        specs.push_back({30,30+side/2+1,side,side/2+1,{-pick(100,700),0},bool(seed&8),false});break;
    case 3: // concentrated contact: one fast carrier into a dense block
        specs.push_back({40,40,side,side,{0,0},bool(seed&8),false});
        specs.push_back({40+side/2,20,1,1,{0,2000},bool(seed&8),false});break;
    case 4: // per-cell random velocities (row-graded / disordered packet)
        specs.push_back({30,20,side,side,{pick(-300,300),pick(-300,300)},bool(seed&8),true});break;
    case 5: // many small blocks converging
        for(int b=0;b<6;++b)specs.push_back({10+12*b,20+pick(0,20),small?2:pick(3,6),small?2:pick(3,6),{(b<3?1:-1)*pick(100,800),pick(-300,600)},bool(seed&8),bool(seed&16)});break;
    default: // falling block onto a resting pile
        specs.push_back({35,kFloor-side,side,side,{0,0},bool(seed&8),false});
        specs.push_back({35,kFloor-2*side-6,side,side,{pick(-200,200),pick(600,1800)},bool(seed&8),bool(seed&16)});break;
    }
    struct Admit{Pos p;Velocity v;bool chip;};std::vector<Admit> admits;
    for(const auto& s:specs)for(int y=s.y;y<s.y+s.h;++y)for(int x=s.x;x<s.x+s.w;++x){
        if(x<1||x>=kSide-1||y<1||y>=kFloor)continue;
        if(world.get(x,y)!=Material::Empty||world.transient_obstacle_at(x,y))continue;
        Velocity v=s.v;if(s.per_cell_jitter){v.x+=pick(-q/2,q/2);v.y+=pick(-q/2,q/2);}
        v.x=std::clamp(v.x,-speed_cap,speed_cap);v.y=std::clamp(v.y,-speed_cap,speed_cap);
        world.set(x,y,Material::RedBrick);admits.push_back({{x,y},v,s.chip});
    }
    (void)world.tick();
    const auto ledger=world.quantity_ledger().material_cells;
    Lane lane(world,1000+seed,static_cast<std::uint16_t>(kSide),static_cast<std::uint16_t>(kSide),admits.size()?admits.size():1,Contact::finite,PeerSupport::provisional,
              RestSupport::completed_hard_below,GravityLaw::original_60_ballistic);
    for(const auto& a:admits)if(lane.admit(a.p,a.v)!=Admission::accepted){std::printf("%u admit_refused\n",seed);return 1;}
    for(unsigned t=0;t<intervals&&lane.active();++t){
        const auto before=lane.stats();
        const bool began=lane.begin_interval(4);
        std::uint64_t h=1469598103934665603ULL;
        if(began){(void)world.tick();if(!lane.finish_interval()){std::printf("%u %u finish_refused\n",seed,t);return 1;}}
        const auto& s=lane.stats();
        mix(h,lane.active());mix(h,s.deposited);mix(h,s.revoked);mix(h,s.contacts);mix(h,s.peer_contacts);
        mix(h,s.peer_contact_holds);mix(h,s.peer_sweep_holds);mix(h,s.peer_position_corrections);
        mix(h,s.peer_impulse_events);mix(h,s.peer_sweep_impulses);mix(h,s.peer_projection_passes);mix(h,s.peer_extra_passes);
        if(began)for(const auto& p:lane.completed(true).motion){mix(h,p.id);mix(h,std::uint32_t(p.q.x));mix(h,std::uint32_t(p.q.y));
            mix(h,std::uint32_t(p.v.x));mix(h,std::uint32_t(p.v.y));mix(h,std::uint32_t(p.residual.velocity));mix(h,std::uint32_t(p.residual.position));}
        const bool custody=world.quantity_ledger().material_cells==ledger&&s.revoked==0;
        std::printf("%u %u %d %d %llu %llu %llu %016llx\n",seed,t,int(began),int(custody),
            (unsigned long long)(s.peer_sweep_holds-before.peer_sweep_holds),(unsigned long long)(s.peer_projection_passes-before.peer_projection_passes),
            (unsigned long long)lane.active(),(unsigned long long)h);
        if(!began)break; // sticky hold: stop the scenario, same as the harness
    }
    return 0;
}
} // namespace

int main(int argc,char** argv){
    const std::uint32_t first=argc>1?std::uint32_t(std::stoul(argv[1])):0,count=argc>2?std::uint32_t(std::stoul(argv[2])):200;
    const unsigned intervals=argc>3?unsigned(std::stoul(argv[3])):90;
    int failures=0;
    for(std::uint32_t s=first;s<first+count;++s){try{failures+=run(s,intervals);}catch(const std::exception& e){std::printf("%u exception %s\n",s,e.what());++failures;}}
    return failures?1:0;
}
