// Separate diagnostic: one paid aerial clipping repair with every root retained.
#include "cybersand/world.hpp"
#include "cybersand/megaflora_woody.hpp"
#include <algorithm>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <stdexcept>
#include <string>
#include <vector>
using namespace cybersand;
namespace mf=cybersand::megaflora;
namespace fs=std::filesystem;
constexpr int width=192,height=256,ground=220,seed_x=96;
void require(bool v,const char* s){if(!v)throw std::runtime_error(s);}
void capture(const World& w,const fs::path& p){
 const auto bytes=w.save_physical_state();std::ofstream saved(p.string()+".cyps",std::ios::binary);
 saved.write(reinterpret_cast<const char*>(bytes.data()),static_cast<std::streamsize>(bytes.size()));
 std::ofstream cells(p.string()+".cells",std::ios::binary);cells.write("CYMP1",5);
 for(const auto v:{width,height})for(unsigned b=0;b<4;++b)cells.put(static_cast<char>((v>>(8U*b))&255U));
 for(int y=0;y<height;++y)for(int x=0;x<width;++x){
  cells.put(static_cast<char>(w.stored_material(x,y)));const auto a=w.stored_state_a(x,y);
  cells.put(static_cast<char>(a&255U));cells.put(static_cast<char>(a>>8U));cells.put(static_cast<char>(w.stored_state_b(x,y)));
  const auto t=static_cast<std::uint16_t>(w.stored_temperature(x,y));cells.put(static_cast<char>(t&255U));cells.put(static_cast<char>(t>>8U));
 }
 require(bool(saved)&&bool(cells),"snapshot write failed");
}
std::vector<std::uint32_t> roots(const World& w){
 std::vector<std::uint32_t> r;
 for(int y=0;y<height;++y)for(int x=0;x<width;++x)
  if(mf::is_flora(w.stored_material(x,y))&&mf::role(w.stored_state_b(x,y))==mf::Role::Root){
   // Roots may legitimately relay finite credit into repair. Preserve their
   // positions, species, directed support and development, not a frozen budget.
   r.push_back(static_cast<unsigned>(y*width+x));r.push_back(static_cast<unsigned>(w.stored_material(x,y))|(w.stored_state_a(x,y)&0xff00U)|(static_cast<unsigned>(w.stored_state_b(x,y))<<16U));
  }
 return r;
}
std::uint64_t energy(const World& w){
 std::uint64_t r=0;
 for(int y=0;y<height;++y)for(int x=0;x<width;++x)if(mf::is_flora(w.stored_material(x,y)))r+=mf::energy(w.stored_state_a(x,y));
 return r;
}
void discover(const World& w,unsigned first_rest){
 unsigned found=0;
 for(int y=2;y<ground-8;++y)for(int x=2;x<width-2;++x){
  if(w.stored_material(x,y)!=Material::BroadOak||mf::energy(w.stored_state_a(x,y))==0)continue;
  mf::Context c{};c.species=Material::BroadOak;c.x=x;c.y=y;c.state=w.stored_state_b(x,y);
  c.energy=mf::energy(w.stored_state_a(x,y));c.development=mf::development(w.stored_state_a(x,y));
  if(mf::role(c.state)!=mf::Role::Stem&&mf::role(c.state)!=mf::Role::Branch&&mf::role(c.state)!=mf::Role::Twig)continue;
  for(int dy=-1;dy<=1;++dy)for(int dx=-1;dx<=1;++dx){const auto a=w.stored_state_a(x+dx,y+dy);c.cells[static_cast<unsigned>((dy+1)*3+dx+1)]={w.stored_material(x+dx,y+dy),mf::energy(a),w.stored_state_b(x+dx,y+dy),mf::development(a)};}
  const auto p=mf::woody_plan(c);
  for(unsigned i=0;i<p.count;++i){const auto& b=p.buds[i];const int tx=x+b.dx,ty=y+b.dy;const auto bits=w.stored_state_b(tx,ty);
   if(b.role!=mf::Role::Foliage||b.phase!=3||w.stored_material(tx,ty)!=Material::BroadOak||mf::role(bits)!=mf::Role::Foliage||mf::phase(bits)!=3)continue;
   if(mf::parent(bits)!=mf::direction(-b.dx,-b.dy))continue;
   if(tx%64!=0&&tx%64!=63&&ty%64!=0&&ty%64!=63)continue;
   std::cout<<"CLIP_CANDIDATE "<<tx<<' '<<ty<<" parent "<<x<<' '<<y<<" energy "<<unsigned(c.energy)<<" first_rest "<<first_rest<<'\n';
   if(++found==20)return;
  }
 }
 require(found!=0,"no funded terminal clip at a chunk boundary");
}

