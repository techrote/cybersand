#include "cybersand/world.hpp"
#include "cybersand/megaflora.hpp"
#include <algorithm>
#include <array>
#include <chrono>
#include <cstdint>
#include <filesystem>
#include <fstream>
#include <iomanip>
#include <iostream>
#include <stdexcept>
#include <string>
#include <vector>
#include <thread>

// Exact authored rectangles exported by test_megaflora_starts.gd. The probe
// owns one ordinary native World; morphology comes exclusively from World.
// Captures are native RGBA diagnostic planes, never claimed as Godot frames.
namespace {
using namespace cybersand;
struct Rect { int x,y,w,h,id; };
struct Recipe { int width{},height{}; std::vector<Rect> rectangles; };
struct Bounds {
    int min_x=8192,min_y=2048,max_x=-1,max_y=-1;
    void add(int x,int y) {
        min_x=std::min(min_x,x);min_y=std::min(min_y,y);
        max_x=std::max(max_x,x);max_y=std::max(max_y,y);
    }
};
void emit_bounds(const Bounds& b) {
    if(b.max_x<0) {std::cout<<"null";return;}
    std::cout<<"{\"x\":"<<b.min_x<<",\"y\":"<<b.min_y
        <<",\"width\":"<<b.max_x-b.min_x+1<<",\"height\":"<<b.max_y-b.min_y+1<<'}';
}
void require(bool condition,const char* why) { if(!condition) throw std::runtime_error(why); }
Recipe read(const std::filesystem::path& path) {
    std::ifstream in(path); require(bool(in),"cannot open normalized authored recipe");
    Recipe r; unsigned count=0; in>>r.width>>r.height>>count;
    require(bool(in)&&r.width>=64&&r.height>=64&&r.width<=8192&&r.height<=2048&&count<=32768,
            "invalid recipe extent or rectangle capacity");
    r.rectangles.reserve(count);
    for(unsigned i=0;i<count;++i) {
        Rect row{}; in>>row.x>>row.y>>row.w>>row.h>>row.id;
        require(bool(in)&&row.x>=0&&row.y>=0&&row.w>0&&row.h>0&&
                row.x+row.w<=r.width&&row.y+row.h<=r.height&&row.id>=0&&row.id<=197&&row.id!=10,
                "invalid normalized authored rectangle");
        r.rectangles.push_back(row);
    }
    std::string trailing; require(!(in>>trailing),"trailing normalized recipe data");
    return r;
}
void capture(const World& w,const Recipe& r,const std::filesystem::path& path) {
    std::vector<std::uint8_t> rgba(static_cast<std::size_t>(r.width)*r.height*4U);
    w.copy_rgba({0,0,r.width,r.height},rgba,static_cast<std::size_t>(r.width)*4U);
    std::vector<std::uint8_t> rgb(static_cast<std::size_t>(r.width)*r.height*3U);
    for(std::size_t i=0,j=0;i<rgba.size();i+=4U,j+=3U) {
        rgb[j]=rgba[i]; rgb[j+1U]=rgba[i+1U]; rgb[j+2U]=rgba[i+2U];
    }
    std::ofstream out(path,std::ios::binary);
    out<<"P6\n"<<r.width<<' '<<r.height<<"\n255\n";
    out.write(reinterpret_cast<const char*>(rgb.data()),static_cast<std::streamsize>(rgb.size()));
    require(bool(out),"native capture write failed");
    out.close();if(!out)throw std::runtime_error("image close failed");

    // Read-only observation after the original native image. No extra tick,
    // edit, resource, altered seed or changed simulation configuration.
    const auto physical=w.save_physical_state();
    auto physical_path=path;physical_path.replace_extension(".cyps");
    std::ofstream saved(physical_path,std::ios::binary);
    saved.write(reinterpret_cast<const char*>(physical.data()),static_cast<std::streamsize>(physical.size()));
    if(!saved)throw std::runtime_error("woody preservation physical write failed");
    auto cells_path=path;cells_path.replace_extension(".cells");
    std::ofstream cells(cells_path,std::ios::binary);
    cells.write("CYMP1",5);
    for(const auto value:{r.width,r.height})for(unsigned byte=0;byte<4;++byte)
        cells.put(static_cast<char>((static_cast<unsigned>(value)>>(byte*8U))&255U));
    for(int y=0;y<r.height;++y)for(int x=0;x<r.width;++x){
        cells.put(static_cast<char>(w.stored_material(x,y)));
        const auto a=w.stored_state_a(x,y);cells.put(static_cast<char>(a&255U));cells.put(static_cast<char>(a>>8U));
        cells.put(static_cast<char>(w.stored_state_b(x,y)));
        const auto t=static_cast<std::uint16_t>(w.stored_temperature(x,y));
        cells.put(static_cast<char>(t&255U));cells.put(static_cast<char>(t>>8U));
    }
    if(!cells)throw std::runtime_error("woody preservation canonical write failed");

    saved.close();cells.close();
    if(!saved||!cells)throw std::runtime_error("snapshot close failed");
    auto ready=path;ready.replace_extension(".ready");
    auto temporary=ready;temporary+=".part";
    std::ofstream marker(temporary);marker<<"CAPTURE_READY_1\n";marker.close();
    if(!marker)throw std::runtime_error("capture marker failed");
    std::filesystem::rename(temporary,ready);
    auto sealed=path;sealed.replace_extension(".sealed");
    const auto deadline=std::chrono::steady_clock::now()+std::chrono::seconds(60);
    while(!std::filesystem::exists(sealed)){
        if(std::chrono::steady_clock::now()>deadline)throw std::runtime_error("capture custody timed out");
        std::this_thread::sleep_for(std::chrono::milliseconds(10));
    }

}
void census(const World& w,const Recipe& r,unsigned tick,const TickStats& s) {
    std::array<std::uint64_t,31> species{}; std::array<std::uint64_t,8> roles{};
    std::array<Bounds,31> bounds{},aerial_bounds{};
    std::uint64_t funded=0,zero_energy=0,energy=0,water=0;
    for(int y=0;y<r.height;++y) for(int x=0;x<r.width;++x) {
        const auto m=w.stored_material(x,y);
        if(m==Material::Water) water+=w.stored_state_a(x,y);
        if(!megaflora::is_flora(m)) continue;
        ++species[static_cast<unsigned>(m)-167U];
        bounds[static_cast<unsigned>(m)-167U].add(x,y);
        if(megaflora::role(w.stored_state_b(x,y))!=megaflora::Role::Root)
            aerial_bounds[static_cast<unsigned>(m)-167U].add(x,y);
        ++roles[static_cast<unsigned>(megaflora::role(w.stored_state_b(x,y)))];
        const auto a=megaflora::energy(w.stored_state_a(x,y)); energy+=a;
        if(a!=0U) ++funded; else ++zero_energy;
    }
    std::cout<<"MEGAFLORA_GALLERY_CENSUS {\"tick\":"<<tick<<",\"funded_tissue\":"<<funded
        <<",\"zero_energy_tissue\":"<<zero_energy<<",\"stored_resource\":"<<energy
        <<",\"water_quantity\":"<<water<<",\"active_chunks\":"<<s.active_chunks_after
        <<",\"active_blocks\":"<<s.active_blocks_after<<",\"last_tick_visits\":"<<s.visited_cells
        <<",\"resident_cell_bytes\":"<<w.resident_cell_bytes()
        <<",\"owned_storage_estimate_bytes\":"<<w.current_resident_storage_bytes()
        <<",\"species\":[";
    for(unsigned i=0;i<species.size();++i) std::cout<<(i?",":"")<<species[i];
    std::cout<<"],\"roles\":[";
    for(unsigned i=0;i<roles.size();++i) std::cout<<(i?",":"")<<roles[i];
    std::cout<<"],\"species_bounds\":[";
    for(unsigned i=0;i<bounds.size();++i) {if(i)std::cout<<',';emit_bounds(bounds[i]);}
    std::cout<<"],\"species_aerial_bounds\":[";
    for(unsigned i=0;i<aerial_bounds.size();++i) {if(i)std::cout<<',';emit_bounds(aerial_bounds[i]);}
    std::cout<<"],\"content_hash\":\""<<std::hex<<w.content_hash()<<std::dec<<"\"}\n";
}
} // namespace
int main(int argc,char** argv) {
    try {
        require(argc==4||argc==5,"usage: megaflora_gallery normalized.rects ticks output-directory [workers]");
        const auto recipe=read(argv[1]); const unsigned duration=std::stoul(argv[2]);
        require(duration>0U&&duration<=100000U,"invalid finite tick campaign");
        const unsigned workers=argc==5?static_cast<unsigned>(std::stoul(argv[4])):1U;
        require(workers>=1U&&workers<=16U,"invalid worker count");
        const std::filesystem::path output=argv[3]; std::filesystem::create_directories(output);
        WorldConfig config; config.worker_threads=workers;
        config.maximum_chunk_count=2048; config.active_chunk_capacity=2048;
        World world(config); world.reserve_region({0,0,recipe.width,recipe.height});
        world.set_simulation_region(RectI64{0,0,recipe.width,recipe.height});
        for(const auto& r:recipe.rectangles) for(int y=r.y;y<r.y+r.h;++y) for(int x=r.x;x<r.x+r.w;++x)
            world.set(x,y,static_cast<Material>(r.id));
        TickStats latest{};
        capture(world,recipe,output/"tick-000000.ppm"); census(world,recipe,0,latest);
        std::uint64_t visits=0,late_visits=0; unsigned observed=0;
        double tick_seconds=0,late_seconds=0;
        for(unsigned tick=1;tick<=duration;++tick) {
            const auto begin=std::chrono::steady_clock::now(); latest=world.tick();
            const double elapsed=std::chrono::duration<double>(std::chrono::steady_clock::now()-begin).count();
            tick_seconds+=elapsed; visits+=latest.visited_cells;
            observed=std::max(observed,latest.worker_threads_observed);
            if(tick>duration*3U/4U) {late_seconds+=elapsed;late_visits+=latest.visited_cells;}
            if(tick==64U||tick==256U||tick==1024U||tick==4096U||
               tick==8192U||tick==16384U||tick==duration) {
                capture(world,recipe,output/("tick-"+std::to_string(tick)+".ppm"));
                census(world,recipe,tick,latest);
            }
        }
        std::cout<<std::setprecision(9)<<"MEGAFLORA_GALLERY_RESULT {\"ticks\":"<<duration
            <<",\"configured_workers\":"<<workers<<",\"observed_workers\":"<<observed
            <<",\"native_tick_seconds\":"<<tick_seconds<<",\"ticks_per_second\":"<<duration/tick_seconds
            <<",\"visited_cells\":"<<visits<<",\"late_native_seconds\":"<<late_seconds
            <<",\"late_visited_cells\":"<<late_visits<<",\"failed\":"<<(world.has_failed()?"true":"false")<<"}\n";
        return world.has_failed()?1:0;
    } catch(const std::exception& e) {
        std::cerr<<"MEGAFLORA_GALLERY_FAIL "<<e.what()<<'\n'; return 1;
    }
}
