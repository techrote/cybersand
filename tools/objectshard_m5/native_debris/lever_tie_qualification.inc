// OBJECTSHARD-LEVER-HOLDS-001: a carrier already touching one owner face below
// and a live peer face ahead (orthogonal) while moving into both.
struct LeverTieCase {
    bool hold{},resolver_called{},incompatible_seen{},single_owner_seen{};
    std::uint64_t orthogonal{};
    Pos carrier{};
};
// right: 0 peer claim, 1 static Wall, 2 second owner mask 101.
LeverTieCase lever_tie_case(int right,bool orthogonal,bool mirrored=false,int certificate=0){
    // Mirrored: the carrier slides left at x=10 with its peer at x=9.
    const int cx=mirrored?10:6,px=mirrored?9:7,vx=mirrored?-160:160;
    World world;setup(world);os::Coordinator coordinator(world,configuration());
    Lane lane(world,4101,64,64,8,Contact::finite,PeerSupport::provisional,
        RestSupport::completed_hard_below,GravityLaw::original_60_ballistic);
    check(lane.set_orthogonal_owner_ties(orthogonal),"orthogonal tie switch");
    for(int x=4;x<=12;++x)check(world.set_transient_obstacle(x,20,100),"lever owner row");
    world.set(cx,19,Material::Wood);
    check(lane.admit({cx,19},{vx,256})==Admission::accepted,"sliding carrier");
    if(right==0){world.set(px,19,Material::Wood);check(lane.admit({px,19},{vx,256})==Admission::accepted,"peer ahead sliding with it");}
    if(right==1)world.set(px,19,Material::Wall);
    if(right==2)check(world.set_transient_obstacle(px,19,101),"second owner ahead");
    OwnerContactControl c{&world};c.pair_certificate=certificate;c.disposition=OwnerContactDisposition::resolve;c.zero_velocity=true;
    check(lane.set_owner_contact_resolver(&c,OwnerContactControl::propose,OwnerContactControl::acknowledge),"tie resolver");
    LeverTieCase r;
    const auto before=world.completed_tick_index();
    if(lane.begin_interval(4)){(void)world.tick();check(lane.finish_interval(),"tie interval completes");}
    else r.hold=lane.preparation_pending();
    check(r.hold||world.completed_tick_index()==before+1,"either one completed interval or a pending hold");
    r.resolver_called=c.proposals>0;r.orthogonal=lane.stats().orthogonal_owner_ties;
    r.incompatible_seen=c.last.incompatible_tie;r.single_owner_seen=c.last.single_owner_raster;
    if(!r.hold){
        std::array<MotionClaim,8> claims{};const auto n=lane.copy_motion_claims(claims);
        for(std::size_t i=0;i<n;++i)if(claims[i].serial==1)r.carrier=claims[i].position;
        validate_claims(world,lane.completed(true));
    }
    return r;
}
void lever_tie_contract(){
    // Every order of the three cells touched at a diagonal departure.
    // A static face or a third owner poisons the whole earliest set.
    for(int dx:{-1,1})for(int dy:{-1,1})
    for(int a=0;a<4;++a)for(int b=0;b<4;++b)for(int c=0;c<4;++c){
        const Pos start{10,10},end{10+dx,10+dy};
        auto mask=[&](Pos p){return std::uint16_t(p.x==10?a:p.y==10?b:c);};
        auto hit=observed_finite_prefix(start,end,[&](Pos p,Pos){return p!=start;},mask);
        const auto& t=hit.contact;
        const int count=1+int(a!=b)+int(c!=a&&c!=b);
        check(t.single_owner_raster==bool(a&&b&&c&&count==1),"single mask classification");
        check(bool(t.second_mask)==bool(a&&b&&c&&count==2),"only two distinct nonzero masks");
        if(t.second_mask){
            check(t.incompatible_tie&&t.mask_id!=t.second_mask,"tie remains explicit");
            for(int id:{a,b,c})check(id==t.mask_id||id==t.second_mask,"exact pair membership");
        }
    }
    for(bool mirror:{false,true}){
        check(lever_tie_case(2,true,mirror).hold,"uncertified two-owner response holds");
        check(lever_tie_case(2,true,mirror,2).hold,"wrong second mask holds");
        check(!lever_tie_case(2,true,mirror,1).hold,"matching mask certificate accepted");
        const auto wall=lever_tie_case(1,true,mirror,1),baseline=lever_tie_case(1,false,mirror);
        check(wall.hold==baseline.hold&&wall.carrier==baseline.carrier&&wall.orthogonal==0,
            "wall outcome independent of pair certification");
    }
    const auto resolved=lever_tie_case(0,true);
    check(!resolved.hold&&resolved.resolver_called&&resolved.orthogonal==1&&resolved.carrier==Pos{6,19},
        "touching orthogonal peer/owner tie resolves through the owner and keeps the carrier in place");
    const auto mirrored=lever_tie_case(0,true,true);
    check(!mirrored.hold&&mirrored.orthogonal==1&&mirrored.carrier==Pos{10,19},
        "mirrored slide resolves identically (face derived from cells, not scan order)");
    const auto incumbent=lever_tie_case(0,false);
    check(incumbent.hold&&incumbent.orthogonal==0,"switch off keeps the incumbent tie hold");
    // Partners other than a live peer: the rule never engages and the outcome
    // is identical with it on or off.
    for(const int right:{1,2}){
        const auto on=lever_tie_case(right,true),off=lever_tie_case(right,false);
        check(on.orthogonal==0&&on.hold==off.hold&&on.carrier==off.carrier&&
            on.resolver_called==off.resolver_called,"non-peer tie partner unaffected by the orthogonal rule");
    }
    std::cout<<"{\"case\":\"lever-orthogonal-owner-tie\",\"status\":\"PASS\",\"resolved_carrier\":["
        <<resolved.carrier.x<<","<<resolved.carrier.y<<"]}\n";
}
