// Included after the common Main owner/world/frontier checks. Fresh native
// motion owns no material, does not replay a Registry transfer and advances no
// time. Only explicitly selected current ambient native cells are admitted.
if(operation=="inspect_native_wake"||operation=="wake_native") {
    if(!object_shard_m5_||object_shard_m5_->pending()||c.paused())
        return refuse("native_wake_completed_owner_required");
    auto& state=*object_shard_m5_;
    const auto world_identity=world_->material_audition_world_id();
    const auto tick=world_->completed_tick_index();
    const bool inspect=operation=="inspect_native_wake";
    const char* list_key=inspect?"positions":"cells";
    if(!identity.has(list_key)||identity[list_key].get_type()!=Variant::ARRAY)
        return refuse("native_wake_explicit_cells_required");
    const Array input=identity[list_key];
    if(input.is_empty()||input.size()>256)return refuse("native_wake_cell_capacity");
    if(!inspect) {
        if(identity.get("wake_contract",Variant()).get_type()!=Variant::STRING||
           String(identity["wake_contract"])!="cybersand.m5.native-wake.v1"||
           identity.get("native_world_identity",Variant()).get_type()!=Variant::STRING||
           String(identity["native_world_identity"])!=number(world_identity)||
           identity.get("completed_tick",Variant()).get_type()!=Variant::STRING||
           String(identity["completed_tick"])!=number(tick))
            return refuse("native_wake_stale_world_or_tick");
    }
    if((state.debris?state.debris->active():0)+static_cast<std::size_t>(input.size())>
        ObjectShardM5State::debris_capacity)return refuse("native_wake_claim_capacity");
    std::array<m5_debris::world_v2::Adoption,256> requests{};
    // Value-only malformed/stale requests refuse before completed occupancy
    // preparation can refresh masks or native activity. Prepared destinations
    // still own no matter; valid inspection refreshes its actual cohort below.
    for(int64_t i=0;i<input.size();++i) {
        Vector2i position;Dictionary expected;
        if(inspect) {
            if(input[i].get_type()!=Variant::VECTOR2I)return refuse("native_wake_integer_position_required");
            position=input[i];
        } else {
            if(input[i].get_type()!=Variant::DICTIONARY)return refuse("native_wake_payload_witness_required");
            expected=input[i];
            std::uint64_t x{},y{};
            if(!mechanical_interval_detail::integer(expected,"x",x)||
               !mechanical_interval_detail::integer(expected,"y",y)||
               x>=static_cast<std::uint64_t>(extent_.x)||y>=static_cast<std::uint64_t>(extent_.y))
                return refuse("native_wake_position_outside_world");
            position={static_cast<int32_t>(x),static_cast<int32_t>(y)};
        }
        if(position.x<0||position.y<0||position.x>=extent_.x||position.y>=extent_.y)
            return refuse("native_wake_position_outside_world");
        const m5_debris::Pos at{position.x,position.y};
        for(int64_t j=0;j<i;++j)
            if(requests[static_cast<std::size_t>(j)].position==at)return refuse("native_wake_duplicate_cell");
        if(!inspect) {
            for(const auto* key:{"material","state_a","state_b","temperature"})
                if(!expected.has(key)||expected[key].get_type()!=Variant::INT)
                    return refuse("native_wake_payload_witness_required");
            for(const auto* key:{"watch_generation","watch_incarnation","write_revision"})
                if(!expected.has(key)||expected[key].get_type()!=Variant::STRING)
                    return refuse("native_wake_payload_witness_required");
        }
        requests[static_cast<std::size_t>(i)].position=at;
    }
    if(!compose_shard_with_workbench_occupancy())
        return refuse("native_wake_completed_composition_refresh");
    if(state.debris&&!state.debris->before_managed_edit())
        return refuse("native_wake_motion_witness_boundary");
    Array witnesses;
    for(int64_t i=0;i<input.size();++i) {
        const auto at=requests[static_cast<std::size_t>(i)].position;
        const Vector2i position{at.x,at.y};
        Dictionary expected;if(!inspect)expected=input[i];
        if(world_->transient_obstacle_at(position.x,position.y)!=0||
           (state.debris&&state.debris->has_motion_claim(at)))
            return refuse("native_wake_protected_or_already_claimed");
        const m5_debris::Cell payload{world_->stored_state_a(position.x,position.y),
            world_->stored_temperature(position.x,position.y),
            static_cast<std::uint16_t>(world_->stored_material(position.x,position.y)),
            world_->stored_state_b(position.x,position.y)};
        if(!m5_debris::admissible(payload)||
           !cybersand::MaterialRules::is_hard_surface(static_cast<cybersand::Material>(payload.material)))
            return refuse("native_wake_ambient_structural_payload_required");
        const auto actual=world_->stored_mutation_witness(position.x,position.y);
        if(!actual.available())return refuse("native_wake_coordinate_witness_unavailable");
        if(!inspect) {
            for(const auto* key:{"material","state_a","state_b","temperature"})
                if(!expected.has(key)||expected[key].get_type()!=Variant::INT)
                    return refuse("native_wake_payload_witness_required");
            if(static_cast<std::int64_t>(expected["material"])!=payload.material||
               static_cast<std::int64_t>(expected["state_a"])!=payload.a||
               static_cast<std::int64_t>(expected["state_b"])!=payload.b||
               static_cast<std::int64_t>(expected["temperature"])!=payload.temperature)
                return refuse("native_wake_stale_payload");
            for(const auto* key:{"watch_generation","watch_incarnation","write_revision"})
                if(!expected.has(key)||expected[key].get_type()!=Variant::STRING)
                    return refuse("native_wake_payload_witness_required");
            if(String(expected["watch_generation"])!=number(actual.watch_generation)||
               String(expected["watch_incarnation"])!=number(actual.incarnation)||
               String(expected["write_revision"])!=number(actual.revision))
                return refuse("native_wake_stale_payload_witness");
        }
        requests[static_cast<std::size_t>(i)]={at,payload,{},actual};
        Dictionary cell;cell["x"]=position.x;cell["y"]=position.y;
        cell["material"]=payload.material;cell["state_a"]=payload.a;cell["state_b"]=payload.b;
        cell["temperature"]=payload.temperature;cell["native_occupancy"]=false;
        cell["watch_generation"]=number(actual.watch_generation);
        cell["watch_incarnation"]=number(actual.incarnation);cell["write_revision"]=number(actual.revision);
        witnesses.push_back(cell);
    }
    if(inspect) {
        Dictionary result;result["ok"]=true;result["accepted"]=true;
        result["wake_contract"]="cybersand.m5.native-wake.v1";
        result["native_world_identity"]=number(world_identity);result["completed_tick"]=number(tick);
        result["cells"]=witnesses;result["owns_material"]=false;
        return result;
    }
    if(!state.debris)state.debris=std::make_unique<m5_debris::world_v2::Lane>(
        *world_,proof.session,extent_.x,extent_.y,ObjectShardM5State::debris_capacity,
        m5_debris::world_v2::Contact::finite,
        m5_debris::world_v2::PeerSupport::provisional,
        m5_debris::world_v2::RestSupport::completed_hard_below,
        m5_debris::world_v2::GravityLaw::original_60_ballistic);
    const auto before=state.debris->active();
    const auto admitted=state.debris->adopt_material_batch(world_identity,tick,
        std::span(requests.data(),static_cast<std::size_t>(input.size())));
    if(admitted!=m5_debris::Admission::accepted)
        return refuse("native_wake_admission_refused");
    if(!object_shard_m5_publish_motion_claims())
        return refuse("native_wake_claim_census_pending");
    auto result=object_shard_m5_status();result["ok"]=true;result["accepted"]=true;
    result["wake_contract"]="cybersand.m5.native-wake.v1";result["wake_admitted"]=input.size();
    result["wake_active_before"]=static_cast<int64_t>(before);result["wake_cells"]=witnesses;
    result["wake_completed_tick"]=number(tick);result["wake_native_world_identity"]=number(world_identity);
    result["wake_scope"]="fresh zero-velocity current-native claims; no material transfer or semantic tick";
    return result;
}
