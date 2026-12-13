// Frozen pre-optimization prefix enumeration. This independent comparison
// keeps the full query set, including owner masks whose permission depends
// on the current candidate endpoint. It never assumes incremental clearance.
template<class Blocked,class Mask>
ObservedFiniteHit reference_prefix(Pos from,Pos to,Blocked blocked,Mask mask) {
    const int dx=to.x-from.x,dy=to.y-from.y,n=std::max(std::abs(dx),std::abs(dy));
    auto nearest=[](int value,int divisor){return value>=0?(value+divisor/2)/divisor:-((-value+divisor/2)/divisor);};
    auto floor=[](int q){return q>=0?q/Q:-((-q+Q-1)/Q);};
    const auto begin=centre(from);auto last=from;
    for(int step=1;step<=n;++step) {
        const Pos next{from.x+nearest(dx*step,n),from.y+nearest(dy*step,n)};
        const auto end=centre(next);MaskSweepContact first{};bool found=false;
        for(int y=floor(std::min(begin.y,end.y)-Q/2);y<=floor(std::max(begin.y,end.y)+Q/2);++y)
            for(int x=floor(std::min(begin.x,end.x)-Q/2);x<=floor(std::max(begin.x,end.x)+Q/2);++x) {
                if(!unit_square_contact(begin,end,{x,y}).intersects||!blocked({x,y},end))continue;
                auto contact=unit_square_contact(begin,end,{x,y});contact.mask_id=mask({x,y});
                if(!found||contact.entry<first.entry){first=contact;found=true;}
                else if(contact.entry==first.entry) {
                    const bool incompatible=first.incompatible_tie||contact.incompatible_tie||
                        first.mask_id!=contact.mask_id||first.normal_x!=contact.normal_x||first.normal_y!=contact.normal_y;
                    if(!first.mask_id&&contact.mask_id)first=contact;
                    first.incompatible_tie=incompatible;
                }
            }
        if(found)return {{last,true},first,begin,end};
        last=next;
    }
    return {{last,false},{},begin,centre(to)};
}
void sweep_prefix_science() {
    std::uint64_t observations=0;
    for(const Pos direction:std::array<Pos,4>{{{1,0},{-1,0},{0,1},{0,-1}}})
        for(int length=1;length<=8;++length) {
            unsigned patterns=1;for(int i=0;i<length;++i)patterns*=3;
            for(unsigned code=0;code<patterns;++code)for(int ignore_until=0;ignore_until<=length;++ignore_until) {
                std::array<unsigned,9> state{};auto digits=code;
                for(int i=1;i<=length;++i){state[i]=digits%3;digits/=3;}
                const Pos from{10,10},to{10+direction.x*length,10+direction.y*length};
                const auto offset=[&](Pos cell){return direction.x?(cell.x-from.x)*direction.x:(cell.y-from.y)*direction.y;};
                const auto aligned=[&](Pos cell){return direction.x?cell.y==from.y:cell.x==from.x;};
                auto mask=[&](Pos cell)->std::uint16_t {
                    const auto i=offset(cell);return aligned(cell)&&i>0&&i<=length&&state[i]==2?17:0;
                };
                auto blocked=[&](Pos cell,Pos end) {
                    const auto i=offset(cell);if(!aligned(cell)||i<=0||i>length)return false;
                    const auto end_cell=floor_cell(end);
                    return state[i]==1||(state[i]==2&&offset(end_cell)>ignore_until);
                };
                const auto expected=reference_prefix(from,to,blocked,mask);
                const auto actual=observed_finite_prefix(from,to,blocked,mask);
                check(actual.hit.last==expected.hit.last&&actual.hit.blocked==expected.hit.blocked&&
                    actual.sweep_from_q==expected.sweep_from_q&&actual.sweep_to_q==expected.sweep_to_q,
                    "axis prefix preserves complete observed sweep and placement");
                const auto& a=actual.contact;const auto& e=expected.contact;
                check(a.intersects==e.intersects&&a.incompatible_tie==e.incompatible_tie&&a.entry==e.entry&&
                    a.normal_x==e.normal_x&&a.normal_y==e.normal_y&&a.blocker==e.blocker&&a.mask_id==e.mask_id,
                    "axis prefix preserves exact earliest contact, owner and normal");
                ++observations;
            }
        }
    for(const Pos direction:std::array<Pos,4>{{{1,0},{-1,0},{0,1},{0,-1}}}){
        const Pos from{10,10},to{10+4*direction.x,10+4*direction.y},peer{10+direction.x,10+direction.y};
        auto offset=[&](Pos p){return direction.x?(p.x-10)*direction.x:(p.y-10)*direction.y;};
        auto blocked=[&](Pos cell,Pos end){return cell==peer&&offset(floor_cell(end))>2;};
        auto mask=[](Pos){return std::uint16_t{};};
        const auto expected=reference_prefix(from,to,blocked,mask);
        const auto actual=observed_finite_prefix(from,to,blocked,mask,[&](Pos cell){return cell!=peer;});
        check(actual.hit.last==expected.hit.last&&actual.hit.blocked==expected.hit.blocked&&
            actual.contact.entry==expected.contact.entry&&actual.contact.blocker==expected.contact.blocker,
            "unmasked moving peer permission belongs to each candidate endpoint");
        const auto invalid=observed_finite_prefix(from,to,blocked,mask);
        check(invalid.hit.last!=expected.hit.last||invalid.hit.blocked!=expected.hit.blocked,
            "independent oracle rejects incorrect invariant-peer declaration");
        ++observations;
    }
    std::cout<<"{\"case\":\"definitive004-prefix-query-equivalence-v1\",\"observations\":"
        <<observations<<",\"status\":\"PASS\"}\n";
}
