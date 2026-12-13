// Supplementary contract v1. These identities are independent of the immutable
// original 405. Included in the actual-World owner probe's anonymous namespace.
using BallisticRow=std::array<std::int64_t,13>;
std::vector<BallisticRow> ballistic_contact_trace(int vx,int vy,unsigned geometry,
        unsigned segments,unsigned workers,Material material=Material::RedBrick){
    cybersand::WorldConfig config;config.worker_threads=workers;
    World world(config);setup(world);
    if(geometry==1)for(int y=0;y<40;++y)world.set(12,y,Material::Wall);
    if(geometry==2)world.set(12,10,Material::Wall);
    if(geometry==3){world.set(12,11,Material::Wall);world.set(14,9,Material::Wall);}
    if(geometry==4)for(int y=0;y<42;++y){world.set(12,y,Material::Wall);world.set(14,y,Material::Wall);}
    world.set(8,8,material);
    os::Coordinator coordinator(world,configuration());
    Lane lane(world,900+segments,64,64,1,Contact::finite,PeerSupport::provisional,
        RestSupport::completed_hard_below,GravityLaw::original_60_ballistic);
    const auto expected=inventory(world);const auto tick=world.completed_tick_index();
    check(lane.admit({8,8},{vx,vy})==Admission::accepted,"ballistic supplemental launch");
    std::vector<BallisticRow> rows;rows.reserve(120);
    Pos material_at{8,8};bool found_deposition=false;
    for(unsigned t=1;t<=120;++t){
        interval(world,lane,segments);
        const auto observed=lane.completed(true);const auto& stats=observed.stats;
        check(observed.completed_tick==tick+t&&stats.intervals==t,"ballistic supplemental consumed time");
        check(stats.revoked==0&&stats.admitted==stats.deposited+observed.motion.size(),
            "ballistic supplemental complete claim census");
        check(world.quantity_ledger().material_cells==expected,"ballistic supplemental exact material census");
        BallisticRow row{};row[0]=static_cast<std::int64_t>(observed.motion.size());
        row[1]=static_cast<std::int64_t>(stats.contacts);
        if(!observed.motion.empty()){
            const auto& p=observed.motion.front();material_at=floor_cell(p.q);
            check(p.id==1&&p.cell.material==static_cast<unsigned>(material),"ballistic supplemental same claim and material");
            check(world.stored_mutation_witness(material_at.x,material_at.y).available()&&
                world.transient_obstacle_at(material_at.x,material_at.y)==0,"ballistic supplemental live witness and occupancy");
            row[2]=p.q.x;row[3]=p.q.y;row[4]=p.v.x;row[5]=p.v.y;
            row[6]=p.residual.velocity;row[7]=p.residual.position;
        }else if(!found_deposition){
            material_at=actual_single_material(world,material);found_deposition=true;
        }
        check(world.stored_material(material_at.x,material_at.y)==material,
            "ballistic supplemental persistent actual World custody");
        row[8]=static_cast<std::int64_t>(stats.deposited);row[9]=static_cast<std::int64_t>(stats.revoked);
        row[10]=material_at.x;row[11]=material_at.y;row[12]=static_cast<std::int64_t>(stats.queries);
        rows.push_back(row);
    }
    return rows;
}

void ballistic_segment_and_worker_contract(){
    unsigned comparisons=0,worker_comparisons=0;
    for(unsigned geometry=0;geometry<5;++geometry)
        for(int vx:{-2048,-1792,-768,-257,0,257,768,1792,2048})
            for(int vy:{-2048,-768,-1,0,1,768,1792,2048}){
                const auto reference=ballistic_contact_trace(vx,vy,geometry,1,1);
                for(unsigned segments:{2U,4U,8U,16U}){
                    check(ballistic_contact_trace(vx,vy,geometry,segments,1)==reference,
                        "ballistic native contact path independent of mechanical subdivision");
                    ++comparisons;
                }
            }
    for(auto material:{Material::Wood,Material::RedBrick,Material::SteelPlate})
        for(unsigned geometry:{0U,1U,2U,3U,4U}){
            const auto reference=ballistic_contact_trace(1792,768,geometry,4,1,material);
            for(unsigned workers:{2U,4U,6U}){
                check(ballistic_contact_trace(1792,768,geometry,4,workers,material)==reference,
                    "ballistic native material trajectory worker parity");
                ++worker_comparisons;
            }
        }
    std::cout<<"{\"case\":\"definitive004-ballistic-native-segment-worker-v1\",\"status\":\"PASS\","
        <<"\"scope\":\"actual_world_native_placement_not_rigid_ccd\",\"segment_comparisons\":"<<comparisons
        <<",\"worker_comparisons\":"<<worker_comparisons
        <<",\"intervals_per_trajectory\":120,\"original405_identity_changed\":false}\n";
}

void ballistic_independent_admission_phase(){
    World world;setup(world);world.set(8,8,Material::RedBrick);world.set(24,8,Material::Wood);
    os::Coordinator coordinator(world,configuration());
    Lane lane(world,999,64,64,2,Contact::finite,PeerSupport::provisional,
        RestSupport::completed_hard_below,GravityLaw::original_60_ballistic);
    check(lane.admit({8,8},{})==Admission::accepted,"first ballistic residual phase admission");
    for(unsigned i=0;i<7;++i)interval(world,lane,4);
    const auto earlier=lane.completed(true).motion.front();
    check(lane.admit({24,8},{})==Admission::accepted,"late ballistic residual phase admission");
    const auto admitted=lane.completed(true);
    check(admitted.motion.front().q==earlier.q&&admitted.motion.front().v.y==earlier.v.y&&
        admitted.motion.front().residual.velocity==earlier.residual.velocity&&
        admitted.motion.front().residual.position==earlier.residual.position,"late admission preserves old phase");
    check(admitted.motion.back().residual.velocity==0&&admitted.motion.back().residual.position==0,
        "late admission has independent zero residual phase");
    for(unsigned j=1;j<=15;++j){
        interval(world,lane,4);const auto observed=lane.completed(true);
        check(observed.motion.size()==2&&observed.stats.contacts==0,"phase controls remain in free flight");
        for(unsigned i=0;i<2;++i){
            const auto& p=observed.motion[i];const std::int64_t t=j+(i==0?7:0);
            check(p.v.y*15+p.residual.velocity==64*t,"independent elapsed-time velocity phase");
            check(std::int64_t(p.q.y)*1920+p.residual.position==std::int64_t(8*256+128)*1920+4096*t*t,
                "independent exact elapsed-time displacement phase");
        }
    }
    std::cout<<"{\"case\":\"definitive004-ballistic-independent-phase-v1\",\"status\":\"PASS\","
        <<"\"late_admission_interval\":7,\"independently_integrated_claims\":2,\"compared_intervals\":15}\n";
}
