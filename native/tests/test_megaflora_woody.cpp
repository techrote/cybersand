#include "cybersand/world.hpp"
#include "cybersand/megaflora_woody.hpp"
#include "cybersand/material_rules.hpp"

#include <algorithm>
#include <array>
#include <chrono>
#include <cstdint>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <stdexcept>
#include <string>
#include <vector>

namespace {
using namespace cybersand;
namespace mf=cybersand::megaflora;
constexpr int width=256,height=768,origin_x=128,ground=640;
constexpr std::array trees{Material::BroadOak,Material::SpireTree,Material::BlueConifer,
    Material::DrywoodTree,Material::MangroveTree,Material::LatticeTree};
unsigned checks=0;
std::filesystem::path output;

void require(bool condition,const char* reason) {
    ++checks;
    if (!condition) throw std::runtime_error(reason);
}
WorldConfig configuration() {
    WorldConfig c;
    c.worker_threads=1; c.parallel_job_threshold=1;
    c.maximum_chunk_count=64; c.active_chunk_capacity=64; c.active_core_capacity=256;
    return c;
}
void rect(World& w,int x,int y,int sx,int sy,Material m) {
    for (int yy=y;yy<y+sy;++yy) for (int xx=x;xx<x+sx;++xx) w.set(xx,yy,m);
}
void specimen(World& w,Material tree) {
    w.reserve_region({0,0,width,height});
    w.set_simulation_region(RectI64{0,0,width,height});
    rect(w,0,0,width,1,Material::Wall); rect(w,0,height-1,width,1,Material::Wall);
    rect(w,0,0,1,height,Material::Wall); rect(w,width-1,0,1,height,Material::Wall);
    rect(w,20,ground+1,width-40,height-ground-2,Material::PackedEarth);
    w.set(origin_x,ground,tree);
}

struct Counts {
    std::array<std::uint64_t,8> roles{};
    std::uint64_t cells{},energy{},dormant{},fingerprint{1469598103934665603ULL};
    int min_x{width},max_x{-1},min_y{height},max_y{-1},min_aerial{height};
};
Counts inspect(const World& w,Material tree) {
    Counts result;
    for (int y=0;y<height;++y) for (int x=0;x<width;++x) {
        if (w.stored_material(x,y)!=tree) continue;
        const auto b=w.stored_state_b(x,y);
        const auto tissue=mf::role(b);
        ++result.cells; ++result.roles[static_cast<unsigned>(tissue)];
        result.energy+=w.stored_state_a(x,y);
        result.dormant+=w.stored_state_a(x,y)==0U;
        result.min_x=std::min(result.min_x,x); result.max_x=std::max(result.max_x,x);
        result.min_y=std::min(result.min_y,y); result.max_y=std::max(result.max_y,y);
        if (tissue!=mf::Role::Root) result.min_aerial=std::min(result.min_aerial,y);
        result.fingerprint=(result.fingerprint^static_cast<std::uint64_t>(y*width+x))*1099511628211ULL;
    }
    return result;
}
void capture(const World& w,const std::string& name) {
    if (output.empty()) return;
    std::filesystem::create_directories(output);
    // These are actual native simulated cells rendered through the same
    // role-aware woody palette, not authored silhouettes or GPU screenshots.
    std::ofstream f(output/(name+".ppm"),std::ios::binary);
    if (!f) throw std::runtime_error("cannot open woody capture");
    f<<"P6\n"<<width<<' '<<height<<"\n255\n";
    for (int y=0;y<height;++y) for (int x=0;x<width;++x) {
        const auto m=w.stored_material(x,y);
        const auto color=m>=Material::BroadOak&&m<=Material::LatticeTree
            ?mf::woody_color(m,static_cast<std::uint8_t>(w.stored_state_a(x,y)),w.stored_state_b(x,y),x,y)
            :MaterialRules::descriptor(m).rgba;
        for (unsigned channel=0;channel<3;++channel) f.put(static_cast<char>(color[channel]));
    }
    if (!f) throw std::runtime_error("woody capture write incomplete");
}
TickStats advance(World& w,int count) {
    TickStats stats{};
    for (int i=0;i<count;++i) stats=w.tick();
    return stats;
}

void enclosed_fixture(World& w) {
    w.reserve_region({0,0,128,128});
    w.set_simulation_region(RectI64{0,0,128,128});
    rect(w,60,60,12,12,Material::Wall);
}

void resource_backpressure_and_dormancy() {
    World w(configuration()); enclosed_fixture(w);
    require(w.set_cell_state(64,65,Material::BroadOak,0U,mf::encode(mf::Role::Anchor,0U,0U)),
        "resource fixture anchor");
    require(w.set_cell_state(64,64,Material::BroadOak,200U,mf::encode(mf::Role::Stem,4U,0U)),
        "resource fixture source");
    require(w.set_cell_state(64,63,Material::BroadOak,5U,mf::encode(mf::Role::Stem,4U,0U)),
        "resource fixture blocked receiver");
    advance(w,32);
    require(w.stored_state_a(64,63)==5U&&w.stored_state_a(64,64)==200U,
        "blocked positive receiver siphoned more resource from its parent");
    require(w.set_cell_state(64,63,Material::BroadOak,0U,mf::encode(mf::Role::Stem,4U,0U)),
        "resource fixture empty receiver");
    const auto stats=advance(w,256);
    const auto received=w.stored_state_a(64,63);
    require(received>0U&&received<=16U,"empty receiver did not get one bounded packet");
    require(w.stored_state_a(64,64)+received==200U,"routing minted or discarded packet resource");
    require(stats.active_blocks_after==0U,"blocked finite packet remained continuously active");
}

void established_roots_and_total_excavation() {
    World w(configuration());
    w.reserve_region({0,0,128,128});
    w.set_simulation_region(RectI64{0,0,128,128});
    rect(w,0,0,128,1,Material::Wall); rect(w,0,127,128,1,Material::Wall);
    rect(w,0,0,1,128,Material::Wall); rect(w,127,0,1,128,Material::Wall);
    rect(w,60,65,9,40,Material::PackedEarth);
    w.set(64,64,Material::BroadOak);
    advance(w,256);
    for(int dx=-1;dx<=1;++dx)
        require(w.stored_material(64+dx,65)==Material::BroadOak&&
            mf::role(w.stored_state_b(64+dx,65))==mf::Role::Root,
            "anchor did not replace its three adjacent soil contacts with roots");
    // A single sixteen-credit packet produces at most seven thick stems.
    // The ninth stem proves a second export after all three soil contacts
    // became the anchor's own root tissue.
    require(w.stored_material(64,55)==Material::BroadOak&&
        mf::role(w.stored_state_b(64,55))==mf::Role::Stem,
        "own roots invalidated anchor support and stranded its remaining supply");
    for(int y=1;y<127;++y) for(int x=1;x<127;++x)
        if(w.stored_material(x,y)==Material::PackedEarth) w.set(x,y,Material::Empty);
    const auto stats=advance(w,8192);
    unsigned roots=0,aerial=0;
    for(int y=1;y<127;++y) for(int x=1;x<127;++x) {
        if(w.stored_material(x,y)!=Material::BroadOak) continue;
        const auto role=mf::role(w.stored_state_b(x,y));
        roots+=role==mf::Role::Root;
        aerial+=role>=mf::Role::Stem&&role<=mf::Role::Foliage;
    }
    std::cout<<"WOODY_EXCAVATION roots="<<roots<<" aerial="<<aerial
        <<" active_blocks="<<stats.active_blocks_after<<'\n';
    require(roots==0U,"fully excavated root system retained a floating support cycle");
    require(aerial==0U,"uprooted crown remained alive after its entire root support retired");

    World isolated(configuration());
    isolated.reserve_region({0,0,128,128});
    isolated.set_simulation_region(RectI64{0,0,128,128});
    isolated.set(64,64,Material::BroadOak);
    advance(isolated,64);
    require(isolated.stored_state_a(64,64)==material_definition(Material::BroadOak).initial_state_a&&
        isolated.stored_material(64,63)==Material::Empty&&
        isolated.stored_material(64,65)==Material::Empty,
        "root support fix allowed a fresh isolated seed to germinate without substrate");
}

void cross_species_roots_and_blocked_tip_retirement() {
    {
        World w(configuration());
        w.reserve_region({0,0,128,128});
        w.set_simulation_region(RectI64{0,0,128,128});
        // TowerFungus explicitly declares a MycoNetwork root. The one soil
        // contact is replaced by that root, so support must follow the exact
        // parent link even though the two tissues have different materials.
        w.set(64,65,Material::PackedEarth); w.set(64,64,Material::TowerFungus);
        advance(w,1);
        require(w.stored_material(64,65)==Material::MycoNetwork&&
            mf::role(w.stored_state_b(64,65))==mf::Role::Root&&
            mf::parent(w.stored_state_b(64,65))==0U,
            "cross-species root fixture did not replace its soil contact");
        advance(w,1);
        require(w.stored_material(64,64)==Material::TowerFungus,
            "an exact declared cross-species child root failed to support its anchor");
    }
    {
        World w(configuration());
        w.reserve_region({0,0,128,128});
        w.set_simulation_region(RectI64{0,0,128,128});
        // Synthetic local-state boundary: the parent graph is acyclic, but
        // terminal aerial tissue occupies every proposed future root port.
        // A full upstream reservoir must not make an unsupported root immortal.
        // The distant floor retains falling residue inside the active region.
        rect(w,0,127,128,1,Material::Wall);
        require(w.set_cell_state(64,64,Material::BroadOak,96U,mf::encode(mf::Role::Anchor,1U,0U)),
            "blocked-root anchor");
        require(w.set_cell_state(64,65,Material::BroadOak,24U,mf::encode(mf::Role::Root,0U,0U)),
            "blocked-root tip");
        require(w.set_cell_state(64,63,Material::LatticeTree,1U,mf::encode(mf::Role::Foliage,4U,3U)),
            "blocked-root aerial port");
        require(w.set_cell_state(63,65,Material::LatticeTree,1U,mf::encode(mf::Role::Foliage,1U,3U)),
            "blocked-root left port");
        require(w.set_cell_state(65,65,Material::LatticeTree,1U,mf::encode(mf::Role::Foliage,7U,3U)),
            "blocked-root right port");
        require(w.set_cell_state(64,66,Material::LatticeTree,1U,mf::encode(mf::Role::Foliage,0U,3U)),
            "blocked-root downward port");
        const auto stats=advance(w,1024);
        require(w.stored_material(64,65)!=Material::BroadOak,
            "blocked unsupported root retained energy and never retired");
        require(w.stored_material(64,64)!=Material::BroadOak,
            "retired last root left an immortal floating anchor");
        require(stats.active_blocks_after==0U,"fully retired root fixture did not settle");
    }
}

void wood_differentiation_prevents_canopy_overrun() {
    for (bool competing:{false,true}) {
        World w(configuration()); enclosed_fixture(w);
        const auto canopy=competing?Material::BlueConifer:Material::BroadOak;
        require(w.set_cell_state(64,65,Material::BroadOak,0U,mf::encode(mf::Role::Anchor,0U,0U)),
            "differentiation anchor");
        require(w.set_cell_state(64,64,Material::BroadOak,32U,mf::encode(mf::Role::Stem,4U,0U)),
            "differentiation leader");
        // This canopy belongs to a side twig, not the leader's forward path.
        require(w.set_cell_state(65,63,canopy,0U,mf::encode(mf::Role::Twig,5U,3U)),
            "differentiation side twig");
        require(w.set_cell_state(64,63,canopy,7U,mf::encode(mf::Role::Foliage,2U,3U)),
            "differentiation overrun canopy");
        advance(w,1);
        if (competing) {
            require(w.stored_material(64,63)==Material::BlueConifer&&
                mf::role(w.stored_state_b(64,63))==mf::Role::Foliage,
                "wood differentiated through another species");
        } else {
            require(w.stored_material(64,63)==Material::BroadOak&&
                mf::role(w.stored_state_b(64,63))==mf::Role::Stem,
                "own foliage permanently blocked its woody leader");
            require(mf::parent(w.stored_state_b(64,63))==4U,
                "differentiated wood did not point back to the actual leader");
            require(w.stored_state_a(64,63)==7U&&w.stored_state_a(64,64)==31U,
                "differentiation failed to preserve target resource and pay one source credit");
        }
    }
    {
        World w(configuration()); enclosed_fixture(w);
        require(w.set_cell_state(66,63,Material::BroadOak,0U,mf::encode(mf::Role::Anchor,0U,0U)),
            "branch differentiation anchor");
        require(w.set_cell_state(63,65,Material::BroadOak,0U,mf::encode(mf::Role::Anchor,0U,0U)),
            "branch differentiation root anchor");
        require(w.set_cell_state(64,64,Material::BroadOak,32U,mf::encode(mf::Role::Branch,5U,0U)),
            "branch differentiation parent");
        require(w.set_cell_state(65,63,Material::BroadOak,7U,mf::encode(mf::Role::Twig,2U,3U)),
            "branch differentiation target");
        advance(w,1);
        require(mf::role(w.stored_state_b(65,63))==mf::Role::Branch&&
            mf::parent(w.stored_state_b(65,63))==5U,
            "major branch failed to differentiate an overrun twig");
        require(w.stored_state_a(65,63)==7U&&w.stored_state_a(64,64)==31U,
            "branch differentiation did not conserve the paid resource ledger");
    }
    {
        World w(configuration()); enclosed_fixture(w);
        require(w.set_cell_state(65,63,Material::BroadOak,0U,mf::encode(mf::Role::Anchor,0U,0U)),
            "parent exclusion root");
        require(w.set_cell_state(64,63,Material::BroadOak,7U,mf::encode(mf::Role::Foliage,2U,3U)),
            "parent exclusion parent");
        require(w.set_cell_state(64,64,Material::BroadOak,32U,mf::encode(mf::Role::Stem,0U,0U)),
            "parent exclusion child");
        advance(w,1);
        require(mf::role(w.stored_state_b(64,63))==mf::Role::Foliage&&
            w.stored_state_a(64,63)==7U,
            "differentiation rewrote its own parent and introduced a support cycle");
    }
}

void masked_support_is_not_a_cut() {
    World w(configuration()); enclosed_fixture(w);
    require(w.set_cell_state(64,65,Material::BroadOak,0U,mf::encode(mf::Role::Anchor,0U,0U)),
        "masked support anchor");
    require(w.set_cell_state(64,64,Material::BroadOak,0U,mf::encode(mf::Role::Stem,4U,0U)),
        "masked support stem");
    require(w.set_cell_state(64,63,Material::BroadOak,0U,mf::encode(mf::Role::Twig,4U,3U)),
        "masked support dependent twig");
    advance(w,16);
    w.configure_transient_obstacles({0,0,128,128});
    require(w.set_transient_obstacle(64,64,1U),"masked support obstacle admission");
    advance(w,32);
    require(w.stored_material(64,63)==Material::BroadOak&&
        mf::role(w.stored_state_b(64,63))==mf::Role::Twig,
        "temporary body mask falsely severed an existing support parent");
    w.clear_transient_obstacles(); advance(w,16);
    require(w.stored_material(64,63)==Material::BroadOak,
        "clearing a body mask did not restore the supported tissue");
    w.set(64,64,Material::Empty); advance(w,32);
    require(w.stored_material(64,63)==Material::Wood,
        "actual parent erasure was incorrectly treated as temporary occlusion");
}

void masked_parent_does_not_shield_exposed_tissue() {
    for(bool masked:{false,true}) {
        World w(configuration()); enclosed_fixture(w);
        require(w.set_cell_state(64,65,Material::BroadOak,0U,mf::encode(mf::Role::Anchor,0U,0U)),
            "masked-hazard anchor");
        require(w.set_cell_state(64,64,Material::BroadOak,0U,mf::encode(mf::Role::Stem,4U,0U)),
            "masked-hazard stem");
        require(w.set_cell_state(64,63,Material::BroadOak,0U,mf::encode(mf::Role::Twig,4U,3U)),
            "masked-hazard exposed twig");
        advance(w,16);
        if(masked) {
            w.configure_transient_obstacles({0,0,128,128});
            require(w.set_transient_obstacle(64,64,1U),"masked-hazard parent obstacle");
        }
        // Native Lava remains trapped in the surrounding Wall pocket. The
        // twig itself is exposed; only its exact support parent is hidden.
        w.set(65,63,Material::Lava);
        advance(w,64);
        require(w.stored_material(64,63)!=Material::BroadOak,
            "masking a support parent granted exposed tissue hazard immunity");
        if(masked) require(w.stored_material(64,64)==Material::BroadOak,
            "environmental witness mutated the actually body-masked parent");
    }
}

void environmental_damage(const World& mature) {
    const auto before=inspect(mature,Material::BroadOak);
    const auto bytes=mature.save_physical_state();
    for(const std::string scenario:{"control","crown-fire","acid-spill"}) {
        auto w=World::restore_physical_state(configuration(),bytes);
        require(w!=nullptr,"environmental witness restore refused");
        unsigned inserted=0;
        if(scenario=="crown-fire") {
            // Four finite ignition parcels touch naturally grown foliage.
            // No living cell is painted over and no fire is replenished.
            for(int y=before.min_aerial;y<ground-20&&inserted<4U;++y)
                for(int x=1;x<width-1&&inserted<4U;++x)
                    if(w->stored_material(x,y)==Material::BroadOak&&
                       mf::role(w->stored_state_b(x,y))==mf::Role::Foliage&&
                       w->stored_material(x,y-1)==Material::Empty&&((x+y)%17)==0) {
                        w->set(x,y-1,Material::Fire); ++inserted;
                    }
            require(inserted==4U,"grown crown lacked four empty ignition sites");
        } else if(scenario=="acid-spill") {
            for(int x=origin_x-24;x<origin_x+24;++x) {
                require(w->stored_material(x,before.min_aerial-4)==Material::Empty,
                    "acid spill would overwrite living tissue");
                w->set(x,before.min_aerial-4,Material::Acid); ++inserted;
            }
        }
        TickStats stats{};
        capture(*w,"broad-oak-"+scenario+"-start");
        for(int tick=1;tick<=1024;++tick) {
            stats=w->tick();
            if(tick==16||tick==64||tick==256||tick==1024) {
                const auto c=inspect(*w,Material::BroadOak);
                std::cout<<"WOODY_ENV scenario="<<scenario<<" tick="<<tick
                    <<" hazard_parcels="<<inserted<<" live="<<c.cells
                    <<" roots="<<c.roles[1]<<" foliage="<<c.roles[5]
                    <<" stored_energy="<<c.energy<<" active_blocks="<<stats.active_blocks_after
                    <<" visited="<<stats.visited_cells<<'\n';
                capture(*w,"broad-oak-"+scenario+"-tick"+std::to_string(tick));
            }
        }
        const auto after=inspect(*w,Material::BroadOak);
        if(scenario=="control") {
            require(after.fingerprint==before.fingerprint&&after.energy==before.energy,
                "mature untreated environmental control drifted");
        } else {
            require(after.cells<before.cells&&after.roles[5]<before.roles[5]/2U,
                "native environmental hazard failed to damage a grown canopy");
            require(after.roles[1]>0U&&w->stored_material(origin_x,ground)==Material::BroadOak,
                "canopy-local hazard unnecessarily killed the protected root reserve");
        }
    }
}

void growth_and_continuation(int steps) {
    std::array<std::uint64_t,trees.size()> shapes{};
    for (unsigned i=0;i<trees.size();++i) {
        const auto tree=trees[i];
        World w(configuration()); specimen(w,tree);
        const auto name=std::string(MaterialRules::descriptor(tree).name);
        capture(w,name+"-seed");
        const auto start=std::chrono::steady_clock::now();
        TickStats stats{};
        for (int tick=0;tick<steps;++tick) {
            stats=w.tick();
            if (tick==127||tick==511||tick==2047)
                capture(w,name+"-tick"+std::to_string(tick+1));
        }
        const double seconds=std::chrono::duration<double>(std::chrono::steady_clock::now()-start).count();
        const auto found=inspect(w,tree);
        shapes[i]=found.fingerprint;
        capture(w,name+"-mature");
        std::cout<<"WOODY_FORM id="<<static_cast<unsigned>(tree)<<" name="<<name
            <<" ticks="<<steps<<" cells="<<found.cells<<" width="<<found.max_x-found.min_x+1
            <<" height="<<found.max_y-found.min_y+1<<" aerial="<<ground-found.min_aerial+1
            <<" roots="<<found.roles[1]<<" stems="<<found.roles[2]<<" branches="<<found.roles[3]
            <<" twigs="<<found.roles[4]<<" foliage="<<found.roles[5]<<" zero_energy="<<found.dormant
            <<" stored_energy="<<found.energy<<" visited_last="<<stats.visited_cells
            <<" active_blocks_last="<<stats.active_blocks_after<<" seconds="<<seconds<<'\n';
        std::cout.flush();
        require(found.roles[1]>=10U,"woody specimen failed to root through terrain");
        require(found.roles[2]>=16U,"woody specimen failed to form a substantial trunk");
        require(found.roles[3]>=4U,"woody specimen failed to form major branches");
        require(found.roles[4]+found.roles[5]>=8U,"woody specimen lacked differentiated distal tissue");
        if(tree==Material::BlueConifer) {
            unsigned upper_foliage=0;
            const int middle=found.min_aerial+(ground-found.min_aerial+1)/2;
            for(int y=found.min_aerial;y<middle;++y) for(int x=1;x<width-1;++x)
                upper_foliage+=w.stored_material(x,y)==tree&&
                    mf::role(w.stored_state_b(x,y))==mf::Role::Foliage;
            require(upper_foliage>=96U,
                "conifer grew a mostly bare upper pole instead of a tapered crown");
        }

        if (tree==Material::SpireTree) {
            unsigned outward_wood=0;
            for(int y=found.min_aerial;y<ground;++y) for(int x=1;x<width-1;++x)
                outward_wood+=w.stored_material(x,y)==tree&&
                    mf::role(w.stored_state_b(x,y))==mf::Role::Branch&&
                    (x<=origin_x-24||x>=origin_x+24);
            require(outward_wood>=16U,
                "spire boughs folded into the trunk instead of growing outward");
            const auto bytes=w.save_physical_state();
            auto restored=World::restore_physical_state(configuration(),bytes);
            require(restored!=nullptr,"woody physical-state restore refused current domain");
            require(w.physical_state_hash()==restored->physical_state_hash(),"woody save/reload changed state");
            advance(w,128); advance(*restored,128);
            require(w.physical_state_hash()==restored->physical_state_hash(),"woody save/reload continuation diverged");
        }
        if (tree==Material::BroadOak) {
            environmental_damage(w);
            // A complete horizontal sever plus a solid blocker distinguishes
            // disconnected old tissue from fresh shoots crossing the wound.
            constexpr int wound=ground-24;
            rect(w,1,wound,width-2,2,Material::Wall);
            advance(w,768);
            std::uint64_t living_above=0;
            for (int y=1;y<wound;++y) for (int x=1;x<width-1;++x)
                living_above+=w.stored_material(x,y)==tree;
            capture(w,name+"-severed");
            require(living_above==0U,"disconnected crown retained living support after sever");
            require(w.stored_material(origin_x,ground)==tree,"sever unnecessarily killed surviving root anchor");
            rect(w,1,wound,width-2,2,Material::Empty);
            w.set(origin_x+1,ground,Material::NanoFeed);
            advance(w,768);
            capture(w,name+"-regrowth");
            require(w.stored_material(origin_x,wound)==tree,"fed root failed to regrow a cut stem");
        }
    }
    for (unsigned a=0;a<trees.size();++a) for (unsigned b=a+1;b<trees.size();++b)
        require(shapes[a]!=shapes[b],"different woody families produced identical native occupancy");
}

void depleted_residue_does_not_refuel() {
    World w(configuration());
    w.reserve_region({0,0,128,128});
    w.set_simulation_region(RectI64{0,0,128,128});
    w.set(63,65,Material::Wall);
    require(w.set_cell_state(64,64,Material::BroadOak,0U,mf::encode(mf::Role::Stem,4U,0U)),
        "cannot author unsupported woody control");
    advance(w,16);
    require(w.stored_material(64,64)==Material::Wood&&w.stored_state_a(64,64)==255U,
        "severed wood did not carry depleted-biomass marker");
    require(w.set_cell_state(63,64,Material::MycoNetwork,0U,mf::encode(mf::Role::Anchor,0U,0U)),
        "cannot author exhausted recycler control");
    advance(w,64);
    require(w.stored_material(64,64)==Material::Wood&&w.stored_state_a(64,64)==255U,
        "fungal recycler minted growth credits from depleted woody biomass");
    require(w.stored_state_a(63,64)==0U,"depleted biomass refueled the fungal control");
    // Deliberately authored old timber remains a distinct finite resource.
    require(w.set_cell_state(64,64,Material::Wood,0U,0U),
        "cannot replace depleted residue with authored timber control");
    advance(w,64);
    require(w.stored_material(64,64)!=Material::Wood,
        "depleted marker accidentally disabled ordinary authored deadwood decomposition");
}
} // namespace

int main(int argc,char** argv) {
    try {
        if (argc>1) output=argv[1];
        const int steps=argc>2?std::stoi(argv[2]):4096;
        if (steps<1||steps>32768) throw std::runtime_error("ticks must be 1..32768");
        resource_backpressure_and_dormancy();
        established_roots_and_total_excavation();
        cross_species_roots_and_blocked_tip_retirement();
        wood_differentiation_prevents_canopy_overrun();
        masked_support_is_not_a_cut();
        masked_parent_does_not_shield_exposed_tissue();
        growth_and_continuation(steps);
        depleted_residue_does_not_refuel();
        std::cout<<"MEGAFLORA_WOODY checks="<<checks<<" PASS\n";
        return 0;
    } catch (const std::exception& error) {
        std::cerr<<"MEGAFLORA_WOODY FAIL: "<<error.what()<<'\n';
        return 1;
    }
}