int main(int argc,char** argv){
 try{
  require(argc==2||argc==4||argc==5,"usage: clipping output [clip_x clip_y [workers]]");
  const fs::path output=argv[1];fs::create_directories(output);
  WorldConfig cfg;cfg.chunk_size=64;cfg.worker_threads=argc==5?static_cast<unsigned>(std::stoul(argv[4])):1U;
  cfg.parallel_job_threshold=1;cfg.maximum_chunk_count=128;cfg.active_chunk_capacity=128;cfg.active_core_capacity=256;
  World w(cfg);w.reserve_region({0,0,width,height});w.set_simulation_region(RectI64{0,0,width,height});
  for(int x=0;x<width;++x){w.set(x,0,Material::Wall);w.set(x,height-1,Material::Wall);}
  for(int y=0;y<height;++y){w.set(0,y,Material::Wall);w.set(width-1,y,Material::Wall);}
  for(int y=ground+1;y<height-1;++y)for(int x=20;x<width-20;++x)w.set(x,y,Material::PackedEarth);
  w.set(seed_x,ground,Material::BroadOak);TickStats latest{};unsigned first_rest=0;
  for(unsigned t=1;t<=32768;++t){latest=w.tick();if(latest.visited_cells==0&&latest.active_blocks_after==0){if(!first_rest)first_rest=t;}else first_rest=0;}
  require(latest.visited_cells==0&&latest.active_blocks_after==0,"small Oak did not reach pre-clip rest");
  if(argc==2){discover(w,first_rest);return 0;}
  const int cx=std::stoi(argv[2]),cy=std::stoi(argv[3]);require(cx>1&&cx<width-2&&cy>1&&cy<ground,"clip outside aerial tissue");
  const auto material=w.stored_material(cx,cy);const auto bits=w.stored_state_b(cx,cy);
  require(material==Material::BroadOak&&mf::role(bits)!=mf::Role::Root&&mf::role(bits)!=mf::Role::Anchor,"clip must remove one actual aerial tissue cell");
  const auto root_before=roots(w);const auto e_before=energy(w);const auto removed=mf::energy(w.stored_state_a(cx,cy));
  const auto p=mf::parent(bits);const int px=cx+mf::kDx[p],py=cy+mf::kDy[p];const auto parent_credit=mf::energy(w.stored_state_a(px,py));
  require(parent_credit>0,"repair source must have finite credit");capture(w,output/"before-clip");
  w.set(cx,cy,Material::Empty);capture(w,output/"after-removal");require(w.stored_material(cx,cy)==Material::Empty,"ordinary removal failed");
  unsigned repaired=0,rest=0;std::uint64_t visits=0,moved=0;std::size_t max_blocks=0;
  std::ofstream trace(output/"response.csv");trace<<"tick,visited,moved,active_blocks,clip_material,clip_state_a,clip_state_b,parent_credit\n";
  for(unsigned t=1;t<=4096;++t){latest=w.tick();visits+=latest.visited_cells;moved+=latest.moved_cells;max_blocks=std::max(max_blocks,latest.active_blocks_after);
   if(!repaired&&w.stored_material(cx,cy)==material)repaired=t;
   if(latest.visited_cells==0&&latest.active_blocks_after==0){if(!rest)rest=t;}else rest=0;
   trace<<t<<','<<latest.visited_cells<<','<<latest.moved_cells<<','<<latest.active_blocks_after<<','<<unsigned(w.stored_material(cx,cy))<<','<<w.stored_state_a(cx,cy)<<','<<unsigned(w.stored_state_b(cx,cy))<<','<<unsigned(mf::energy(w.stored_state_a(px,py)))<<'\n';
   if(t==1||t==2||t==16||t==64||t==256||t==1024||t==4096)capture(w,output/("response-"+std::to_string(t)));
  }
  const auto e_after=energy(w);const bool roots_equal=root_before==roots(w);
  std::cout<<"LOCAL_CLIPPING {\"width\":"<<width<<",\"height\":"<<height<<",\"ground\":"<<ground<<",\"seed_x\":"<<seed_x
   <<",\"clip_x\":"<<cx<<",\"clip_y\":"<<cy<<",\"configured_workers\":"<<cfg.worker_threads<<",\"precut_rest_from\":"<<first_rest
   <<",\"removed_cells\":1,\"removed_credit\":"<<unsigned(removed)<<",\"parent_credit_before\":"<<unsigned(parent_credit)
   <<",\"parent_credit_after\":"<<unsigned(mf::energy(w.stored_state_a(px,py)))<<",\"energy_before\":"<<e_before<<",\"energy_after\":"<<e_after
   <<",\"repaired_after_ticks\":"<<repaired<<",\"returned_to_rest_after_ticks\":"<<rest<<",\"response_visits\":"<<visits<<",\"response_moved\":"<<moved
   <<",\"max_response_active_blocks\":"<<max_blocks<<",\"root_structure_unchanged\":"<<(roots_equal?"true":"false")<<",\"content_hash\":\""<<std::hex<<w.content_hash()<<std::dec<<"\"}\n";
  require(repaired&&rest,"clip did not repair and return to rest");require(roots_equal,"clipping changed root structure");
  require(e_before>removed+e_after,"repair was not paid from finite credit");return 0;
 }catch(const std::exception& e){std::cerr<<"LOCAL_CLIPPING FAIL "<<e.what()<<'\n';return 1;}
}
