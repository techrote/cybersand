// Isolated native RaftFoam witness, not a production catalogue admission.
#include "cybersand/world.hpp"
#include <algorithm>
#include <array>
#include <chrono>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <queue>
#include <vector>
using namespace cybersand;
using M = Material;
constexpr int W=72,H=52;
struct Stats { int count=0, largest=0, above=0, near=0; double cy=0; };
struct Pocket{
  World world; int ox,oy;
  Pocket(bool wave, unsigned workers, int x, int y):world([&]{
      WorldConfig c; c.wave_flow.enabled=wave;
      c.worker_threads=workers; c.parallel_job_threshold=1; return c;}()), ox(x),oy(y){
      fill(-1,-1,W+2,1,M::Wall); fill(-1,H,W+2,1,M::Wall);
      fill(-1,0,1,H,M::Wall); fill(W,0,1,H,M::Wall);
  }
  void fill(int x,int y,int w,int h,M m){
      for(int j=y;j<y+h;++j)for(int i=x;i<x+w;++i)world.set(ox+i,oy+j,m);
  }
  void step(int n){while(n-->0)(void)world.tick();}
  auto m(int x,int y) const {return world.stored_material(ox+x,oy+y);}
  auto water() const{return world.water_quantity({ox,oy,W,H});}
  Stats stats(M target) const {
      Stats s; int sum=0; std::array<bool,W*H> seen{};
      for(int y=0;y<H;++y)for(int x=0;x<W;++x){
          if(m(x,y)!=target)continue;
          ++s.count;sum+=y;s.above+=y<17;s.near+=y>=17&&y<=27;
          if(seen[y*W+x])continue;
          std::queue<int> q; q.push(y*W+x);seen[y*W+x]=true;int n=0;
          while(!q.empty()){
              int i=q.front();q.pop();++n;int cx=i%W,cy=i/W;
              for(int dy=-1;dy<=1;++dy)for(int dx=-1;dx<=1;++dx){
                  int nx=cx+dx,ny=cy+dy;
                  if(!dx&&!dy)continue;
                  if(nx<0||nx>=W||ny<0||ny>=H||seen[ny*W+nx]||m(nx,ny)!=target)continue;
                  seen[ny*W+nx]=true;q.push(ny*W+nx);
              }
          }
          s.largest=std::max(s.largest,n);
      }
      if(s.count)s.cy=1.0*sum/s.count;
      return s;
  }
};
void out(const char* label,const Stats& s,auto water){
  std::printf("%s n=%d largest8=%d cy=%.2f above17=%d near17to27=%d water=%llu\n",
      label,s.count,s.largest,s.cy,s.above,s.near,static_cast<unsigned long long>(water));
}
void require(bool b,const char* s){if(!b){std::fprintf(stderr,"FAIL %s\n",s);std::exit(1);}}
void pool(M foam,bool wave,unsigned workers,int ox,int oy){
  Pocket p(wave,workers,ox,oy);p.fill(0,22,W,H-22,M::Water);
  p.fill(32,35,8,8,foam);const auto w=p.water();out("initial",p.stats(foam),w);
  for(int i=0;i<4;++i){
      p.step(40);const auto s=p.stats(foam);
      char label[128];std::snprintf(label,sizeof label,"%s wave=%d workers=%u shift=%d,%d tick=%d",foam==M::RaftFoam?"raft":"foam",wave,workers,ox,oy,(i+1)*40);
      out(label,s,p.water());
      require(p.water()==w,"Water conserved in closed pool");
      if(foam==M::RaftFoam){
          require(s.count==64,"raft population conserved before cool collapse");
          require(s.above==0,"raft does not fly away in the pool");
          if(i==3)require(s.largest>=60 && s.near>=60,"raft coalesces near the waterline");
      } else if(i==1) require(s.above==64,"ordinary Foam floats far above surface");
  }
  if(foam==M::RaftFoam){p.step(640);out("raft t800",p.stats(foam),p.water());require(p.stats(foam).count==0,"raft finite lifetime");require(p.water()==w,"no water manufactured by expiry");}
}
int dry(bool hot){
  Pocket p(false,1,0,0);p.fill(24,32,24,1,M::Wall);p.fill(30,28,8,4,M::RaftFoam);
  if(hot)p.fill(24,27,24,1,M::Lava);
  p.step(80);auto s=p.stats(M::RaftFoam);out(hot?"hot t80":"dry cool t80",s,p.water());
  return s.count;
}
void parallel_parity(){
  Pocket one(true,1,92,90),many(true,4,92,90);
  for(auto* p:{&one,&many}) {
      p->fill(0,22,W,H-22,M::Water);
      p->fill(32,35,8,8,M::RaftFoam); // crosses absolute chunk boundaries 128 on both axes
  }
  unsigned observed=0;
  for(int t=0;t<160;++t){
      (void)one.world.tick();
      const auto s=many.world.tick(); observed=std::max(observed,s.worker_threads_observed);
      if((t+1)%40!=0)continue;
      int diff=0;
      for(int y=-1;y<=H;++y)for(int x=-1;x<=W;++x){
          const auto ax=x+92,ay=y+90;
          diff += one.m(x,y)!=many.m(x,y) ||
              one.world.stored_state_a(ax,ay)!=many.world.stored_state_a(ax,ay) ||
              one.world.stored_state_b(ax,ay)!=many.world.stored_state_b(ax,ay);
      }
      std::printf("same-position worker parity tick=%d tuple_diffs=%d observed=%u\n",t+1,diff,observed);
      require(diff==0,"worker parity of authoritative material/A/B tuples");
  }
  require(observed>1,"actual multiple worker execution");
}
void cost_sample(M foam){
  // Approximate native per-turn cost, one dense dry pocket. Exclude setup,
  // reporting, and allocations outside tick; distributions diverge on purpose.
  std::array<double,5> ms{};
  for(auto& arm:ms){
      Pocket p(false,1,8,8);p.fill(4,20,64,28,foam);
      const auto start=std::chrono::steady_clock::now();p.step(80);
      arm=std::chrono::duration<double,std::milli>(std::chrono::steady_clock::now()-start).count()/80;
  }
  std::sort(ms.begin(),ms.end());
  std::printf("dense dry 1792 %s ms/tick min=%.4f median=%.4f max=%.4f\n",
      foam==M::Foam?"foam37":"raft",ms[0],ms[2],ms[4]);
}
int main(){
  static_assert(sizeof(M)==2);
  require(material_definition(M::Foam).density==6,"old Foam ID unchanged");
  require(!MaterialRules::is_hard_surface(M::RaftFoam),"not structural");
  for(bool wave:{false,true}) {
      pool(M::Foam,wave,1,8,8);
      pool(M::RaftFoam,wave,1,8,8);
  }
  pool(M::RaftFoam,true,4,60,61);
  const int cool=dry(false),hot=dry(true); require(cool==32&&hot<cool,"hot contact accelerates collapse");
  parallel_parity();cost_sample(M::Foam);cost_sample(M::RaftFoam);
  std::puts("native local witness completed");
}

