// OBJECTSHARD-M5-SLEEP-LOAD-TRANSMISSION-001 native ledger controls.
// Actual World and lane; these do not qualify a Rapier response.
struct SleepLoadFixture {
    World world;
    os::Coordinator coordinator;
    Lane lane;
    OwnerContactControl control;
    explicit SleepLoadFixture(std::uint64_t session):world(),coordinator((setup(world),world),configuration()),
        lane(world,session,64,64,64,Contact::finite,PeerSupport::provisional,
            RestSupport::completed_hard_below,GravityLaw::original_60_ballistic),control{&world}{
        control.disposition=OwnerContactDisposition::resolve;control.zero_velocity=true;
        // Mirrored shelves: mask 100 under x=4..11, mask 101 under x=30..37, both at row 20.
        for(int x=4;x<12;++x)check(world.set_transient_obstacle(x,20,100),"sleep-load shelf 100");
        for(int x=30;x<38;++x)check(world.set_transient_obstacle(x,20,101),"sleep-load shelf 101");
        // Shelf 100: two two-high columns (x=5,6). Shelf 101: three singles (x=31..33).
        for(const Pos p:{Pos{5,19},Pos{5,18},Pos{6,19},Pos{6,18},Pos{31,19},Pos{32,19},Pos{33,19}}){
            world.set(p.x,p.y,Material::Wood);
            check(lane.admit(p,{0,0})==Admission::accepted,"sleep-load resting carrier");
        }
        check(lane.set_owner_contact_resolver(&control,OwnerContactControl::propose,OwnerContactControl::acknowledge),
            "sleep-load resolver");
    }
};
const SleepLoadRow* sleep_load_row(const SleepLoadReceipt& r,std::uint16_t mask){
    for(const auto& row:r.rows)if(row.mask==mask)return &row;
    return nullptr;
}
void sleep_load_ledger_contract(){
    // 1. Recording is opt-in, configuration-time, and refused outside peer mechanics.
    {
        World world;setup(world);os::Coordinator coordinator(world,configuration());
        Lane legacy(world,2101,64,64,4,Contact::finite);
        check(!legacy.set_sleep_load_record(true)&&!legacy.sleep_load_record(),"ledger refuses non-peer law");
    }
    SleepLoadFixture f(2102);
    check(!f.lane.sleep_load_record()&&!f.lane.sleep_load_receipt().available,"ledger default off");
    check(f.lane.set_debris_sleep(true)&&f.lane.set_sleep_load_record(true),"sleep and ledger enabled");
    // 2. Exact delayed publication: a newly sleeping grain pays nothing until it actually skips.
    unsigned entered_at=0;
    for(unsigned i=0;i<40&&!entered_at;++i){
        interval(f.world,f.lane);
        check(f.lane.sleep_load_receipt().available&&f.lane.sleep_load_receipt().skipped==0,"no omission before any sleeper skips");
        if(f.lane.stats().asleep_now==7)entered_at=i+1;
    }
    check(entered_at>0,"all seven resting carriers sleep");
    interval(f.world,f.lane);
    {
        const auto r=f.lane.sleep_load_receipt();
        const auto* a=sleep_load_row(r,100);const auto* b=sleep_load_row(r,101);
        check(r.available&&r.skipped==7&&r.unresolved==0&&r.refused_rows==0&&r.rows.size()==2,"seven actual skips, two terminals");
        check(r.tick==f.world.completed_tick_index()&&r.segments==4&&r.session==2102&&
            r.generation==f.lane.generation_identity(),"receipt names its own completed interval");
        // Stacked carriers on 100 terminate on 100 through a sleeping carrier.
        check(a&&a->count==4&&a->sum_x2==2*11+2*13&&a->sum_y2==2*39+2*37,"shelf 100 count and exact first moments");
        check(b&&b->count==3&&b->sum_x2==63+65+67&&b->sum_y2==3*39,"shelf 101 count and exact first moments");
    }
    // 3. Quiet steady state republishes the same rows once per completed interval (a rate, never a stock).
    for(unsigned i=0;i<5;++i){
        interval(f.world,f.lane);
        const auto r=f.lane.sleep_load_receipt();
        check(r.skipped==7&&sleep_load_row(r,100)->count==4&&r.tick==f.world.completed_tick_index(),"steady receipt");
    }
    // 4. Forward-held interval: skips staged before the hold are not published, nor counted twice on resumption.
    {
        for(int x=50;x<54;++x)check(f.world.set_transient_obstacle(x,20,102),"third owner");
        f.world.set(51,16,Material::Wood);check(f.lane.admit({51,16},{0,512})==Admission::accepted,"falling carrier");
        // Fall until this carrier's next step would reach mask 102.
        bool hold_exercised=false;
        for(unsigned i=0;i<8;++i){
            const auto before=f.lane.sleep_load_receipt().tick;
            f.control.disposition=OwnerContactDisposition::hold;
            if(f.lane.begin_interval(4)){
                (void)f.world.tick();check(f.lane.finish_interval(),"pre-contact fall");
                check(f.lane.sleep_load_receipt().tick==before+1,"pre-contact receipt advances");
                continue;
            }
            check(f.lane.preparation_pending()&&!f.lane.held(),"owner hold leaves preparation pending");
            hold_exercised=true;
            check(f.lane.sleep_load_receipt().tick==before&&f.lane.sleep_load_receipt().skipped==7,
                "held interval publishes no new receipt");
            check(!f.lane.begin_interval(4)&&f.lane.sleep_load_receipt().tick==before,"repeated hold publishes nothing");
            f.control.disposition=OwnerContactDisposition::resolve;
            check(f.lane.begin_interval(4),"forward continuation");
            (void)f.world.tick();check(f.lane.finish_interval(),"continued interval completes");
            const auto r=f.lane.sleep_load_receipt();
            check(r.tick==before+1&&r.skipped==7&&sleep_load_row(r,100)->count==4&&!sleep_load_row(r,102),
                "resumed interval publishes its staged skips exactly once");
            break;
        }
        f.control.disposition=OwnerContactDisposition::resolve;
        check(hold_exercised&&f.control.last.mask_id==102,"third-owner hold and resumption actually occurred");
    }
    // 5. Moving support wakes only its own column before gravity; the other terminal keeps its load.
    {
        const std::array<std::uint16_t,1> moving{100};
        check(f.lane.set_moving_supports(moving),"shelf 100 moving");
        interval(f.world,f.lane);
        const auto r=f.lane.sleep_load_receipt();
        check(!sleep_load_row(r,100)&&sleep_load_row(r,101)&&sleep_load_row(r,101)->count==3&&
            r.skipped>=3,"woken column leaves the skip cohort before gravity");
        check(f.lane.set_moving_supports({}),"shelf 100 stationary again");
        for(unsigned i=0;i<40;++i)interval(f.world,f.lane);
        const auto again=f.lane.sleep_load_receipt();
        check(sleep_load_row(again,100)&&sleep_load_row(again,100)->count==4,"re-slept column rejoins its terminal");
    }
    // 6. Support withdrawal: removing shelf 101 wakes its carriers; no stale charge to 101.
    {
        f.world.clear_transient_obstacles();
        for(int x=4;x<12;++x)check(f.world.set_transient_obstacle(x,20,100),"retain shelf 100");
        for(int x=50;x<54;++x)check(f.world.set_transient_obstacle(x,20,102),"retain shelf 102");
        interval(f.world,f.lane);
        check(!sleep_load_row(f.lane.sleep_load_receipt(),101)&&sleep_load_row(f.lane.sleep_load_receipt(),100)&&
            sleep_load_row(f.lane.sleep_load_receipt(),100)->count==4,"withdrawn support receives nothing; retained support keeps its load");
    }
    // 7. Sleep off empties the cohort; ledger off makes nothing deliverable.
    check(f.lane.set_debris_sleep(false),"sleep off");
    interval(f.world,f.lane);
    check(f.lane.sleep_load_receipt().skipped==0&&f.lane.sleep_load_receipt().rows.empty(),"sleep off: no omitted gravity");
    check(f.lane.set_sleep_load_record(false)&&!f.lane.sleep_load_receipt().available,"ledger off: nothing deliverable");

    // 8. Observation does not perturb: identical lanes with and without the ledger evolve bit-identically.
    SleepLoadFixture a(2103),b(2104);
    check(a.lane.set_debris_sleep(true)&&b.lane.set_debris_sleep(true)&&b.lane.set_sleep_load_record(true),"paired lanes");
    for(unsigned i=0;i<60;++i){
        interval(a.world,a.lane);interval(b.world,b.lane);
        const auto x=a.lane.completed(true),y=b.lane.completed(true);
        check(x.motion.size()==y.motion.size(),"paired population");
        for(std::size_t k=0;k<x.motion.size();++k)
            check(x.motion[k].q==y.motion[k].q&&x.motion[k].v.x==y.motion[k].v.x&&x.motion[k].v.y==y.motion[k].v.y&&
                x.motion[k].asleep==y.motion[k].asleep,"ledger-on trajectory identical to ledger-off");
        check(a.lane.stats().sleeps==b.lane.stats().sleeps&&a.lane.stats().wakes==b.lane.stats().wakes,"identical sleep census");
    }
    std::cout<<"{\"case\":\"sleep-load-native-ledger\",\"status\":\"PASS\",\"skips_per_interval\":7,"
        <<"\"terminals\":[100,101],\"ledger_bytes\":"<<sizeof(SleepLoadLedger)<<"}\n";
}
