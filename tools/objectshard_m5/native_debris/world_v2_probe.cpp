// Actual native World, never part of ordinary Workbench.
#include "world_lane.hpp"
#include <iostream>
#include <array>
#include <iomanip>
#include <string>
using namespace m5_debris;
using namespace m5_debris::world_v2;
using cybersand::Material;
using cybersand::World;
using cybersand::WorldConfig;
static void check(bool b,const char* what){if(!b)throw std::runtime_error(what);}
static auto census(World& w,int width,int height){
    auto r=w.material_census({0,0,width,height},1024*1024);
    check(r.complete,"incomplete native census");return r.material_cells;
}
static void setup(World& w,int width,int height){
    w.reserve_region({0,0,width,height});w.configure_transient_obstacles({0,0,width,height});
}
static void validate(World& w,const Lane& lane){
    auto o=lane.completed();
    check(o.world==w.material_audition_world_id()&&o.completed_tick==w.completed_tick_index(),"publication frontier");
    std::int64_t px=0,py=0;
    for(const auto& p:o.motion){
        px+=p.v.x;py+=p.v.y;
        check(p.q==centre(floor_cell(p.q)),"acknowledged grid centre");
        auto c=floor_cell(p.q);
        check(w.stored_material(c.x,c.y)==static_cast<Material>(p.cell.material)&&
          w.stored_state_a(c.x,c.y)==p.cell.a&&w.stored_state_b(c.x,c.y)==p.cell.b&&
          w.stored_temperature(c.x,c.y)==p.cell.temperature&&!w.transient_obstacle_at(c.x,c.y),"stale published claim");
    }
    const auto& s=o.stats;
    check(px==s.launch_x+s.contact_x+s.revoked_x&&
          py==s.launch_y+s.gravity_y+s.clamp_y+s.contact_y+s.revoked_y,"represented momentum ledger");
}
static void geometry(){
    auto obstacle=[](Pos p){return p==Pos{3,1};};
    check(!sweep(centre({1,1}),centre({5,3}),obstacle).blocked,"point comparator");
    check(finite_prefix({1,1},{5,3},obstacle).blocked,"finite oblique overlap");
    check(finite_clear(centre({1,2}),centre({5,2}),obstacle),"parallel tangency");
    auto wall=[](Pos p){return p.x==4;};
    auto h=finite_prefix({1,1},{9,1},wall);
    check(h.blocked&&h.last==Pos{3,1},"one-cell wall high-speed prefix");
    auto gap=[](Pos p){return p.y!=2;};
    check(finite_clear(centre({1,2}),centre({9,2}),gap),"one-cell gap");
    auto corner=[](Pos p){return p==Pos{2,1}||p==Pos{1,2};};
    check(finite_prefix({1,1},{2,2},corner).blocked,"corner squeeze");
    check(floor_cell({-1,-256})==Pos{-1,-1},"negative boundary floor");
    std::cout<<"{\"case\":\"finite-geometry\",\"scope\":\"reference\",\"cases\":7,\"status\":\"PASS\"}\n";
}
static void fencing(){
    World w;setup(w,64,64);
    for(auto material:{Material::Wood,Material::RedBrick,Material::SteelPlate}){
        w.set(8,8,material);
        Lane lane(w,7,64,64,2,Contact::finite);
        check(lane.admit({8,8},{1024,0})==Admission::accepted,"ABA admit");
        auto rev=w.hard_surface_revision();
        w.set(8,8,Material::Empty);w.set(8,8,material);
        check(w.hard_surface_revision()!=rev,"native ABA revision");
        const auto t=w.completed_tick_index();
        check(!lane.advance()&&lane.active()==0&&w.completed_tick_index()==t,"ABA must revoke before tick");
        check(w.stored_material(8,8)==material&&w.stored_material(12,8)==Material::Empty,"ABA wrong custody");
        check(lane.admit({8,8},{})==Admission::accepted,"fresh incarnation");
        check(lane.before_external_edit(),"explicit edit fence");
        w.set(8,8,Material::Wall);w.set(8,8,material);
        check(lane.active()==0&&lane.advance(),"managed hard-to-hard ABA");
        check(lane.stats().revoked==2,"lease revocations");
        w.set(8,8,Material::Empty);
    }
    w.set(20,20,Material::Wood);check(w.set_transient_obstacle(20,20,1),"mask setup");
    {Lane lane(w,8,64,64,1,Contact::finite);
     check(lane.admit({20,20},{})==Admission::occupied,"protected admission");}
    w.clear_transient_obstacles();
    {Lane lane(w,9,64,64,1,Contact::finite);
     check(lane.admit({20,20},{})==Admission::accepted,"unmasked admission");
     w.clear();check(!lane.advance()&&lane.held()&&lane.active()==0,"World incarnation fence");}
    std::cout<<"{\"case\":\"world-fencing\",\"scope\":\"actual_world\",\"materials\":3,\"status\":\"PASS\"}\n";
}
static void repeated_release(){
    World w;setup(w,64,64);
    for(int x=0;x<64;++x){w.set(x,20,Material::Wall);w.set(x,35,Material::Wall);}
    w.set(8,8,Material::Wood);
    std::uint64_t generation=0;
    {
        Lane lane(w,13,64,64,1,Contact::finite);
        check(lane.admit({8,8},{0,512})==Admission::accepted,"first release");
        for(int i=0;i<32;++i){check(lane.advance(),"first settle");validate(w,lane);}
        check(lane.stats().deposited==1&&w.stored_material(8,19)==Material::Wood,"first deposit");
        generation=lane.completed().lane_generation;
    }
    {
        Lane lane(w,13,64,64,1,Contact::finite);
        check(lane.completed().lane_generation!=generation,"lane incarnation reuse");
        check(lane.before_external_edit(),"support edit fence");
        w.set(8,20,Material::Empty);
        check(lane.admit({8,19},{0,512})==Admission::accepted,"explicit readmission after support removal");
        for(int i=0;i<32;++i){check(lane.advance(),"second settle");validate(w,lane);}
        check(lane.stats().deposited==1&&w.stored_material(8,34)==Material::Wood&&
              census(w,64,64)[7]==1,"conservative re-release");
    }
    w.set(10,8,Material::RedBrick);
    Lane lane(w,13,64,64,1,Contact::finite);
    check(lane.admit({10,8},{1024,0})==Admission::accepted,"mutation admit");
    w.set_temperature(10,8,400);
    check(lane.advance()&&lane.stats().revoked==1&&lane.stats().relocations==0,"state mutation revocation");
    validate(w,lane);
    std::cout<<"{\"case\":\"repeated-release\",\"scope\":\"actual_world\",\"status\":\"PASS\",\"automatic_wake\":false}\n";
}
static void world_matrix(){
    for(auto contact:{Contact::point,Contact::finite})
    for(unsigned workers:{1U,2U,4U,6U})for(unsigned seg:{1U,2U,4U,8U,16U}){
        WorldConfig cfg;cfg.worker_threads=workers;World w(cfg);setup(w,64,64);
        for(int x=0;x<64;++x)w.set(x,48,Material::Wall);
        for(int y=0;y<48;++y)w.set(40,y,Material::Wall);
        w.set(8,8,Material::Wood);w.set(12,8,Material::RedBrick);w.set(16,8,Material::SteelPlate);
        w.set(20,8,Material::RedBrick);check(w.set_transient_obstacle(20,8,1),"matrix mask");
        Lane lane(w,10,64,64,3,contact);auto before=census(w,64,64);
        check(lane.admit({20,8},{})==Admission::occupied,"matrix mask refusal");
        check(lane.admit({8,8},{})==Admission::accepted,"wood");
        check(lane.admit({12,8},{2048,0})==Admission::accepted,"brick");
        Velocity v{};check(inherited_velocity(16,8,15,8,60,0,3,v),"COM conversion");
        check(lane.admit({16,8},v)==Admission::accepted,"steel");
        for(int t=0;t<120;++t){
            check(lane.advance(seg),"matrix interval");validate(w,lane);
            check(w.completed_tick_index()==std::uint64_t(t+1),"native interval count");
            check(census(w,64,64)==before,"exact native inventory");
        }
        check(lane.active()==0&&lane.stats().deposited==3&&lane.stats().revoked==0,"matrix deposition");
        std::cout<<"{\"case\":\"world-v2-matrix\",\"contact\":\""<<(contact==Contact::point?"point":"finite")
          <<"\",\"workers_requested\":"<<workers<<",\"segments\":"<<seg<<",\"intervals\":120,\"deposited\":3,\"status\":\"PASS\"}\n";
    }
}
static std::uint64_t pct(std::vector<std::uint64_t> a,unsigned p){
    std::sort(a.begin(),a.end());return a[(a.size()*p+99)/100-1];
}
static void dense(unsigned max_population){
    using Clock=std::chrono::steady_clock;
    for(unsigned count:{16U,64U,256U,1024U,4096U,16384U,65536U}){
        if(count>max_population)break;
        const int cols=int(std::ceil(std::sqrt(double(count))));
        const int rows=int((count+unsigned(cols)-1)/unsigned(cols));
        const int width=cols*2+4,height=rows*2+16;
        WorldConfig cfg;cfg.worker_threads=4;World w(cfg);setup(w,width,height);
        for(int x=0;x<width;++x)w.set(x,height-2,Material::Wall);
        Lane lane(w,11,width,height,count,Contact::finite);
        constexpr std::array<Material,3> materials{Material::Wood,Material::RedBrick,Material::SteelPlate};
        for(unsigned i=0;i<count;++i)w.set(2+2*int(i%unsigned(cols)),2+2*int(i/unsigned(cols)),materials[i%3]);
        auto before=census(w,width,height);
        auto start=Clock::now();
        for(unsigned i=0;i<count;++i)check(lane.admit({2+2*int(i%unsigned(cols)),2+2*int(i/unsigned(cols))},{0,256})==Admission::accepted,"dense admit");
        auto admission_ns=std::chrono::duration_cast<std::chrono::nanoseconds>(Clock::now()-start).count();
        std::vector<std::uint64_t> total,loaded,motion,native,publication,readback;
        const auto initial_storage=lane.storage_lower_bound();
        for(int i=0;i<48;++i){
            const auto active=lane.active();
            start=Clock::now();check(lane.advance(),"dense interval");
            total.push_back(std::chrono::duration_cast<std::chrono::nanoseconds>(Clock::now()-start).count());
            if(active)loaded.push_back(total.back());
            motion.push_back(lane.stats().motion_ns);native.push_back(lane.stats().native_ns);publication.push_back(lane.stats().publication_ns);
            start=Clock::now();validate(w,lane);check(census(w,width,height)==before,"dense inventory");
            readback.push_back(std::chrono::duration_cast<std::chrono::nanoseconds>(Clock::now()-start).count());
        }
        check(lane.stats().contacts>0&&lane.stats().revoked==0,"dense contact and custody");
        const auto& s=lane.stats();
        std::cout<<"{\"case\":\"dense-rubble\",\"population\":"<<count<<",\"workers_requested\":4,\"intervals\":48,\"contacts\":"<<s.contacts
          <<",\"deposited\":"<<s.deposited<<",\"active\":"<<lane.active()<<",\"queries\":"<<s.queries
          <<",\"relocations\":"<<s.relocations<<",\"admission_ns\":"<<admission_ns<<",\"initial_storage_lower_bound_bytes\":"<<initial_storage<<",\"storage_lower_bound_bytes\":"<<lane.storage_lower_bound()
          <<",\"p50_ns\":"<<pct(total,50)<<",\"p95_ns\":"<<pct(total,95)<<",\"p99_ns\":"<<pct(total,99)<<",\"worst_ns\":"<<pct(total,100)
          <<",\"loaded_intervals\":"<<loaded.size()<<",\"loaded_p50_ns\":"<<pct(loaded,50)<<",\"loaded_p95_ns\":"<<pct(loaded,95)<<",\"loaded_p99_ns\":"<<pct(loaded,99)<<",\"loaded_worst_ns\":"<<pct(loaded,100)
          <<",\"motion_p50_ns\":"<<pct(motion,50)<<",\"native_p50_ns\":"<<pct(native,50)<<",\"publication_p50_ns\":"<<pct(publication,50)
          <<",\"readback_p50_ns\":"<<pct(readback,50)<<",\"status\":\"PASS\"}\n";
    }
}
static void environmental(){
    for(auto env:{Material::Sand,Material::Water,Material::Acid,Material::Fire,Material::Lava}){
        World w;setup(w,64,64);
        for(int x=0;x<64;++x){w.set(x,45,Material::Wall);w.set(x,55,Material::Wall);}
        for(int y=20;y<45;++y){w.set(12,y,Material::Wall);w.set(28,y,Material::Wall);}
        for(int x=14;x<27;++x)for(int y=38;y<45;++y)w.set(x,y,env);
        w.set(20,25,Material::Wood);w.set(22,25,Material::RedBrick);w.set(24,25,Material::SteelPlate);
        Lane lane(w,12,64,64,3,Contact::finite);
        for(int x:{20,22,24})check(lane.admit({x,25},{0,512})==Admission::accepted,"environment admission");
        auto initial=census(w,64,64);
        for(int t=0;t<90;++t){check(lane.advance(),"environment interval");validate(w,lane);}
        auto final=census(w,64,64);const auto& s=lane.stats();
        check(s.deposited+s.revoked+lane.active()==s.admitted,"environment lease accounting");
        std::cout<<"{\"case\":\"native-environment\",\"material\":"<<unsigned(env)<<",\"intervals\":90,\"contacts\":"<<s.contacts
          <<",\"deposited\":"<<s.deposited<<",\"revoked\":"<<s.revoked<<",\"active\":"<<lane.active()
          <<",\"wood_before\":"<<initial[7]<<",\"wood_after\":"<<final[7]<<",\"brick_before\":"<<initial[43]<<",\"brick_after\":"<<final[43]
          <<",\"steel_before\":"<<initial[62]<<",\"steel_after\":"<<final[62]<<",\"status\":\"PASS\"}\n";
    }
}
static void inherited(){
    const double cx=10.5,cy=11.5,vx=4.25,vy=-3.75,omega=2.0;
    double px=0,py=0,refx=0,refy=0,orbital=0,reforbital=0,energy=0,reference=0;
    for(Pos p:std::array<Pos,3>{{{10,11},{11,11},{10,12}}}){
        const double x=p.x+0.5,y=p.y+0.5,rx=x-cx,ry=y-cy;
        Velocity q{};check(inherited_velocity(x,y,cx,cy,vx,vy,omega,q),"inherited bounded");
        const double a=double(q.x)*60/Q,b=double(q.y)*60/Q,u=vx-omega*ry,v=vy+omega*rx;
        check(std::abs(a-u)<=30.0/Q&&std::abs(b-v)<=30.0/Q,"quantization bound");
        px+=a;py+=b;refx+=u;refy+=v;orbital+=rx*b-ry*a;reforbital+=rx*v-ry*u;
        energy+=(a*a+b*b)/2;reference+=(u*u+v*v)/2;
    }
    std::cout<<std::setprecision(12)<<"{\"case\":\"inherited-unit-square\",\"scope\":\"reference\",\"linear_residual_x\":"<<px-refx
      <<",\"linear_residual_y\":"<<py-refy<<",\"orbital_residual\":"<<orbital-reforbital
      <<",\"unrepresented_intrinsic_spin\":"<<3*omega/6<<",\"unrepresented_intrinsic_energy\":"<<3*omega*omega/12
      <<",\"translational_energy_residual\":"<<energy-reference<<",\"status\":\"PASS\"}\n";
}
int main(int argc,char** argv){
    try{
        geometry();inherited();fencing();repeated_release();world_matrix();environmental();
        dense(argc>1?unsigned(std::stoul(argv[1])):4096U);
    }catch(const std::exception& e){std::cerr<<e.what()<<'\n';return 1;}
}
