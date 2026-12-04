// ObjectShard M5 narrow experimental static-plane sweep. No production ownership.
#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>
#include <iomanip>
#include <iostream>
#include <limits>
#include <stdexcept>
#include <vector>

namespace plane {
constexpr double pi=3.1415926535897932384626433832795;
constexpr double no_hit=std::numeric_limits<double>::infinity();
struct V {double x{},y{}; V operator+(V b)const{return{x+b.x,y+b.y};} V operator-(V b)const{return{x-b.x,y-b.y};} V operator*(double s)const{return{x*s,y*s};}};
double cross(V a,V b){return a.x*b.y-a.y*b.x;}
V rotate(V v,double a){return{v.x*std::cos(a)-v.y*std::sin(a),v.x*std::sin(a)+v.y*std::cos(a)};}
struct Cell {int x,y,material,state_a{71},state_b{},temperature{200};};
struct Geometry {std::vector<Cell> payload;std::vector<V> corners,hull,box;V com;double mass{},inertia{};};
struct State {V p,v;double angle{},omega{};};
uint64_t digest(const std::vector<Cell>& cells){uint64_t h=14695981039346656037ULL;for(auto c:cells)for(int n:{c.x,c.y,c.material,c.state_a,c.state_b,c.temperature}){uint32_t v=uint32_t(n);for(int k=0;k<4;++k){h^=(v>>(k*8))&255;h*=1099511628211ULL;}}return h;}
std::vector<V> hull(std::vector<V> a){
    std::sort(a.begin(),a.end(),[](V x,V y){return x.x<y.x||(x.x==y.x&&x.y<y.y);});
    a.erase(std::unique(a.begin(),a.end(),[](V x,V y){return x.x==y.x&&x.y==y.y;}),a.end());
    std::vector<V> h;
    for(auto p:a){while(h.size()>=2&&cross(h.back()-h[h.size()-2],p-h.back())<=0)h.pop_back();h.push_back(p);}
    auto low=h.size();
    for(size_t i=a.size()-1;i-->0;){auto p=a[i];while(h.size()>low&&cross(h.back()-h[h.size()-2],p-h.back())<=0)h.pop_back();h.push_back(p);}
    h.pop_back();return h;
}
Geometry geometry(int n,int kind,int material){
    Geometry g;int w=int(std::ceil(std::sqrt(n)));g.mass=n;
    for(int i=0;i<n;++i){int x=i%w,y=i/w;if(kind==1){x=i;y=0;}if(kind==2){x=i<w?i:0;y=i<w?0:i-w+1;}g.payload.push_back({x,y,material});g.com=g.com+V{x+.5,y+.5};}
    g.com=g.com*(1./n);V lo{1e9,1e9},hi{-1e9,-1e9};
    for(auto c:g.payload){V r=V{c.x+.5,c.y+.5}-g.com;g.inertia+=r.x*r.x+r.y*r.y+1./6;for(int y=0;y<=1;++y)for(int x=0;x<=1;++x){V p=V{double(c.x+x),double(c.y+y)}-g.com;g.corners.push_back(p);lo={std::min(lo.x,p.x),std::min(lo.y,p.y)};hi={std::max(hi.x,p.x),std::max(hi.y,p.y)};}}
    g.hull=hull(g.corners);g.box={{lo.x,lo.y},{lo.x,hi.y},{hi.x,lo.y},{hi.x,hi.y}};return g;
}
State flight(State s,double t){s.p=s.p+s.v*t;s.angle+=s.omega*t;return s;}
double x_at(const State& s,V r,double t){return s.p.x+s.v.x*t+rotate(r,s.angle+s.omega*t).x;}
double support(const State& s,const std::vector<V>& corners){double x=-no_hit;for(auto r:corners)x=std::max(x,x_at(s,r,0));return x;}
// Split the analytic trajectory at derivative zeros. Every open piece is monotone.
std::vector<double> partitions(const State& s,V r,double dt){
    std::vector<double> t{0,dt};double rw=std::hypot(r.x,r.y)*s.omega;
    if(std::abs(rw)<1e-15)return t;
    double q=s.v.x/rw;if(std::abs(q)>1)return t;
    double a=s.angle+std::atan2(r.y,r.x),b=a+s.omega*dt;
    for(double z:{std::asin(q),pi-std::asin(q)}){
        int k0=int(std::ceil((std::min(a,b)-z)/(2*pi))),k1=int(std::floor((std::max(a,b)-z)/(2*pi)));
        for(int k=k0;k<=k1;++k){double u=(z+2*pi*k-a)/s.omega;if(u>0&&u<dt)t.push_back(u);}
    }
    std::sort(t.begin(),t.end());return t;
}
double first_cross(const State& s,V r,double dt){
    auto t=partitions(s,r,dt);
    for(size_t i=1;i<t.size();++i){double l=t[i-1],h=t[i],f0=x_at(s,r,l),f1=x_at(s,r,h);
        if(f0>=0&&f1>f0)return l;
        if(f0<0&&f1>=0){for(int j=0;j<55;++j){double m=(l+h)*.5;if(x_at(s,r,m)>=0)h=m;else l=m;}return h;}
    }
    return no_hit;
}
double energy(const State& s,const Geometry& g){return .5*(g.mass*(s.v.x*s.v.x+s.v.y*s.v.y)+g.inertia*s.omega*s.omega);}
struct Receipt {int events{},completed{},max_events{};double sampled_intrusion{},correction{},energy_gain{};bool refused{};};
// Independent finite-sampling oracle on actual occupied corners, not the support proxy.
void sample_leg(const State& s,const Geometry& g,double duration,Receipt& out){
    for(int i=0;i<=32;++i){double t=duration*i/32.;State p=flight(s,t);out.sampled_intrusion=std::max(out.sampled_intrusion,support(p,g.corners));}
}
bool segment(State& state,const Geometry& g,const std::vector<V>& collision,double dt,Receipt& out){
    double remaining=dt;int events=0;
    while(remaining>1e-14){
        if(std::abs(state.omega*remaining)>8*pi||std::abs(state.angle)>1e6||!std::isfinite(energy(state,g))||support(state,collision)>1e-7)return false;
        double hit=no_hit;V vertex{};
        for(auto r:collision){double t=first_cross(state,r,remaining);if(t<hit){hit=t;vertex=r;}}
        if(!std::isfinite(hit)){sample_leg(state,g,remaining,out);state=flight(state,remaining);return true;}
        if(++events>64)return false;
        sample_leg(state,g,hit,out);state=flight(state,hit);remaining-=hit;
        V r=rotate(vertex,state.angle);double vn=state.v.x-state.omega*r.y;
        if(vn<=1e-9)return false; // tangent or ill-conditioned impact: explicit refusal
        double old=energy(state,g),j=1.15*vn/(1/g.mass+r.y*r.y/g.inertia);
        state.v.x-=j/g.mass;state.omega+=r.y*j/g.inertia;
        double jt=std::clamp(-(state.v.y+state.omega*r.x)/(1/g.mass+r.x*r.x/g.inertia),-.35*j,.35*j);
        state.v.y+=jt/g.mass;state.omega+=r.x*jt/g.inertia;
        out.energy_gain=std::max(out.energy_gain,(energy(state,g)-old)/std::max(1.,old));
        // A documented numerical separation of 1e-9 cell; not a motion clamp.
        double correction=std::max(0.,support(state,collision))+1e-9;
        state.p.x-=correction;out.correction+=correction;++out.events;out.max_events=std::max(out.max_events,events);
    }
    return true;
}
void require(bool ok,const char* what){if(!ok)throw std::runtime_error(what);}
void controls(){
    State s{{-3,0},{10,0},0,0};require(std::abs(first_cross(s,{.5,0},1)-.25)<1e-10,"translation");
    s={{-.5,0},{0,0},-pi,1};require(std::abs(first_cross(s,{1,0},2*pi)-2*pi/3)<1e-10,"between-endpoints rotation");
    s={{-3,0},{-1,0},0,0};require(!std::isfinite(first_cross(s,{.5,0},1)),"receding negative");
    s={{-.75,0},{0,0},0,1};require(std::abs(first_cross(s,{0,-1},2)-std::asin(.75))<1e-10,"rotating point");
    for(int n:{1,2,4,8,16,17,32,64})for(int kind:{0,1,2}){auto g=geometry(n,kind,7);for(int i=0;i<128;++i){State p{{},{},2*pi*i/128,0};require(std::abs(support(p,g.corners)-support(p,g.hull))<1e-10,"hull support");}}
    std::cerr<<"four analytic root controls and 3072 hull-support controls PASS\n";
}
void specimen(int n,int kind,int material,int segments,bool proxy){
    auto g=geometry(n,kind,material);auto before=digest(g.payload);auto& collision=proxy?g.box:g.hull;
    State state{{-3.-(n>1?n:0),5},{300,0},.2,1};require(support(state,collision)<0,"initial plane separation");
    Receipt out;double e0=energy(state,g);
    for(int tick=0;tick<30;++tick){State checkpoint=state;bool ok=true;for(int i=0;i<segments;++i)if(!segment(state,g,collision,1./60/segments,out)){ok=false;break;}if(!ok){state=checkpoint;out.refused=true;break;}++out.completed;}
    bool custody=digest(g.payload)==before;
    bool pass=!out.refused&&out.completed==30&&out.sampled_intrusion<=.25&&custody&&out.energy_gain<=1e-9&&out.correction<=1e-5;
    std::cout<<"plane_sweep,"<<proxy<<','<<segments<<','<<material<<','<<n<<','<<kind<<','<<g.hull.size()<<','<<collision.size()<<','<<out.completed<<','<<out.events<<','<<out.max_events<<','<<out.sampled_intrusion<<','<<out.correction<<','<<out.energy_gain<<','<<out.refused<<','<<custody<<','<<state.p.x<<','<<state.angle<<','<<energy(state,g)/e0<<','<<(pass?"PASS":"FAIL")<<'\n';
}
}
int main(){try{plane::controls();std::cout<<std::setprecision(12)<<"# plane_sweep,proxy,segments,material,cells,geometry,hull_vertices,collision_vertices,completed,events,max_events_per_segment,max_sampled_intrusion,correction,relative_positive_energy_gain,refused,custody,final_x,final_angle,energy_ratio,disposition\n";for(bool proxy:{false,true})for(int segments:{1,2,4,8,16})for(int material:{7,43,62})for(int n:{1,2,4,8,16,17,32,64})for(int kind:{0,1,2})plane::specimen(n,kind,material,segments,proxy);return 0;}catch(const std::exception& e){std::cerr<<e.what()<<'\n';return 1;}}
