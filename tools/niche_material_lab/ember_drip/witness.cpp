#include "cybersand/world.hpp"
#include <cstdio>
#include <cstdlib>
#include <algorithm>
using namespace cybersand;
using M=Material;
void req(bool p,const char* what){if(!p){std::fprintf(stderr,"FAIL %s\n",what);std::exit(1);}}
World make(unsigned workers){WorldConfig wc;wc.chunk_size=32;wc.activity_block_size=16;wc.scheduling_core_size=32;wc.backend=SimulationBackend::PhasedInPlace;wc.worker_threads=workers;wc.parallel_job_threshold=1;wc.maximum_chunk_count=128;wc.wave_flow.enabled=false;return World(wc);}
void setup(World& w){
 w.reserve_region({0,0,224,224});w.set_simulation_region(RectI64{0,0,224,224});
 for(int j=0;j<6;++j)for(int i=0;i<6;++i){
 int x=16+32*i,y=19+32*j;
 for(int dy=-12;dy<=6;++dy)for(int dx:{-1,1}) w.set(x+dx,y+dy,M::Wall);
 w.set(x,y+6,M::Wall); w.set(x,y-12,M::Wall);
 if(i==0||i==1||i==2||i==3||i==4)w.set(x,y+3,M::Wood);
 else w.set(x,y+3,M::Wall);
 if(i==2)w.set(x,y+1,M::Water);
 if(i==3)w.set(x,y+1,M::Brine);
 w.set(x,y-8,i==1?M::Fire:M::EmberDrip);
 }
}
void local_controls(){
 for(M wet : {M::Water, M::Brine}){
  World w=make(1);w.reserve_region({0,0,64,64});w.set_simulation_region(RectI64{0,0,64,64});
  for(int dy=-1;dy<=2;++dy)for(int dx=-1;dx<=2;++dx)w.set(16+dx,16+dy,M::Wall);
  w.set(16,16,M::EmberDrip);w.set(17,16,wet);w.set(16,17,M::Wood);
  (void)w.tick();
  req(w.stored_material(16,16)==M::Ash,"adjacent wet contact immediately turns to Ash");
  req(w.stored_material(17,16)==wet,"quench does not consume water/brine");
  req(w.stored_state_b(16,17)==0,"wet contact wins over dry fuel ignition");
  std::printf("isolated quench wet=%u ash=1 liquid_preserved=1 burn=0\n",(unsigned)wet);
 }
 World w=make(1);w.reserve_region({0,0,64,64});w.set_simulation_region(RectI64{0,0,64,64});
 for(int dy=-1;dy<=1;++dy)for(int dx=-1;dx<=1;++dx)w.set(16+dx,16+dy,M::Wall);
 w.set(16,16,M::EmberDrip);
 for(int t=1;t<=96;++t){(void)w.tick(); if(t<96){req(w.stored_material(16,16)==M::EmberDrip,"blocked cell remains active");req(w.stored_state_a(16,16)==96-t,"exact finite countdown");} }
 req(w.stored_material(16,16)==M::Ash,"blocked cell expires to Ash exactly at 96");
 std::printf("blocked expiry t96=Ash\n");
}
int main(){local_controls();World one=make(1),many=make(4);setup(one);setup(many);unsigned workers=0, lit[6]={}; int first[6]={}; 
 for(int t=1;t<=120;++t){(void)one.tick();auto r=many.tick();workers=std::max(workers,r.worker_threads_observed);
  for(int i=0;i<6;++i){int x=16+32*i,y=19; if(many.stored_material(x,y+3)==M::Wood&&many.stored_state_b(x,y+3)>0){++lit[i];if(!first[i])first[i]=t;}}
  if(t==1||t==10||t==30||t==120){unsigned diffs=0;for(int y=0;y<224;++y)for(int x=0;x<224;++x)diffs+=one.stored_material(x,y)!=many.stored_material(x,y)||one.stored_state_a(x,y)!=many.stored_state_a(x,y)||one.stored_state_b(x,y)!=many.stored_state_b(x,y);
   req(!diffs,"phased worker tuple parity");std::printf("t=%d diffs=%u workers=%u\n",t,diffs,workers);
   if(t==1){req(many.stored_material(16,12)==M::EmberDrip,"drip down one cell");req(many.stored_state_a(16,12)==95,"age carried in move");}
  }
 }
 for(int i=0;i<6;++i)std::printf("column=%d first_lit=%d burning_sample_ticks=%u\n",i,first[i],lit[i]);
 req(first[0]>1,"dry landing ignition");req(!first[1],"rising Fire upper source cannot light lower separated fuel");req(!first[2]&&!first[3],"water and brine quench");req(first[4]>1,"second dry control");
 auto n=many.quantity_ledger().material_cells[static_cast<unsigned>(M::EmberDrip)];std::printf("remaining drips=%llu\n",(unsigned long long)n);req(!n,"finite drips disappear despite blocked landing");}
