// M5 supplementary diagnostic: conservative finite-square sweeps and point impulses.
// No World authority, no admitted material or collision response from a candidate TOI.
#include <algorithm>
#include <array>
#include <cmath>
#include <iomanip>
#include <iostream>
#include <limits>
#include <string>
#include <vector>
namespace m5c {
struct V { double x{},y{}; V operator+(V b)const{return{x+b.x,y+b.y};} V operator-(V b)const{return{x-b.x,y-b.y};} V operator*(double s)const{return{x*s,y*s};} };
double dot(V a,V b){return a.x*b.x+a.y*b.y;} double cross(V a,V b){return a.x*b.y-a.y*b.x;} double norm(V a){return std::hypot(a.x,a.y);} V perp(V a){return{-a.y,a.x};} V rot(V a,double t){return{a.x*std::cos(t)-a.y*std::sin(t),a.x*std::sin(t)+a.y*std::cos(t)};}
struct Box { V offset,half; }; struct Motion {V p,v;double a{},w{};}; struct Posed {V p,h;double a;};
Posed pose(Box b,Motion m,double t){double a=m.a+t*m.w;return{m.p+m.v*t+rot(b.offset,a),b.half,a};}
double support(Posed b,V n){V u=rot({1,0},b.a);return std::abs(dot(n,u))*b.h.x+std::abs(dot(n,perp(u)))*b.h.y;}
// Maximum positive separating-axis gap is a lower bound on true Euclidean separation.
double gap(Posed a,Posed b){V u=rot({1,0},a.a),v=rot({1,0},b.a);double g=-1e100;for(V n:{u,perp(u),v,perp(v)})g=std::max(g,std::abs(dot(b.p-a.p,n))-support(a,n)-support(b,n));return g;}
double radius(Box b){return norm({std::abs(b.offset.x)+b.half.x,std::abs(b.offset.y)+b.half.y});}
// Relative COM segment against origin, expanded by each shape's entire rotation radius.
bool broad(Box a,Motion m,Box b,Motion n,double dt){V p=m.p-n.p,d=(m.v-n.v)*dt;double den=dot(d,d),t=den>0?std::clamp(-dot(p,d)/den,0.,1.):0.;return norm(p+d*t)<=radius(a)+radius(b)+1e-7;}
struct Hit {int state{};double t{};int tests{};}; // 0 certified clear, 1 candidate contact, 2 bounded refusal
Hit sweep(Box a,Motion m,Box b,Motion n,double dt){if(!broad(a,m,b,n,dt))return{0,dt,0};double speed=norm(m.v-n.v)+std::abs(m.w)*radius(a)+std::abs(n.w)*radius(b);double t=0;for(int i=1;i<=512;++i){double g=gap(pose(a,m,t),pose(b,n,t));if(g<=1e-7)return{1,t,i};if(speed==0||t==dt||g-1e-7>speed*(dt-t))return{0,dt,i};double next=std::min(dt,t+0.9*g/speed);if(next<=t)return{2,t,i};t=next;}return{2,t,512};}
Hit compound(const std::vector<Box>& a,Motion m,const std::vector<Box>& b,Motion n,double dt){Hit out{0,dt,0};for(auto x:a)for(auto y:b){auto q=sweep(x,m,y,n,dt);out.tests+=q.tests;if(q.state&&(out.state==0||q.t<out.t)){out.state=q.state;out.t=q.t;}}return out;}
// Analytic slab control for fixed axis-aligned boxes (independent of advancement).
double slab(Box a,Motion m,Box b,Motion n,double dt){V p=m.p+a.offset-n.p-b.offset,v=m.v-n.v,h=a.half+b.half;double lo=0,hi=dt;for(int i=0;i<2;i++){double x=i?p.y:p.x,s=i?v.y:v.x,r=i?h.y:h.x;if(s==0){if(std::abs(x)>r)return INFINITY;continue;}double l=(-r-x)/s,u=(r-x)/s;if(l>u)std::swap(l,u);lo=std::max(lo,l);hi=std::min(hi,u);}return lo<=hi?lo:INFINITY;}
// Dense independent time grid is a falsifier, NOT a complete continuous oracle.
double sampled(const std::vector<Box>& a,Motion m,const std::vector<Box>& b,Motion n,double dt){for(int k=0;k<=4096;k++){double t=dt*k/4096.;for(auto x:a)for(auto y:b)if(gap(pose(x,m,t),pose(y,n,t))<-1e-8)return t;}return INFINITY;}
std::vector<Box> shape(int s){std::vector<V> cells={{0,0}};if(s==1)cells={{0,0},{1,0},{2,0},{3,0}};if(s==2)cells={{0,0},{1,0},{0,1},{0,2}};V com{};for(auto p:cells)com=com+p;com=com*(1./cells.size());std::vector<Box> out;for(auto p:cells)out.push_back({p-com,{.5,.5}});return out;}
std::vector<Box> terrain(int k){if(k==0)return{{{0,0},{.5,2}}};if(k==1)return{{{0,0},{.5,.5}}};if(k==2)return{{{0,-1},{.5,1}},{{0,1},{.5,1}}};return{{{0,-1.5},{.5,1.5}},{{1,1.5},{1.5,.5}}};}
struct Rigid {V p,v;double w,m,I;};
double energy(Rigid a){return .5*(a.m*dot(a.v,a.v)+a.I*a.w*a.w);} double angular(Rigid a){return cross(a.p,a.v*a.m)+a.I*a.w;}
void impulse(Rigid& a,Rigid& b,V p,V n,double mu){V ra=p-a.p,rb=p-b.p;auto rel=[&](){return b.v+perp(rb)*b.w-a.v-perp(ra)*a.w;};auto denom=[&](V d){return 1/a.m+1/b.m+std::pow(cross(ra,d),2)/a.I+std::pow(cross(rb,d),2)/b.I;};auto apply=[&](V j){a.v=a.v-j*(1/a.m);b.v=b.v+j*(1/b.m);a.w-=cross(ra,j)/a.I;b.w+=cross(rb,j)/b.I;};double vn=dot(rel(),n);if(vn>=0)return;double j=-vn/denom(n);apply(n*j);V t=perp(n);apply(t*std::clamp(-dot(rel(),t)/denom(t),-mu*j,mu*j));}
}
int main(){using namespace m5c;std::cout<<std::setprecision(17)<<"case_id,kind,state,candidate_s,oracle_s,tests,disposition\n";int bad=0;auto emit=[&](std::string id,std::string kind,Hit h,double oracle,std::string status){std::cout<<id<<','<<kind<<','<<h.state<<','<<h.t<<','<<oracle<<','<<h.tests<<','<<status<<'\n';bad+=status=="FAIL";};Box a{{0,0},{.5,.5}};Motion still{};int id=0;
for(int k=0;k<4;k++)for(double y:{-3.,-1.5,0.,1.5,3.})for(double speed:{20.,100.,600.})for(int dir:{-1,1}){Motion m{{-5.*dir,y},{speed*dir,0}};auto bs=terrain(k);double t=INFINITY;for(auto b:bs)t=std::min(t,slab(a,m,b,still,.5));auto h=compound({a},m,bs,still,.5);bool ok=std::isfinite(t)?h.state!=0&&h.t<=t+1e-5&&h.t>=t-1e-5:h.state==0;emit("M5-supp-translation-"+std::to_string(++id),"translation",h,t,ok?"PASS":"FAIL");}
id=0;for(int s=0;s<3;s++)for(int k=0;k<4;k++)for(double w:{-35.,-5.,5.,35.})for(double y:{-3.,0.,3.}){Motion m{{-5,y},{30,0},.25,w};auto as=shape(s),bs=terrain(k);auto h=compound(as,m,bs,still,.35);double t=sampled(as,m,bs,still,.35);bool fail=std::isfinite(t)&&(h.state==0||h.t>t+1e-7);emit("M5-supp-rotation-"+std::to_string(++id),"rotation",h,t,fail?"FAIL":(h.state==0?"PASS":"INCONCLUSIVE"));}
std::vector<Box> l={{{0,0},{.5,.5}},{{1,0},{.5,.5}},{{0,1},{.5,.5}}};Box small{{0,0},{.2,.2}};Motion hole{{1,1},{}};auto exact=compound(l,still,{small},hole,.5);emit("M5-supp-hole-exact","control",exact,INFINITY,exact.state==0?"PASS":"FAIL");auto proxy=compound({{{.5,.5},{1,1}}},still,{small},hole,.5);emit("M5-supp-hole-proxy","control",proxy,0,proxy.state==1?"PASS":"FAIL");Motion tangent{{-5,1},{20,0}};auto tang=compound({a},tangent,{a},still,.5);emit("M5-supp-tangent","control",tang,.2,tang.state!=0?"INCONCLUSIVE":"FAIL");Motion left{{-5,0},{30,0}},right{{5,0},{-30,0}};auto relative=compound({a},left,{a},right,.5);emit("M5-supp-relative","control",relative,.15,relative.state==1&&std::abs(relative.t-.15)<1e-5?"PASS":"FAIL");
id=0;for(double m:{1.,4.,16.})for(double off:{0.,.3})for(double vy:{-3.,3.})for(double mu:{0.,.78}){Rigid x{{-1,0},{8,vy},.2,m,m/2},y{{1,0},{-2,-vy},-.1,2,1};V p{0,off};auto momentum=x.v*x.m+y.v*y.m;double L=angular(x)+angular(y),E=energy(x)+energy(y);impulse(x,y,p,{1,0},mu);double dp=norm(x.v*x.m+y.v*y.m-momentum),dl=std::abs(angular(x)+angular(y)-L),de=energy(x)+energy(y)-E;bool ok=dp<1e-10&&dl<1e-10&&de<1e-10;std::cout<<"M5-supp-impulse-"<<++id<<",impulse,"<<0<<','<<dp<<','<<dl<<','<<de<<','<<(ok?"PASS":"FAIL")<<'\n';bad+=!ok;}
return bad?1:0;}
