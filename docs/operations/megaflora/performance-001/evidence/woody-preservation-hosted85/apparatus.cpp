#include "cybersand/world.hpp"
#include "cybersand/megaflora.hpp"
#include "cybersand/megaflora_woody.hpp"
#include "cybersand/material_rules.hpp"
#include <algorithm>
#include <array>
#include <chrono>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <sstream>
#include <stdexcept>
#include <string>
#include <vector>

// Actual native World specimens, not a planner-only renderer. A single default
// seed and finite soil are the only living/resource authoring operations.
namespace {
using namespace cybersand;
namespace mf=cybersand::megaflora;
struct Census {
    std::array<std::uint64_t,8> roles{};
    std::array<std::uint64_t,8> energy_by_role{};
    std::uint64_t count{},energy{};
    std::uint64_t sleeve_energy{},leaf_fronts{},unfunded_leaf_fronts{};
    int minx=8192,miny=2048,maxx=-1,maxy=-1,min_aerial=2048;
};
void rectangle(World& world,int x,int y,int w,int h,Material m) {
    for(int yy=y;yy<y+h;++yy) for(int xx=x;xx<x+w;++xx) world.set(xx,yy,m);
}
Census census(const World& world,Material species,int w,int h) {
    Census c;
    for(int y=0;y<h;++y) for(int x=0;x<w;++x) {
        if(world.stored_material(x,y)!=species) continue;
        const auto role=mf::role(world.stored_state_b(x,y));
        ++c.count; ++c.roles[static_cast<unsigned>(role)];
        const auto energy=mf::energy(world.stored_state_a(x,y));
        c.energy+=energy; c.energy_by_role[static_cast<unsigned>(role)]+=energy;
        if(role==mf::Role::Branch&&mf::phase(world.stored_state_b(x,y))==3U)
            c.sleeve_energy+=energy;
        if(role==mf::Role::Foliage&&mf::phase(world.stored_state_b(x,y))<3U) {
            mf::Context local{}; local.species=species; local.x=x; local.y=y;
            local.energy=energy; local.state=world.stored_state_b(x,y);
            local.development=mf::development(world.stored_state_a(x,y));
            const auto plan=mf::woody_plan(local);
            bool open=false;
            for(unsigned i=0;i<plan.count;++i)
                open=open||world.stored_material(x+plan.buds[i].dx,y+plan.buds[i].dy)==Material::Empty;
            c.leaf_fronts+=open; c.unfunded_leaf_fronts+=open&&energy==0U;
        }
        c.minx=std::min(c.minx,x); c.miny=std::min(c.miny,y);
        c.maxx=std::max(c.maxx,x); c.maxy=std::max(c.maxy,y);
        if(role!=mf::Role::Root) c.min_aerial=std::min(c.min_aerial,y);
    }
    return c;
}
void capture(const World& world,int w,int h,const std::filesystem::path& path) {
    std::ofstream f(path,std::ios::binary);
    if(!f) throw std::runtime_error("cannot open native capture");
    f<<"P6\n"<<w<<' '<<h<<"\n255\n";
    for(int y=0;y<h;++y) for(int x=0;x<w;++x) {
        const auto m=world.stored_material(x,y);
        const auto rgba=mf::is_woody(m)?mf::woody_color(m,mf::energy(world.stored_state_a(x,y)),
            world.stored_state_b(x,y),x,y):MaterialRules::descriptor(m).rgba;
        for(unsigned i=0;i<3U;++i) f.put(static_cast<char>(rgba[i]));
    }
    if(!f) throw std::runtime_error("native capture write failed");
    // Read-only observation after the original native image. No extra tick,
    // edit, resource, altered seed or changed simulation configuration.
    const auto physical=world.save_physical_state();
    auto physical_path=path;physical_path.replace_extension(".cyps");
    std::ofstream saved(physical_path,std::ios::binary);
    saved.write(reinterpret_cast<const char*>(physical.data()),static_cast<std::streamsize>(physical.size()));
    if(!saved)throw std::runtime_error("woody preservation physical write failed");
    auto cells_path=path;cells_path.replace_extension(".cells");
    std::ofstream cells(cells_path,std::ios::binary);
    cells.write("CYMP1",5);
    for(const auto value:{w,h})for(unsigned byte=0;byte<4;++byte)
        cells.put(static_cast<char>((static_cast<unsigned>(value)>>(byte*8U))&255U));
    for(int y=0;y<h;++y)for(int x=0;x<w;++x){
        cells.put(static_cast<char>(world.stored_material(x,y)));
        const auto a=world.stored_state_a(x,y);cells.put(static_cast<char>(a&255U));cells.put(static_cast<char>(a>>8U));
        cells.put(static_cast<char>(world.stored_state_b(x,y)));
        const auto t=static_cast<std::uint16_t>(world.stored_temperature(x,y));
        cells.put(static_cast<char>(t&255U));cells.put(static_cast<char>(t>>8U));
    }
    if(!cells)throw std::runtime_error("woody preservation canonical write failed");

}
void trace_unfunded_front(const World& world,int start_x,int start_y,unsigned maximum_steps) {
    int x=start_x,y=start_y;
    for(unsigned step=0;step<maximum_steps;++step) {
        const auto child_material=world.stored_material(x,y);
        const auto child_bits=world.stored_state_b(x,y),child_development=mf::development(world.stored_state_a(x,y));
        if(!mf::is_woody(child_material)||mf::role(child_bits)==mf::Role::Anchor) return;
        const auto parent=mf::parent(child_bits);
        const int px=x+mf::kDx[parent],py=y+mf::kDy[parent];
        mf::Context source{}; source.species=world.stored_material(px,py); source.x=px; source.y=py;
        source.energy=mf::energy(world.stored_state_a(px,py)); source.development=mf::development(world.stored_state_a(px,py));
        source.state=world.stored_state_b(px,py);
        if(!mf::is_woody(source.species)) return;
        for(int dy=-1;dy<=1;++dy) for(int dx=-1;dx<=1;++dx)
            source.cells[static_cast<unsigned>((dy+1)*3+dx+1)]={world.stored_material(px+dx,py+dy),
                mf::energy(world.stored_state_a(px+dx,py+dy)),world.stored_state_b(px+dx,py+dy),
                mf::development(world.stored_state_a(px+dx,py+dy))};
        if(mf::role(source.state)==mf::Role::Anchor) source.state=mf::encode(mf::Role::Anchor,0U,mf::phase(source.state));
        const auto plan=mf::woody_plan(source);
        bool matched=false; unsigned weight=0U;
        for(unsigned i=0;i<plan.count;++i) {
            const auto& bud=plan.buds[i];
            if(px+bud.dx==x&&py+bud.dy==y&&bud.role==mf::role(child_bits)&&
                bud.phase==mf::phase(child_bits)&&bud.development==child_development) {
                matched=true;weight=bud.weight;
            }
        }
        if(!matched||weight==0U||source.energy>0U) {
            std::cout<<"WOODY_FRONT_TRACE start="<<start_x<<','<<start_y<<" path_steps="<<step
                <<" child="<<x<<','<<y<<" child_role="<<static_cast<unsigned>(mf::role(child_bits))
                <<" child_phase="<<static_cast<unsigned>(mf::phase(child_bits))<<" child_development="<<static_cast<unsigned>(child_development)
                <<" parent="<<px<<','<<py<<" parent_role="<<static_cast<unsigned>(mf::role(source.state))
                <<" parent_phase="<<static_cast<unsigned>(mf::phase(source.state))<<" parent_development="<<static_cast<unsigned>(source.development)
                <<" parent_energy="<<static_cast<unsigned>(source.energy)<<" matched="<<matched<<" weight="<<weight<<'\n';
            return;
        }
        x=px;y=py;
    }
}
unsigned bole_width(const World& world,Material species,int x,int y,int w) {
    auto timber=[&](int px) {
        if(px<1||px>=w-1||world.stored_material(px,y)!=species) return false;
        const auto role=mf::role(world.stored_state_b(px,y));
        return role==mf::Role::Stem||role==mf::Role::Branch;
    };
    if(!timber(x)) return 0;
    int left=x,right=x;
    while(timber(left-1)) --left;
    while(timber(right+1)) ++right;
    return static_cast<unsigned>(right-left+1);
}
void report(const World& world,Material species,int w,int h,int ground,int x,
            unsigned tick,const TickStats& stats,const std::vector<double>& times) {
    const auto c=census(world,species,w,h);
    auto sorted=times; std::sort(sorted.begin(),sorted.end());
    const auto quantile=[&](double p) {return sorted.empty()?0.0:sorted[static_cast<std::size_t>(p*static_cast<double>(sorted.size()-1))];};
    double seconds=0; for(double value:times) seconds+=value;
    std::cout<<"MEGAFLORA002_WOODY {\"id\":"<<static_cast<unsigned>(species)
        <<",\"name\":\""<<MaterialRules::descriptor(species).name<<"\",\"tick\":"<<tick
        <<",\"width\":"<<w<<",\"height\":"<<h<<",\"seed_x\":"<<x<<",\"ground\":"<<ground
        <<",\"cells\":"<<c.count<<",\"aerial_height\":"<<ground-c.min_aerial+1
        <<",\"extent_width\":"<<c.maxx-c.minx+1<<",\"bole_width_at_12\":"<<bole_width(world,species,x,ground-12,w)
        <<",\"energy\":"<<c.energy<<",\"roles\":[";
    for(unsigned i=0;i<c.roles.size();++i) std::cout<<(i?",":"")<<c.roles[i];
    std::cout<<"],\"energy_by_role\":[";
    for(unsigned i=0;i<c.energy_by_role.size();++i) std::cout<<(i?",":"")<<c.energy_by_role[i];
    std::cout<<"],\"sleeve_energy\":"<<c.sleeve_energy<<",\"leaf_fronts\":"<<c.leaf_fronts
        <<",\"unfunded_leaf_fronts\":"<<c.unfunded_leaf_fronts
        <<",\"active_blocks\":"<<stats.active_blocks_after<<",\"visited_last\":"<<stats.visited_cells
        <<",\"native_seconds\":"<<seconds<<",\"cumulative_tick_p50_ms\":"<<quantile(0.5)*1000
        <<",\"cumulative_tick_p95_ms\":"<<quantile(0.95)*1000<<",\"cumulative_tick_p99_ms\":"<<quantile(0.99)*1000
        <<",\"content_hash\":\""<<std::hex<<world.content_hash()<<std::dec<<"\"}\n";
    std::cout.flush();
    if(stats.active_blocks_after==0U&&c.unfunded_leaf_fronts>0U) {
        unsigned traces=0U;
        for(int y=1;y<h-1&&traces<3U;++y) for(int x=1;x<w-1&&traces<3U;++x) {
            if(world.stored_material(x,y)!=species||mf::role(world.stored_state_b(x,y))!=mf::Role::Foliage||
                mf::phase(world.stored_state_b(x,y))>=3U||mf::energy(world.stored_state_a(x,y))!=0U) continue;
            mf::Context leaf{}; leaf.species=species; leaf.x=x; leaf.y=y;
            leaf.state=world.stored_state_b(x,y); leaf.development=mf::development(world.stored_state_a(x,y));
            for(int dy=-1;dy<=1;++dy) for(int dx=-1;dx<=1;++dx)
                leaf.cells[static_cast<unsigned>((dy+1)*3+dx+1)]={world.stored_material(x+dx,y+dy),
                    mf::energy(world.stored_state_a(x+dx,y+dy)),world.stored_state_b(x+dx,y+dy),
                    mf::development(world.stored_state_a(x+dx,y+dy))};
            const auto plan=mf::woody_plan(leaf);
            bool open=false;
            for(unsigned i=0;i<plan.count;++i)
                open=open||world.stored_material(x+plan.buds[i].dx,y+plan.buds[i].dy)==Material::Empty;
            if(open) {trace_unfunded_front(world,x,y,static_cast<unsigned>(w*h));++traces;}
        }
    }
}
}
int main(int argc,char** argv) {
    try {
        if(argc<3||argc>9) throw std::runtime_error("usage: megaflora002_woody output ticks [width height ground species-csv seed-offset workers]");
        const std::filesystem::path output=argv[1];
        const unsigned ticks=static_cast<unsigned>(std::stoul(argv[2]));
        const int width=argc>3?std::stoi(argv[3]):256,height=argc>4?std::stoi(argv[4]):768;
        const int ground=argc>5?std::stoi(argv[5]):640,offset=argc>7?std::stoi(argv[7]):0;
        const unsigned workers=argc>8?static_cast<unsigned>(std::stoul(argv[8])):1U;
        if(ticks<1U||ticks>100000U||width<128||width>8192||height<128||height>2048||
           ground<32||ground>=height-8||workers<1U||workers>16U) throw std::runtime_error("invalid specimen bounds");
        std::vector<Material> species;
        std::stringstream ids(argc>6?argv[6]:"167,168,169,170,171,172,186,187,188,189");
        for(std::string token;std::getline(ids,token,',');) {
            const auto m=static_cast<Material>(std::stoul(token));
            if(!mf::is_woody(m)) throw std::runtime_error("specimen is not woody");
            species.push_back(m);
        }
        std::filesystem::create_directories(output);
        for(auto tree:species) {
            WorldConfig config; config.worker_threads=workers; config.parallel_job_threshold=1;
            config.maximum_chunk_count=2048; config.active_chunk_capacity=2048; config.active_core_capacity=4096;
            World world(config); world.reserve_region({0,0,width,height});
            world.set_simulation_region(RectI64{0,0,width,height});
            rectangle(world,0,0,width,1,Material::Wall); rectangle(world,0,height-1,width,1,Material::Wall);
            rectangle(world,0,0,1,height,Material::Wall); rectangle(world,width-1,0,1,height,Material::Wall);
            rectangle(world,20,ground+1,width-40,height-ground-2,Material::PackedEarth);
            const int x=width/2+offset;
            if(x<20||x>=width-20) throw std::runtime_error("seed is outside soil");
            world.set(x,ground,tree);
            const auto name=std::to_string(static_cast<unsigned>(tree));
            capture(world,width,height,output/(name+"-tick0.ppm"));
            TickStats latest{}; std::vector<double> elapsed; elapsed.reserve(ticks);
            for(unsigned tick=1;tick<=ticks;++tick) {
                const auto begin=std::chrono::steady_clock::now(); latest=world.tick();
                elapsed.push_back(std::chrono::duration<double>(std::chrono::steady_clock::now()-begin).count());
                if(tick==128U||tick==512U||tick==2048U||tick==4096U||tick==8192U||tick==ticks) {
                    capture(world,width,height,output/(name+"-tick"+std::to_string(tick)+".ppm"));
                    report(world,tree,width,height,ground,x,tick,latest,elapsed);
                }
            }
            if(world.has_failed()) throw std::runtime_error("World entered failed state");
        }
        return 0;
    } catch(const std::exception& e) {std::cerr<<"MEGAFLORA002_WOODY FAIL "<<e.what()<<'\n';return 1;}
}
