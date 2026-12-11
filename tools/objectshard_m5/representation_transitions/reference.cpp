// Experimental single-threaded specification model; not a production owner.
#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>
#include <cstdlib>
#include <iostream>
#include <limits>
#include <map>
#include <set>
#include <vector>
using U = std::uint64_t;
enum class Rep { rigid, micro, debris, lattice };
enum class State { prepared, committed, complete, cancelled, quarantine };
struct Key { U session{}, id{}, gen{}; bool operator==(const Key&) const = default; };
struct Cell {
    U id{}; int x{}, y{}; unsigned material{}, a{}, b{}; int temperature{};
    U incarnation{}, birth{}, due{}; unsigned role{};
    bool operator==(const Cell&) const = default;
};
struct Entry { Cell cell; Key owner; };
struct Owner { Key key; Rep rep{}; U rev{1}; U lock{}; bool live{}, held{}, reserved{}; };
struct Tx {
    U id{}; Key src,dst; U rev{}, dst_rev{}, witness{}; State state{State::prepared};
    std::vector<Cell> captured; std::size_t moved{}; unsigned ack{};
};
struct Lab {
    static constexpr std::size_t max_cells=65536, max_tx=128, max_payload=16384;
    std::array<Owner,112> owners{}; // 16 rigid, 32 micro, 64 debris/lattice shared.
    std::vector<Entry> inventory;
    std::vector<Tx> txs;
    U session{1}, next{1};
    Lab(){inventory.reserve(max_cells);txs.reserve(max_tx);}
    Owner* find(Key k) {
        if(k.session!=session || !k.id || k.id>owners.size()) return nullptr;
        auto& o=owners[k.id-1];return o.live && o.key==k ? &o : nullptr;
    }
    Key open(Rep rep,bool reserved=false) {
        std::size_t lo=0,hi=16;
        if(rep==Rep::micro){lo=16;hi=48;}
        if(rep==Rep::debris || rep==Rep::lattice){lo=48;hi=112;}
        for(std::size_t i=lo;i<hi;++i) if(!owners[i].live && owners[i].key.gen!=std::numeric_limits<U>::max()) {
            auto gen=owners[i].key.gen+1;owners[i]={{session,i+1,gen},rep,1,0,true,false,reserved};return owners[i].key;
        }
        return {};
    }
    Entry* entry(U id){for(auto& e:inventory)if(e.cell.id==id)return &e;return nullptr;}
    bool seed(Key k,Cell c){ // fixture setup only, never a runtime transformation
        auto* o=find(k);if(!o||o->reserved||o->lock||o->held||!c.id||entry(c.id)||inventory.size()==max_cells)return false;
        if(static_cast<std::size_t>(std::count_if(inventory.begin(),inventory.end(),[&](auto& e){return e.owner==k;}))>=max_payload)return false;
        inventory.push_back({c,k});return true;
    }
    bool retire(Key k){auto* o=find(k);if(!o||o->lock||o->held)return false;
        for(auto& e:inventory)if(e.owner==k)return false;
        o->live=false;return true;}
    Tx* get(U id){for(auto& t:txs)if(t.id==id)return &t;return nullptr;}
    // eligibility is an explicit fixture witness, not a material law. No runtime caller.
    U prepare(Key src,Rep destination,std::vector<U> ids,U witness,bool supported,bool bonded=false){
        auto* s=find(src);
        if(!s||s->held||s->reserved||s->lock||!witness||!supported||ids.empty()||ids.size()>max_payload||txs.size()==max_tx||next==std::numeric_limits<U>::max())return 0;
        if((destination==Rep::rigid||destination==Rep::micro) && (s->rep==Rep::debris||s->rep==Rep::lattice) && !bonded)return 0;
        std::sort(ids.begin(),ids.end());if(std::adjacent_find(ids.begin(),ids.end())!=ids.end())return 0;
        Tx t;t.src=src;t.rev=s->rev;t.witness=witness;t.id=next;
        t.captured.reserve(ids.size());
        for(auto id:ids){auto* e=entry(id);if(!e||e->owner!=src)return 0;t.captured.push_back(e->cell);}
        t.dst=open(destination,true);if(!t.dst.id)return 0;
        auto* d=find(t.dst);t.dst_rev=d->rev;d->lock=t.id;s->lock=t.id;
        txs.push_back(std::move(t));return next++;
    }
    bool cancel(U id){auto* t=get(id);if(!t||t->state!=State::prepared)return false;
        auto* s=find(t->src);auto* d=find(t->dst);if(!s||!d||s->lock!=id||d->lock!=id)return false;
        s->lock=0;d->lock=0;d->live=false;t->state=State::cancelled;return true;}
    bool commit(U id,U witness,std::size_t fault_after=std::numeric_limits<std::size_t>::max()){
        auto* t=get(id);if(!t||t->state!=State::prepared||witness!=t->witness)return false;
        auto* s=find(t->src);auto* d=find(t->dst);
        if(!s||!d||s->lock!=id||d->lock!=id||s->rev!=t->rev||d->rev!=t->dst_rev||!d->reserved||s->held||d->held||s->rev==std::numeric_limits<U>::max()||d->rev==std::numeric_limits<U>::max())return false;
        for(auto& c:t->captured){auto* e=entry(c.id);if(!e||e->owner!=t->src||e->cell!=c)return false;}
        // Exclusive reference frontier. All fallible allocation precedes it.
        // Held resources cannot be stepped; moved prefix is final even on injected failure.
        s->held=d->held=true;d->reserved=false;++s->rev;++d->rev;
        for(auto& c:t->captured){if(t->moved==fault_after){t->state=State::quarantine;return false;}entry(c.id)->owner=t->dst;++t->moved;}
        t->state=State::committed;return true;
    }
    bool acknowledge(U id,Key owner,U rev){
        auto* t=get(id);if(!t||t->state!=State::committed)return false;
        unsigned bit=owner==t->src?1:owner==t->dst?2:0;auto* o=find(owner);
        if(!bit||!o||o->rev!=rev||o->lock!=id||!o->held||(t->ack&bit))return false;
        t->ack|=bit;
        if(t->ack==3){auto* s=find(t->src);auto* d=find(t->dst);s->held=d->held=false;s->lock=d->lock=0;t->state=State::complete;}
        return true;
    }
};
// Independent full inventory readback: stable identity, payload AND live owner.
// Test fixture initial inventory is immutable: this model admits no sources/sinks.
bool oracle(Lab& l,const std::map<U,Cell>& initial){
    std::map<U,Cell> actual;
    for(const auto& e:l.inventory){auto* o=l.find(e.owner);if(!o||o->reserved||!actual.emplace(e.cell.id,e.cell).second)return false;}
    return actual==initial;
}
struct V {double x{},y{};};
V operator+(V a,V b){return {a.x+b.x,a.y+b.y};}
V operator-(V a,V b){return {a.x-b.x,a.y-b.y};}
V operator*(double s,V a){return {s*a.x,s*a.y};}
double dot(V a,V b){return a.x*b.x+a.y*b.y;}
double cross(V a,V b){return a.x*b.y-a.y*b.x;}
V tangent(V a){return {-a.y,a.x};}
struct Mass {double m{},i{};V com;};
Mass properties(const std::vector<V>& p){Mass m; m.m=static_cast<double>(p.size());for(auto x:p)m.com=m.com+x;m.com=(1/m.m)*m.com;for(auto x:p)m.i+=dot(x-m.com,x-m.com)+1.0/6;return m;}
struct Motion {V p;double l{},energy{};};
Motion motion(Mass m,V v,double w,V reference){return {m.m*v,m.i*w+cross(m.com-reference,m.m*v),.5*m.m*dot(v,v)+.5*m.i*w*w};}
Motion point_oracle(const std::vector<V>& p,V v,double w,V com){Motion out;for(auto q:p){auto r=q-com;V u{v.x-w*r.y,v.y+w*r.x};out.p=out.p+u;out.l+=r.x*u.y-r.y*u.x+w/6;out.energy+=(u.x*u.x+u.y*u.y)/2+w*w/12;}return out;}
unsigned checks=0;
void check(bool b){++checks;if(!b){std::cerr<<"FAIL check "<<checks<<'\n';std::exit(1);}}
Cell cell(U id){return {id,static_cast<int>(id%128),static_cast<int>(id/128),7,static_cast<unsigned>(id%65536),0,200,1,2,3,1};} // opaque reference material tag, not native ID
std::map<U,Cell> capture(const Lab& l){std::map<U,Cell> r;for(auto e:l.inventory)r.emplace(e.cell.id,e.cell);return r;}
void finish(Lab& l,U id){auto* t=l.get(id);check(t!=nullptr);check(!l.acknowledge(id,t->src,l.find(t->src)->rev+1));check(l.acknowledge(id,t->src,l.find(t->src)->rev));check(!l.acknowledge(id,t->src,l.find(t->src)->rev));check(l.acknowledge(id,t->dst,l.find(t->dst)->rev));check(t->state==State::complete);}
int main(){
    Lab l;auto p=l.open(Rep::rigid);for(U i=1;i<=64;++i)check(l.seed(p,cell(i)));for(int i=1;i<16;++i)check(l.open(Rep::rigid).id!=0);
    auto initial=capture(l);check(!l.prepare(p,Rep::rigid,{1},10,true));check(l.entry(1)->owner==p);check(oracle(l,initial));
    check(!l.prepare(p,Rep::micro,{1},10,false));check(!l.prepare(p,Rep::micro,{1,1},10,true));
    auto a=l.prepare(p,Rep::micro,{1,2},10,true);check(a!=0);check(!l.prepare(p,Rep::debris,{3},10,true));check(oracle(l,initial));check(!l.commit(a,11));check(l.entry(1)->owner==p);check(l.cancel(a));check(!l.commit(a,10));auto old=l.get(a)->dst;
    a=l.prepare(p,Rep::micro,{1,2},10,true);check(a!=0);check(!l.find(old));check(l.get(a)->dst.id==old.id);check(l.get(a)->dst.gen>old.gen);
    ++l.find(p)->rev;check(!l.commit(a,10));check(l.cancel(a));check(oracle(l,initial));
    a=l.prepare(p,Rep::micro,{1,2},10,true);check(a!=0);check(l.commit(a,10));check(!l.commit(a,10));check(!l.cancel(a));check(l.find(p)->held);check(l.find(l.get(a)->dst)->held);check(!l.retire(p));check(oracle(l,initial));finish(l,a);
    auto micro=l.get(a)->dst;auto b=l.prepare(p,Rep::debris,{3,4,5},20,true);check(b!=0);check(l.commit(b,20));finish(l,b);check(oracle(l,initial));check(l.entry(1)->owner==micro);check(l.entry(3)->owner==l.get(b)->dst);
    auto c=l.prepare(micro,Rep::debris,{1,2},30,true);check(c!=0);check(l.commit(c,30));finish(l,c);check(l.retire(micro));check(!l.prepare(l.get(c)->dst,Rep::micro,{1,2},40,true));
    auto d=l.prepare(l.get(c)->dst,Rep::micro,{1,2},40,true,true);check(d!=0);check(l.commit(d,40));finish(l,d);check(oracle(l,initial));
    auto e=l.prepare(p,Rep::debris,{6,7,8},50,true);check(e!=0);check(!l.commit(e,50,1));check(l.get(e)->state==State::quarantine);check(l.entry(6)->owner==l.get(e)->dst);check(l.entry(7)->owner==p);check(!l.cancel(e));check(!l.commit(e,50));check(!l.acknowledge(e,p,l.find(p)->rev));check(oracle(l,initial));
    auto saved=l.entry(1)->cell;l.entry(1)->cell.a^=1;check(!oracle(l,initial));l.entry(1)->cell=saved;check(oracle(l,initial));
    // Independent capacity and terminal journal saturation; no unbounded retry history.
    Lab cap;auto q=cap.open(Rep::rigid);check(cap.seed(q,cell(1)));for(int i=0;i<32;++i)check(cap.open(Rep::micro).id!=0);check(!cap.prepare(q,Rep::micro,{1},1,true));check(cap.entry(1)->owner==q);
    for(unsigned i=0;i<Lab::max_tx;++i){U t=cap.prepare(q,Rep::debris,{1},1,true);check(t!=0);check(cap.cancel(t));}check(!cap.prepare(q,Rep::debris,{1},1,true));
    // All coordinates are occupied cell centres in one common frame, unit square mass.
    for(int n:{1,2,4,8,16,17,32,64})for(double w:{0.,-3.,2.}){
        std::vector<V> whole,left,right;for(int i=0;i<n;++i){V x{100.5+i,-30.5+(i%3)};whole.push_back(x);(i%2?right:left).push_back(x);}
        auto m=properties(whole);V v{4.,-7.};auto ref=point_oracle(whole,v,w,m.com);Motion sum;
        for(auto* part:{&left,&right})if(!part->empty()){auto k=properties(*part);auto r=motion(k,v+w*tangent(k.com-m.com),w,m.com);sum.p=sum.p+r.p;sum.l+=r.l;sum.energy+=r.energy;}
        check(std::abs(sum.p.x-ref.p.x)<1e-9);check(std::abs(sum.p.y-ref.p.y)<1e-9);check(std::abs(sum.l-ref.l)<1e-8);check(std::abs(sum.energy-ref.energy)<1e-8);
        auto total=motion(m,v,w,m.com);check(std::abs(total.l-ref.l)<1e-8);check(std::abs(total.energy-ref.energy)<1e-8);
    }
    auto one=properties({{0.5,0.5}});check(one.m==1&&std::abs(one.i-1./6)<1e-12);
    std::cout<<"reference checks="<<checks<<" failures=0; actual World, collisions and physical acknowledgements NOT_RUN\n";
}
