#include "lab.hpp"
#include <array>
#include <chrono>
#include <cstdlib>
#include <iostream>
#include <string_view>
using namespace m5_debris;
struct Grid {
    int w,h; std::vector<Cell> cells; std::vector<std::uint8_t> masks;
    Grid(int x,int y):w(x),h(y),cells(std::size_t(x)*y),masks(cells.size()){}
    std::size_t ix(Pos p)const{return std::size_t(p.y)*w+p.x;}
    Cell read(Pos p)const{return cells[ix(p)];}
    bool protected_at(Pos p)const{return masks[ix(p)]!=0;}
    bool take(Pos p,Cell c){if(protected_at(p)||read(p)!=c)return false;cells[ix(p)]={};return true;}
    bool put(Pos p,Cell c){if(protected_at(p)||read(p).material)return false;cells[ix(p)]=c;return true;}
    bool relocate(Pos a,Pos b,Cell c){if(protected_at(a)||read(a)!=c||!put(b,c))return false;cells[ix(a)]={};return true;}
};
static void require(bool x){if(!x)throw std::runtime_error("check failed");}
static Cell cell(int m){Cell c;c.material=std::uint8_t(m);return c;}
static std::array<std::uint64_t,256> inventory(const Grid& g,const Lab<Grid>& l,Mode m){
    std::array<std::uint64_t,256> a{};for(auto c:g.cells)if(c.material)++a[c.material];
    if(m==Mode::ballistic)for(auto p:l.pieces())++a[p.cell.material];
    return a;
}
static void closure(const Lab<Grid>& l){
    auto t=l.ledger();std::int64_t px=0,py=0;
    for(auto p:l.pieces()){px+=std::int64_t(mass(p.cell))*p.v.x;py+=std::int64_t(mass(p.cell))*p.v.y;}
    require(t.admitted==t.retired+l.pieces().size());require(px==t.launch_px+t.clamp_px+t.contact_px);require(py==t.launch_py+t.gravity_py+t.clamp_py+t.contact_py);
}
static void controls(){
    unsigned cases=0;
    for(auto m:{Mode::lattice,Mode::ballistic})for(auto seg:{1U,2U,4U,8U,16U})for(int mat:{7,43,62}){
        Grid g(32,32);for(int x=0;x<32;++x)g.cells[g.ix({x,24})]=cell(1);
        for(int y=0;y<24;++y)g.cells[g.ix({12,y})]=cell(1);
        g.cells[g.ix({3,3})]=cell(mat);g.cells[g.ix({4,3})]=cell(mat);
        Lab l(g,m,32,32,1);auto initial=inventory(g,l,m);
        require(l.admit({3,3},{2048,0})==Admission::accepted);
        require(l.admit({4,3},{0,0})==Admission::capacity);
        for(int k=0;k<120;++k){require(l.advance(seg));require(inventory(g,l,m)==initial);closure(l);for(auto p:l.pieces())require(cell_of(p.q).x<12);}
        require(l.pieces().empty());require(l.ledger().contacts==1);
        require(l.admit({4,3},{0,0})==Admission::accepted);
        for(int k=0;k<120;++k){require(l.advance(seg));closure(l);}
        require(inventory(g,l,m)==initial);require(l.pieces().empty());++cases;
    }
    // Protected current position on the ballistic path: retain until clear.
    {Grid g(8,8);g.cells[g.ix({2,2})]=cell(43);Lab l(g,Mode::ballistic,8,8,1);auto initial=inventory(g,l,Mode::ballistic);
     require(l.admit({2,2},{0,0})==Admission::accepted);g.masks[g.ix({2,2})]=1;
     require(l.advance());require(l.pieces().size()==1&&l.pieces()[0].parked);require(l.ledger().deferrals==1);closure(l);
     g.masks[g.ix({2,2})]=0;require(l.advance());require(l.pieces().empty());require(inventory(g,l,Mode::ballistic)==initial);closure(l);++cases;}
    {Grid g(8,8);g.cells[g.ix({2,2})]=cell(43);Lab l(g,Mode::lattice,8,8,2);
     require(l.admit({2,2},{0,0})==Admission::accepted);require(l.admit({2,2},{0,0})==Admission::occupied);
     g.cells[g.ix({2,2})].b=1;require(!l.advance()&&l.held());require(g.read({2,2}).b==1);++cases;}
    {auto r=sweep(centre({1,1}),centre({3,3}),[](Pos p){return p==Pos{2,1};});require(r.blocked&&r.last==Pos{1,1});++cases;}
    // Signed sweeps, exact boundary crossing, hot/stateful refusal and COM field.
    {auto r=sweep(centre({3,3}),{0,centre({3,3}).y},[](Pos p){return p==Pos{1,3};});require(r.blocked&&r.last==Pos{2,3});++cases;}
    {auto r=sweep(centre({3,3}),{-1,centre({3,3}).y},[](Pos p){return p.x<0;});require(r.blocked&&r.last==Pos{0,3});++cases;}
    {Grid g(8,8);g.cells[g.ix({2,2})]=cell(7);g.cells[g.ix({2,2})].temperature=900;Lab l(g,Mode::ballistic,8,8,1);require(l.admit({2,2},{})==Admission::unsupported);require(g.read({2,2}).temperature==900);++cases;}
    {Velocity left{},right{};require(inherited_velocity(1,2,2,2,60,0,60,left));require(inherited_velocity(3,2,2,2,60,0,60,right));require(left.x==Q&&right.x==Q&&left.y==-Q&&right.y==Q);require(!inherited_velocity(100,100,0,0,0,0,60,left));++cases;}
    std::cout<<"{\"case\":\"functional-controls\",\"host\":\"isolated-grid\",\"cases\":"<<cases<<",\"status\":\"PASS\"}\n";
}
static void campaign(){
    using clock=std::chrono::steady_clock;
    for(auto m:{Mode::lattice,Mode::ballistic})for(int n:{16,64,256,1024,4096,16384,65536}){
        Grid g(1024,1024);Lab l(g,m,1024,1024,n);
        for(int i=0;i<n;++i){Pos p{2+3*(i%340),2+3*(i/340)};g.cells[g.ix(p)]=cell(i%3==0?7:i%3==1?43:62);}
        auto initial=inventory(g,l,m);
        for(int i=0;i<n;++i)require(l.admit({2+3*(i%340),2+3*(i/340)},{0,0})==Admission::accepted);
        std::vector<double> ms;ms.reserve(30);std::size_t min_live=n;
        for(int i=0;i<30;++i){auto a=clock::now();require(l.advance());auto b=clock::now();ms.push_back(std::chrono::duration<double,std::milli>(b-a).count());min_live=std::min(min_live,l.pieces().size());}
        closure(l);require(inventory(g,l,m)==initial);std::sort(ms.begin(),ms.end());require(min_live==std::size_t(n));
        double total=0;for(auto t:ms)total+=t;
        std::cout<<"{\"case\":\"flight-"<<(m==Mode::lattice?"lattice":"ballistic")<<"-"<<n<<"\",\"host\":\"isolated-grid\",\"intervals\":30,\"admitted\":"<<n<<",\"min_live\":"<<min_live<<",\"updates\":"<<l.ledger().updates<<",\"queries\":"<<l.ledger().queries<<",\"p50_ms\":"<<ms[14]<<",\"p95_ms\":"<<ms[28]<<",\"p99_ms\":"<<ms[29]<<",\"worst_ms\":"<<ms.back()<<",\"intervals_per_sec\":"<<30000/total<<",\"lab_bytes\":"<<l.bytes()<<",\"status\":\"PASS\"}\n";
    }
}
int main(int argc,char** argv){controls();if(argc>1&&std::string_view(argv[1])=="bench")campaign();}
