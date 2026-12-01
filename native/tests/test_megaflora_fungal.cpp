#include "cybersand/world.hpp"
#include "cybersand/megaflora_fungal.hpp"
#include <algorithm>
#include <array>
#include <cstdint>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <memory>
#include <stdexcept>
#include <string>
#include <vector>

namespace {
using namespace cybersand;
using namespace cybersand::megaflora;
constexpr int side=512;
std::uint64_t checks=0;
std::filesystem::path captures;
void require(bool okay,const char* why) {
    ++checks;
    if(!okay) throw std::runtime_error(why);
}
WorldConfig config(unsigned workers=1) {
    WorldConfig c;
    c.worker_threads=workers;
    c.parallel_job_threshold=1;
    c.maximum_chunk_count=256;
    c.active_chunk_capacity=256;
    c.active_core_capacity=1024;
    return c;
}
void rectangle(World& w,int x,int y,int width,int height,Material m) {
    for(int yy=y;yy<y+height;++yy) for(int xx=x;xx<x+width;++xx) w.set(xx,yy,m);
}
void prepare(World& w) {
    w.reserve_region({0,0,side,side});
    w.set_simulation_region(RectI64{0,0,side,side});
    rectangle(w,0,0,side,1,Material::Wall);
    rectangle(w,0,side-1,side,1,Material::Wall);
    rectangle(w,0,0,1,side,Material::Wall);
    rectangle(w,side-1,0,1,side,Material::Wall);
    rectangle(w,1,430,side-2,40,Material::PackedEarth);
    rectangle(w,1,470,side-2,1,Material::Wall);
}
std::uint64_t potential(const World& w) {
    std::uint64_t result=0;
    for(int y=0;y<side;++y) for(int x=0;x<side;++x) {
        const auto m=w.stored_material(x,y);
        if(is_flora(m)) result+=1U+w.stored_state_a(x,y);
        else if(m==Material::NanoFeed) result+=200U;
        else result+=soil_credit(m);
        if((m==Material::Wood||m==Material::CharredTimber||m==Material::Driftwood)&&
            w.stored_state_a(x,y)!=255U) result+=56U;
    }
    return result;
}
void capture(const World& w,const std::string& name) {
    if(captures.empty()) return;
    std::filesystem::create_directories(captures);
    std::vector<std::uint8_t> rgba(static_cast<std::size_t>(side)*side*4U);
    w.copy_rgba({0,0,side,side},rgba,side*4U);
    std::ofstream out(captures/(name+".ppm"),std::ios::binary);
    out<<"P6\n"<<side<<' '<<side<<"\n255\n";
    for(std::size_t i=0;i<rgba.size();i+=4U)
        out.write(reinterpret_cast<const char*>(rgba.data()+i),3);
    require(out.good(),"native specimen capture failed");
}
std::uint64_t count(const World& w,Material species,int y_end=side) {
    std::uint64_t n=0;
    for(int y=0;y<y_end;++y) for(int x=0;x<side;++x) n+=w.stored_material(x,y)==species;
    return n;
}
void specimens() {
    constexpr std::array cohort{Material::MycoNetwork,Material::TowerFungus,
        Material::FanCoral,Material::PrismFlora,Material::WeaveFlora,Material::LanternBloom};
    std::array<std::uint64_t,cohort.size()> silhouettes{};
    for(unsigned i=0;i<cohort.size();++i) {
        World w(config()); prepare(w);
        w.set(256,429,cohort[i]);
        const auto bound=potential(w);
        const auto label="fungal-"+std::to_string(static_cast<unsigned>(cohort[i]));
        capture(w,label+"-tick0000");
        std::uint64_t late_visits=0;
        for(unsigned tick=0;tick<1536;++tick) {
            const auto stats=w.tick();
            if(tick>=1472U) late_visits+=stats.visited_cells;
            if(tick%128U==127U) require(potential(w)<=bound,"fungal growth minted finite potential");
            if(tick==127U||tick==511U) capture(w,label+"-tick"+std::to_string(tick+1U));
        }
        capture(w,label+"-tick1536");
        std::array<std::uint64_t,8> roles{};
        std::uint64_t energy=0,occupied=0,hash_value=1469598103934665603ULL;
        int min_x=side,min_y=side,max_x=-1,max_y=-1;
        for(int y=0;y<side;++y) for(int x=0;x<side;++x) {
            const auto m=w.stored_material(x,y);
            if(!is_flora(m)) continue;
            ++occupied; ++roles[static_cast<unsigned>(role(w.stored_state_b(x,y)))];
            energy+=w.stored_state_a(x,y);
            min_x=std::min(min_x,x); max_x=std::max(max_x,x);
            min_y=std::min(min_y,y); max_y=std::max(max_y,y);
            hash_value=(hash_value^static_cast<unsigned>(y*side+x))*1099511628211ULL;
        }
        require(occupied>32U,"fungal seed failed to form a substantial specimen");
        if(cohort[i]==Material::TowerFungus)
            require(roles[3]>8U&&roles[4]>0U,"tower lacked cap wings and gills");
        if(cohort[i]==Material::MycoNetwork)
            require(count(w,Material::TowerFungus)>16U,"mycelial network did not fund real fruits");
        silhouettes[i]=hash_value;
        std::cout<<"FUNGAL_SPECIMEN id="<<static_cast<unsigned>(cohort[i])
            <<" cells="<<occupied<<" width="<<max_x-min_x+1<<" height="<<max_y-min_y+1
            <<" resource="<<energy<<" roots="<<roles[1]<<" stems="<<roles[2]
            <<" branches="<<roles[3]<<" twigs="<<roles[4]<<" foliage="<<roles[5]
            <<" late64_visits="<<late_visits
            <<" physical_hash="<<std::hex<<w.physical_state_hash()<<std::dec<<'\n';
    }
    for(unsigned i=0;i<silhouettes.size();++i) for(unsigned j=i+1;j<silhouettes.size();++j)
        require(silhouettes[i]!=silhouettes[j],"fungal families share an identical occupied silhouette");
}
void finite_soil_networks_fruit_and_rest() {
    // One finite island proves habitat boundaries; one seed in a 2048x1024
    // world proves distributed fruiting rather than just a larger cap.
    struct Case {int width,height,ground,soil_width,soil_depth;};
    constexpr std::array landscapes{Case{512,512,430,128,8},
                                   Case{2048,1024,800,2046,32}};
    for(const auto c:landscapes) {
        World w(config());
        w.reserve_region({0,0,c.width,c.height});
        w.set_simulation_region(RectI64{0,0,c.width,c.height});
        rectangle(w,0,0,c.width,1,Material::Wall);
        rectangle(w,0,c.height-1,c.width,1,Material::Wall);
        rectangle(w,0,0,1,c.height,Material::Wall);
        rectangle(w,c.width-1,0,1,c.height,Material::Wall);
        const int left=(c.width-c.soil_width)/2,right=left+c.soil_width;
        rectangle(w,left,c.ground,c.soil_width,c.soil_depth,Material::PackedEarth);
        rectangle(w,1,c.ground+c.soil_depth,c.width-2,1,Material::Wall);
        w.set(c.width/2,c.ground-1,Material::MycoNetwork);
        const auto finite_potential=[&] {
            std::uint64_t result=0;
            for(int y=0;y<c.height;++y) for(int x=0;x<c.width;++x) {
                const auto m=w.stored_material(x,y);
                result+=is_flora(m)?1U+w.stored_state_a(x,y):soil_credit(m);
            }
            return result;
        };
        const auto bound=finite_potential();
        std::unique_ptr<World> restored;
        unsigned replay_ticks=0,replay_active_ticks=0;
        std::uint64_t late_visits=0;
        TickStats final_stats{};
        for(unsigned tick=1;tick<=4096U;++tick) {
            final_stats=w.tick();
            if(tick>3968U) late_visits+=final_stats.visited_cells;
            if(restored) {
                (void)restored->tick();
                ++replay_ticks;
                replay_active_ticks+=final_stats.visited_cells!=0U;
                require(w.physical_state_hash()==restored->physical_state_hash(),
                        "active mycelial landscape reload diverged");
                if(replay_ticks==64U) restored.reset();
            }
            if(tick==128U) {
                restored=World::restore_physical_state(config(),w.save_physical_state());
                require(w.physical_state_hash()==restored->physical_state_hash(),
                        "mycelial landscape restore changed physical state");
            }
            if(tick==128U||tick==512U||tick==2048U||tick==4096U)
                require(finite_potential()<=bound,"mycelial soil network minted finite resource");
        }
        require(!w.has_failed(),"mycelial landscape world failed");
        require(replay_ticks==64U&&replay_active_ticks>0U,
                "mycelial continuation did not exercise a growing network");
        int root_min=c.width,root_max=-1,fruit_min=c.width,fruit_max=-1;
        std::uint64_t roots=0,first_stratum=0,fruits=0,flora=0;
        for(int y=0;y<c.height;++y) for(int x=0;x<c.width;++x) {
            const auto m=w.stored_material(x,y);
            if(!is_flora(m)) continue;
            ++flora;const auto b=w.stored_state_b(x,y);
            if(role(b)==Role::Root) {
                ++roots;first_stratum+=y==c.ground;
                root_min=std::min(root_min,x);root_max=std::max(root_max,x);
                require(x>=left&&x<right&&y>=c.ground,
                        "mycelial soil roots escaped their finite substrate");
            }
            if(m==Material::TowerFungus&&role(b)==Role::Stem) {
                const auto p=parent(b);
                if(w.stored_material(x+kDx[p],y+kDy[p])==Material::MycoNetwork) {
                    ++fruits;fruit_min=std::min(fruit_min,x);fruit_max=std::max(fruit_max,x);
                }
            }
        }
        require(root_max-root_min+1>=c.soil_width-2&&
                first_stratum>=static_cast<unsigned>(c.soil_width-2),
                "single Myco seed failed to establish a soil-scale network");
        require(roots>first_stratum,"mycelial network lacked real buried feeder branches");
        require(fruits>=3U&&fruit_min<left+c.soil_width/4&&fruit_max>right-c.soil_width/4,
                "soil network failed to fund spatially separated fruiting structures");
        require(late_visits==0U&&final_stats.active_chunks_after==0U&&
                final_stats.active_blocks_after==0U,
                "mature finite mycelial landscape failed to leave the active scheduler");
        if(!captures.empty()) {
            std::filesystem::create_directories(captures);
            std::vector<std::uint8_t> rgba(static_cast<std::size_t>(c.width)*c.height*4U);
            w.copy_rgba({0,0,c.width,c.height},rgba,c.width*4U);
            std::ofstream out(captures/("myco-soil-"+std::to_string(c.width)+".ppm"),std::ios::binary);
            out<<"P6\n"<<c.width<<' '<<c.height<<"\n255\n";
            for(std::size_t i=0;i<rgba.size();i+=4U)
                out.write(reinterpret_cast<const char*>(rgba.data()+i),3);
            require(out.good(),"mycelial landscape native capture failed");
        }
        std::cout<<"MYCO_SOIL_NETWORK world="<<c.width<<'x'<<c.height
                 <<" soil_width="<<c.soil_width<<" roots="<<roots<<" fruit_origins="<<fruits
                 <<" flora="<<flora<<" root_width="<<root_max-root_min+1
                 <<" late128_visits="<<late_visits<<" active_replay_ticks="<<replay_active_ticks
                 <<" potential_bound="<<bound
                 <<" physical_hash="<<std::hex<<w.physical_state_hash()<<std::dec<<'\n';
    }
}
void terminal_foliage_cannot_steal_wound_resource() {
    World w(config()); prepare(w);
    rectangle(w,62,62,5,5,Material::Wall);
    require(w.set_cell_state(64,65,Material::TowerFungus,0,encode(Role::Anchor,0,0)),
            "terminal food parent");
    require(w.set_cell_state(64,64,Material::TowerFungus,0,encode(Role::Foliage,4,1)),
            "terminal food leaf");
    w.set(64,63,Material::NanoFeed);
    // The feeder is adjacent only to paid, terminal Foliage. Its live parent
    // is two cells away and cannot claim this source through a radius1 port.
    // Consuming here would park all192 credits permanently in a non-growing
    // sidewall, stealing nourishment from a later active wound at this site.
    for(unsigned tick=0;tick<32;++tick) (void)w.tick();
    require(w.stored_material(64,63)==Material::NanoFeed,
            "terminal foliage consumed a finite feed source");
    require(w.stored_state_a(64,64)==0U,
            "terminal foliage trapped growth credit without an outgoing port");
}

void support_loss_and_refeeding() {
    World w(config()); prepare(w);
    w.set(256,429,Material::TowerFungus);
    for(unsigned tick=0;tick<1024;++tick) (void)w.tick();
    require(count(w,Material::TowerFungus,411)>16U,"severing fixture had no real crown");
    rectangle(w,1,411,side-2,1,Material::Wall);
    for(unsigned tick=0;tick<256;++tick) (void)w.tick();
    capture(w,"fungal-tower-severed");
    require(count(w,Material::TowerFungus,411)==0U,"severed crown retained live attached tissue");
    require(w.stored_material(256,412)==Material::TowerFungus &&
            role(w.stored_state_b(256,412))==Role::Stem,
            "cut erased the intended living wound receiver");
    rectangle(w,1,411,side-2,1,Material::Empty);
    rectangle(w,255,408,3,4,Material::Empty);
    // NanoFeed follows the existing powder rules. A single support pixel
    // retains this grain against the cut collar, instead of letting its first
    // diagonal fall carry the resource away before the sleeping wound wakes.
    w.set(254,413,Material::Wall);
    w.set(255,412,Material::NanoFeed);
    const auto bound=potential(w);
    for(unsigned tick=0;tick<256;++tick) (void)w.tick();
    capture(w,"fungal-tower-refed");
    require(potential(w)<=bound,"refed tissue minted resource");
    if(count(w,Material::TowerFungus,411)==0U)
        for(int y=408;y<=414;++y) for(int x=255;x<=257;++x)
            std::cerr<<"FUNGAL_WOUND x="<<x<<" y="<<y
                     <<" material="<<static_cast<unsigned>(w.stored_material(x,y))
                     <<" energy="<<w.stored_state_a(x,y)
                     <<" state="<<static_cast<unsigned>(w.stored_state_b(x,y))<<'\n';
    require(count(w,Material::TowerFungus,411)>0U,"surviving connected tissue did not regrow after feeding");
}
void worker_parity_and_continuation() {
    World one(config(1)),four(config(4));
    for(auto* w:{&one,&four}) {
        prepare(*w);
        for(unsigned i=0;i<6;++i) w->set(64+static_cast<int>(i)*72,429,static_cast<Material>(180+i));
    }
    unsigned observed=0;
    for(unsigned tick=0;tick<192;++tick) {
        (void)one.tick(); observed=std::max(observed,four.tick().worker_threads_observed);
        require(one.physical_state_hash()==four.physical_state_hash(),"fungal 1/4-worker state diverged");
    }
    require(observed>=2U,"fungal parity fixture did not observe concurrent workers");
    auto restored=World::restore_physical_state(config(4),four.save_physical_state());
    require(restored->physical_state_hash()==four.physical_state_hash(),"fungal continuation restore changed state");
    for(unsigned tick=0;tick<128;++tick) {
        (void)four.tick(); (void)restored->tick();
        require(four.physical_state_hash()==restored->physical_state_hash(),"fungal continuation diverged");
    }
    std::cout<<"FUNGAL_WORKERS configured=4 observed="<<observed<<" continuation_ticks=128\n";
}
void masked_parent_is_paused_and_real_severing_is_not() {
    World w(config()); prepare(w);
    rectangle(w,62,62,5,6,Material::Wall);
    require(w.set_cell_state(64,65,Material::TowerFungus,0,encode(Role::Anchor,0,0)),"mask parent");
    require(w.set_cell_state(64,64,Material::TowerFungus,0,encode(Role::Stem,4,0)),"mask child");
    for(unsigned i=0;i<32;++i) (void)w.tick();
    w.configure_transient_obstacles({0,0,side,side});
    require(w.set_transient_obstacle(64,65,1),"parent mask admission");
    for(unsigned i=0;i<32;++i) (void)w.tick();
    require(w.stored_material(64,64)==Material::TowerFungus,
            "temporary masked parent killed its unmasked child");
    require(w.stored_state_a(64,64)==0U&&w.stored_state_b(64,64)==encode(Role::Stem,4,0),
            "masked-parent pause changed carried child state");
    w.clear_transient_obstacles();
    for(unsigned i=0;i<32;++i) (void)w.tick();
    require(w.stored_material(64,64)==Material::TowerFungus,"unmask falsely severed support");
    w.set(64,65,Material::Empty);
    for(unsigned i=0;i<32;++i) (void)w.tick();
    require(w.stored_material(64,64)==Material::Wood&&w.stored_state_a(64,64)==255U,
            "real parent removal did not leave spent dead tissue");
}
void resource_ports_do_not_feed_mismatched_roots_or_species() {
    for(unsigned variant=0;variant<3;++variant) {
        World w(config()); prepare(w);
        rectangle(w,62,62,5,7,Material::Wall);
        require(w.set_cell_state(64,66,Material::TowerFungus,0,encode(Role::Anchor,0,0)),"port parent");
        require(w.set_cell_state(64,65,Material::TowerFungus,100,encode(Role::Stem,4,0)),"port sender");
        const auto material=variant==1U?Material::FanCoral:Material::TowerFungus;
        const auto tissue=variant==0U?Role::Root:Role::Stem;
        const unsigned stage=variant==2U?1U:0U;
        require(w.set_cell_state(64,64,material,0,encode(tissue,4,stage)),"mismatched receiver");
        for(unsigned i=0;i<64;++i) (void)w.tick();
        require(w.stored_state_a(64,64)==0U,"resource port fed mismatched receiver");
        require(w.stored_state_a(64,65)==100U,"mismatched port drained its sender");
        std::uint64_t visits=0;
        for(unsigned i=0;i<64;++i) visits+=w.tick().visited_cells;
        require(visits==0U,"mismatched Root created a perpetual send/return loop");
    }
}
void warm_water_boundary_refusal_and_prepared_transfer() {
    World w(config(4)); prepare(w);
    // The growth source is selected; its warm northern Water neighbour is
    // resident but paused. This isolates a cross-chunk neighbour-owned move
    // from the Water kernel's own preparation and motion.
    w.set_simulation_region(RectI64{128,128,128,128});
    w.set(128,129,Material::PackedEarth);
    require(w.set_cell_state(128,127,Material::Water,17,0),"warm Water fixture");
    w.set_temperature(128,127,73);
    w.set(128,128,Material::FanCoral);
    for(unsigned i=0;i<16;++i) (void)w.tick();
    std::uint64_t water=0;
    for(int y=0;y<side;++y) for(int x=0;x<side;++x)
        if(w.stored_material(x,y)==Material::Water) water+=w.stored_state_a(x,y);
    require(water==17U,"unprepared warm-Water admission lost quantity");
    // Proactive reservation is outside the tick. Repainting the seed wakes
    // the same source; the tuple may now be moved with its temperature intact.
    w.reserve_temperature_region({0,0,256,256});
    w.set(128,128,Material::FanCoral);
    for(unsigned i=0;i<16;++i) (void)w.tick();
    water=0;
    bool warm_preserved=false;
    for(int y=0;y<side;++y) for(int x=0;x<side;++x)
        if(w.stored_material(x,y)==Material::Water) {
            water+=w.stored_state_a(x,y);
            warm_preserved=warm_preserved||w.stored_temperature(x,y)==73;
        }
    require(water==17U&&warm_preserved,"prepared flora transfer changed warm Water tuple");
    require(w.stored_material(128,127)==Material::FanCoral,
            "prepared aquatic source failed to admit the vacated growth cell");
}
}
int main(int argc,char** argv) {
    try {
        if(argc>2) throw std::runtime_error("usage: test_megaflora_fungal [capture-directory]");
        if(argc==2) captures=argv[1];
        specimens();
        finite_soil_networks_fruit_and_rest();
        terminal_foliage_cannot_steal_wound_resource();
        support_loss_and_refeeding();
        worker_parity_and_continuation();
        masked_parent_is_paused_and_real_severing_is_not();
        resource_ports_do_not_feed_mismatched_roots_or_species();
        warm_water_boundary_refusal_and_prepared_transfer();
        std::cout<<"MEGAFLORA_FUNGAL PASS checks="<<checks<<'\n';
        return 0;
    } catch(const std::exception& e) {
        std::cerr<<"MEGAFLORA_FUNGAL FAIL "<<e.what()<<'\n';
        return 1;
    }
}
