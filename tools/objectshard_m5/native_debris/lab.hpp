#pragma once
#include "rational_motion.hpp"
#include <algorithm>
#include <cstdint>
#include <cmath>
#include <limits>
#include <stdexcept>
#include <vector>

namespace m5_debris {
// Lab units: q256 cells, one interval = 1/60 s. Whole-cell mass is a
// density proxy, not a calibrated mass/energy scale. Epoch is host-owned.
constexpr int Q=256, speed_cap=2048, gravity=9;
struct Cell {
    std::uint16_t a=0; std::int16_t temperature=200;
    std::uint16_t material=0; std::uint8_t b=0;
    friend bool operator==(const Cell&,const Cell&)=default;
};
inline int mass(Cell c) noexcept {
    return c.material==7 ? 720 : c.material==43 ? 1900 : c.material==62 ? 7850 : 0;
}
inline bool admissible(Cell c) noexcept {return mass(c)>0 && c.a==0 && c.b==0 && c.temperature==200;}
struct Pos {int x=0,y=0; friend bool operator==(Pos,Pos)=default;};
struct Velocity {int x=0,y=0;};
// COM and positions in cells; velocity in cells/s, omega in radians/s.
// Quantization is explicit; reject out-of-envelope input instead of clipping.
inline bool inherited_velocity(double x,double y,double cx,double cy,double vx,double vy,double omega,Velocity& out){
    const double qx=(vx-omega*(y-cy))*Q/60.0,qy=(vy+omega*(x-cx))*Q/60.0;
    if(!std::isfinite(qx)||!std::isfinite(qy)||std::abs(qx)>speed_cap||std::abs(qy)>speed_cap)return false;
    out={int(std::lround(qx)),int(std::lround(qy))};return true;
}
struct Piece {std::uint64_t id=0; Cell cell{}; Pos q{}; Velocity v{}; bool parked=false; RationalMotionResidual residual{};
    // Optional settlement sleep state (optional M5 mode; inert otherwise).
    Pos rest_cell{-1,-1}; std::uint64_t sleep_sig=0; std::uint16_t quiet=0; std::uint16_t support_mask=0; bool asleep=false;
    // Optional sleep load: owner mask terminating this sleeper's support column (0 = unresolved).
    std::uint16_t terminal_mask=0;};
enum class Mode {lattice,ballistic};
enum class Admission {accepted,capacity,invalid,occupied,unsupported,held};
struct Ledger {
    std::uint64_t admitted=0,retired=0,queries=0,contacts=0,relocations=0,deferrals=0,updates=0;
    std::int64_t launch_px=0,launch_py=0,gravity_py=0,clamp_px=0,clamp_py=0,contact_px=0,contact_py=0;
};
inline Pos cell_of(Pos q) noexcept {return {q.x/Q,q.y/Q};} // admitted positions nonnegative
inline Pos centre(Pos p) noexcept {return {p.x*Q+Q/2,p.y*Q+Q/2};}
struct Hit {Pos last; bool blocked;};
// Integer supercover: visit both side cells on exact corner crossing.
// Swept point centres, not swept square volumes. Target coordinates may
// leave finite domain; host blocked() must refuse outside before indexing.
template<class Blocked> Hit sweep(Pos start,Pos end,Blocked blocked) {
    Pos p=cell_of(start); const int dx=end.x-start.x,dy=end.y-start.y;
    const int ax=dx<0?-dx:dx,ay=dy<0?-dy:dy;
    const int sx=dx<0?-1:1,sy=dy<0?-1:1;
    int nx=sx>0?(p.x+1)*Q-start.x:start.x-p.x*Q;
    int ny=sy>0?(p.y+1)*Q-start.y:start.y-p.y*Q;
    for (;;) {
        const bool hx=ax && (sx>0?nx<=ax:nx<ax),hy=ay && (sy>0?ny<=ay:ny<ay);
        if(!hx&&!hy) return {p,false};
        const auto tx=std::int64_t(nx)*ay,ty=std::int64_t(ny)*ax;
        const bool x=hx&&(!hy||tx<=ty),y=hy&&(!hx||ty<=tx);
        if(x&&blocked({p.x+sx,p.y})) return {p,true};
        if(y&&blocked({p.x,p.y+sy})) return {p,true};
        Pos next{p.x+(x?sx:0),p.y+(y?sy:0)};
        if(x&&y&&blocked(next)) return {p,true};
        p=next; if(x)nx+=Q; if(y)ny+=Q;
    }
}
// Serialized, finite, noncopyable laboratory owner. Host supplies inside,
// read, protected_at, relocate, take, put. take/put must be atomic/no-throw
// exact transfers on success; unsupported hosts refuse. Host and Lab must
// share a lifetime. Never destroy a live ballistic Lab and reuse its host.
template<class Host> class Lab {
    Host& h_; Mode mode_; int w_,hgt_; std::size_t cap_;
    std::vector<Piece> pieces_; std::vector<std::uint8_t> claimed_;
    Ledger ledger_{}; bool held_=false; std::uint64_t last_=0;
    bool inside(Pos p)const noexcept{return p.x>=0&&p.y>=0&&p.x<w_&&p.y<hgt_;}
    std::size_t ix(Pos p)const noexcept{return std::size_t(p.y)*w_+p.x;}
    bool blocked(Pos p){++ledger_.queries;return !inside(p)||h_.protected_at(p)||h_.read(p).material!=0;}
public:
    Lab(Host& h,Mode m,int w,int height,std::size_t capacity):h_(h),mode_(m),w_(w),hgt_(height),cap_(capacity){
        if(w<1||height<1||w>4096||height>4096||capacity>65536)throw std::invalid_argument("lab envelope");
        pieces_.reserve(cap_); if(m==Mode::lattice)claimed_.resize(std::size_t(w)*height);
    }
    Lab(const Lab&)=delete; Lab& operator=(const Lab&)=delete;
    const auto& pieces()const noexcept{return pieces_;} const Ledger& ledger()const noexcept{return ledger_;}
    bool held()const noexcept{return held_;}
    std::size_t bytes()const noexcept{return pieces_.capacity()*sizeof(Piece)+claimed_.capacity();}
    Admission admit(Pos p,Velocity v){
        if(held_)return Admission::held;
        if(pieces_.size()==cap_||ledger_.admitted>=1'000'000'000ULL)return Admission::capacity;
        if(!inside(p)||v.x < -speed_cap||v.x>speed_cap||v.y < -speed_cap||v.y>speed_cap||last_==std::numeric_limits<std::uint64_t>::max())return Admission::invalid;
        if(h_.protected_at(p)||(mode_==Mode::lattice&&claimed_[ix(p)]))return Admission::occupied;
        Cell c=h_.read(p); if(!admissible(c))return Admission::unsupported;
        if(mode_==Mode::ballistic&&!h_.take(p,c))return Admission::occupied;
        if(mode_==Mode::lattice)claimed_[ix(p)]=1;
        pieces_.push_back({++last_,c,centre(p),v,false}); // reserved, no allocation
        ++ledger_.admitted;ledger_.launch_px+=std::int64_t(mass(c))*v.x;ledger_.launch_py+=std::int64_t(mass(c))*v.y;
        return Admission::accepted;
    }
    // Gravity once per interval; integer target split across segments. All
    // contacts perfectly inelastic. Ballistic peers do not collide in flight.
    // Lattice cells remain visible to native matter, with no duplicate inventory.
    bool advance(unsigned segments=1){
        if(held_||!(segments==1||segments==2||segments==4||segments==8||segments==16))return false;
        if(ledger_.updates+pieces_.size()>1'000'000'000ULL){held_=true;return false;}
        // Preflight the entire lattice roster: no stale/masked payload moves.
        if(mode_==Mode::lattice)for(const auto& p:pieces_){auto c=cell_of(p.q);if(h_.protected_at(c)||h_.read(c)!=p.cell){held_=true;return false;}}
        std::size_t out=0;
        for(std::size_t i=0;i<pieces_.size();++i){
            auto p=pieces_[i]; const auto m=std::int64_t(mass(p.cell)); ++ledger_.updates;
            bool retire=false;
            if(!p.parked){
                const int before=p.v.y+gravity;
                p.v.y=std::min(before,speed_cap);
                const Pos origin=p.q; const Pos source=cell_of(p.q); Pos dest=source; bool hit=false;
                if(mode_==Mode::ballistic&&blocked(source))hit=true;
                for(unsigned s=1;s<=segments&&!hit;++s){
                    Pos target{origin.x+p.v.x*int(s)/int(segments),origin.y+p.v.y*int(s)/int(segments)};
                    auto r=sweep(p.q,target,[&](Pos c){return mode_==Mode::lattice&&c==source?false:blocked(c);});
                    dest=r.last; hit=r.blocked; p.q=hit?centre(dest):target;
                }
                if(mode_==Mode::lattice&&dest!=source){
                    if(!h_.relocate(source,dest,p.cell)){ // retain current and remaining roster; quarantine
                        held_=true; pieces_[out++]=pieces_[i];
                        for(++i;i<pieces_.size();++i)pieces_[out++]=pieces_[i];
                        pieces_.resize(out); return false;
                    }
                    claimed_[ix(source)]=0;claimed_[ix(dest)]=1;++ledger_.relocations;
                }
                ledger_.gravity_py+=m*gravity;ledger_.clamp_py+=m*(p.v.y-before);
                if(hit){++ledger_.contacts;ledger_.contact_px-=m*p.v.x;ledger_.contact_py-=m*p.v.y;p.v={};p.parked=true;}
            }
            if(p.parked){
                auto c=cell_of(p.q);
                if(mode_==Mode::lattice){claimed_[ix(c)]=0;retire=true;}
                else if(!blocked(c)&&h_.put(c,p.cell))retire=true;
                else ++ledger_.deferrals;
            }
            if(retire)++ledger_.retired;else pieces_[out++]=p;
        }
        pieces_.resize(out);return true;
    }
};
} // namespace m5_debris
