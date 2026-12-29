// Main-thread, same-World reciprocal response for the native lattice sweep.
// Occupancy is broad phase only; authenticate actual selected geometry.
bool CyberNativeCellWorld::object_shard_m5_bind_native_contacts(const Dictionary& identity) {
    using namespace m5_bridge;
    if(!object_shard_m5_ || !object_shard_m5_->debris || !object_shard_m5_->debris->active()) return true;
    auto& state=*object_shard_m5_;auto& boundary=state.native_boundary;
    if(state.pending() || boundary.held || (boundary.prepared&&!boundary.applied) ||
        identity.get("space",Variant()).get_type()!=Variant::RID ||
        identity.get("full_bodies",Variant()).get_type()!=Variant::ARRAY) return false;
    const RID space=identity["space"];const Array supplied=identity["full_bodies"];
    if(!space.is_valid() || supplied.size()>static_cast<int64_t>(boundary.bindings.size())) return false;
    auto& coordinator=*shard_lab_->coordinator_;const auto proof=coordinator.m4_owner_readback();
    std::array<ObjectShardM5State::NativeBoundary::Binding,os::OwnerReadback::kBodySlots> bindings{};
    std::size_t count=0;
    for(std::size_t i=0;i<proof.copied_count;++i) {
        const auto& current=proof.bodies[i];if(!current.has_body)continue;
        if(current.geometry_pending || count==bindings.size()) return false;
        RigidBody2D* node=nullptr;
        for(int64_t j=0;j<supplied.size();++j) {
            if(supplied[j].get_type()!=Variant::DICTIONARY) return false;
            const Dictionary row=supplied[j];std::uint64_t id{};
            if(!mechanical_interval_detail::integer(row,"id",id,true) ||
                row.get("node",Variant()).get_type()!=Variant::OBJECT) return false;
            if(id!=current.shard.id)continue;
            if(node)return false;
            node=Object::cast_to<RigidBody2D>(static_cast<Object*>(row["node"]));
        }
        const auto* shard=coordinator.registry().find(current.shard);
        if(!node || !shard || !bool(body(node,*shard,current.pose,false,space).get("verified",false))) return false;
        bindings[count++]={current.shard,current.body_generation,node->get_instance_id(),node->get_rid()};
    }
    if(count!=static_cast<std::size_t>(supplied.size())) return false;
    if(coordinator.microfragment_active() && state.space!=space) return false;
    boundary.bindings=bindings;boundary.binding_count=count;boundary.space=space;
    boundary.generation=mechanical_.generation;boundary.native_generation=liquid_policy_session_generation_;
    boundary.world_incarnation=proof.world_incarnation;boundary.bound_tick=proof.tick;boundary.bound=true;
    return true;
}

bool CyberNativeCellWorld::object_shard_m5_prepare_native_contacts() {
    using namespace m5_bridge;
    if(!object_shard_m5_ || !object_shard_m5_->debris) return true;
    auto& state=*object_shard_m5_;auto& boundary=state.native_boundary;auto& lane=*state.debris;
    if(!lane.active()) {boundary.receipts.clear();boundary.prepared=false;return true;}
    if(!Thread::is_main_thread() || !mechanical_owner() || !shard_owner() || boundary.held) return false;
    if(lane.preparation_pending()) return boundary.prepared&&!boundary.applied;
    if(lane.debris_sleep()!=debris_sleep_requested_ && !lane.set_debris_sleep(debris_sleep_requested_))return false;
    if(lane.sleep_load_record()!=(sleep_load_mode_!=SleepLoadMode::Off) &&
        !lane.set_sleep_load_record(sleep_load_mode_!=SleepLoadMode::Off))return false;
    if(lane.owner_tie_arrest()!=shard_lab_->coordinator_->contact_arrest_enabled() &&
        !lane.set_owner_tie_arrest(shard_lab_->coordinator_->contact_arrest_enabled())) return false;
    const auto proof=shard_lab_->coordinator_->m4_owner_readback();auto& coordinator=*shard_lab_->coordinator_;
    const auto tick=world_->completed_tick_index();
    if(proof.paused || proof.quarantined || proof.truncated || proof.promotion_pending ||
        (boundary.prepared&&!boundary.applied)) return false;
    if((proof.active_count||coordinator.microfragment_active()) &&
        (!boundary.bound || boundary.bound_tick!=tick || boundary.generation!=mechanical_.generation ||
         boundary.native_generation!=liquid_policy_session_generation_ || boundary.world_incarnation!=proof.world_incarnation)) return false;
    boundary.owner_count=0;boundary.receipts.clear();boundary.pending=false;boundary.hold_reason=nullptr;
    if(lane.session_identity()!=proof.session)return false;
    boundary.tick=tick;boundary.session=proof.session;boundary.lane_generation=lane.generation_identity();
    boundary.applied=false;boundary.prepared=false;
    if(boundary.receipts.capacity()<lane.active())boundary.receipts.reserve(lane.active());
    auto* server=PhysicsServer2D::get_singleton();if(!server)return false;
    auto effective=[&](ObjectShardM5State::NativeBoundary::Owner& owner,const os::MassProperties& expected) {
        const auto rid=owner.resource;auto* direct=server->body_get_direct_state(rid);if(!direct)return false;
        const float mass=static_cast<float>(server->body_get_param(rid,PhysicsServer2D::BODY_PARAM_MASS));
        const float inertia=static_cast<float>(server->body_get_param(rid,PhysicsServer2D::BODY_PARAM_INERTIA));
        const Vector2 com=server->body_get_param(rid,PhysicsServer2D::BODY_PARAM_CENTER_OF_MASS);
        const Vector2 velocity=server->body_get_state(rid,PhysicsServer2D::BODY_STATE_LINEAR_VELOCITY);
        const double angular=server->body_get_state(rid,PhysicsServer2D::BODY_STATE_ANGULAR_VELOCITY);
        if(!(mass>0)||!(inertia>0)||!std::isfinite(mass)||!std::isfinite(inertia)||
            mass!=static_cast<float>(expected.mass)||inertia!=static_cast<float>(expected.inertia)||
            com!=Vector2(expected.com_x,expected.com_y)||
            double(velocity.x)!=owner.velocity.x||double(velocity.y)!=owner.velocity.y||angular!=owner.velocity.angular||
            double(direct->get_inverse_mass())!=double(1.0f/mass)||
            double(direct->get_inverse_inertia())!=double(1.0f/inertia)||direct->get_center_of_mass_local()!=com) return false;
        if(server->body_get_shape_count(rid)!=static_cast<int>(owner.shape_count))return false;
        for(std::size_t i=0;i<owner.shape_count;++i) {
            const auto& rect=owner.shapes[i];const auto shape=server->body_get_shape(rid,static_cast<int>(i));
            if(server->shape_get_type(shape)!=PhysicsServer2D::SHAPE_RECTANGLE ||
                Vector2(server->shape_get_data(shape))!=Vector2(rect.width*.5,rect.height*.5) ||
                server->body_get_shape_transform(rid,static_cast<int>(i))!=
                    Transform2D(0,Vector2(rect.x+rect.width*.5,rect.y+rect.height*.5)))return false;
        }
        owner.mass={mass,com.x,com.y,inertia};
        owner.transform=server->body_get_state(rid,PhysicsServer2D::BODY_STATE_TRANSFORM);
        const Vector2 actual_com=owner.transform.xform(com);owner.world_com={actual_com.x,actual_com.y};return true;
    };
    std::size_t full_count=0;
    for(std::size_t i=0;i<proof.copied_count;++i) {
        const auto& current=proof.bodies[i];if(!current.has_body)continue;
        const auto* shard=coordinator.registry().find(current.shard);
        const ObjectShardM5State::NativeBoundary::Binding* binding=nullptr;
        for(std::size_t j=0;j<boundary.binding_count;++j)
            if(boundary.bindings[j].shard==current.shard)binding=&boundary.bindings[j];
        if(!binding || binding->body_generation!=current.body_generation || !shard || current.geometry_pending ||
            shard->geometry().shapes.size()>ObjectShardM5State::NativeBoundary::maximum_shapes) return false;
        auto* node=Object::cast_to<RigidBody2D>(ObjectDB::get_instance(binding->object));
        if(!node || node->get_rid()!=binding->resource ||
            !bool(body(node,*shard,current.pose,false,boundary.space).get("verified",false))) return false;
        auto& owner=boundary.owners[boundary.owner_count++];owner={};
        owner.mask=coordinator.body_occupancy_id(current.shard);
        if(!owner.mask)return false;
        owner.object=binding->object;owner.resource=binding->resource;
        owner.full_before=current.pose;owner.full_after=current.pose;
        owner.velocity={current.pose.vx,current.pose.vy,current.pose.angular_velocity};
        owner.shape_count=shard->geometry().shapes.size();
        std::copy(shard->geometry().shapes.begin(),shard->geometry().shapes.end(),owner.shapes.begin());
        if(!effective(owner,shard->geometry().mass) || bool(server->body_get_state(owner.resource,PhysicsServer2D::BODY_STATE_SLEEPING))!=current.pose.sleeping) return false;
        ++full_count;
    }
    if(full_count!=boundary.binding_count) return false;
    const auto slots=coordinator.registry().microfragments();
    for(std::size_t slot=0;slot<slots.size();++slot) {
        const auto& micro=slots[slot];if(!micro.active)continue;
        if(micro.quarantined || micro.retirement_pending || boundary.owner_count==boundary.owners.size()) return false;
        const auto& resource=state.micro_resources[slot];os::MicrofragmentInstallation actual;Dictionary observed;
        if(!micro_body(resource.resource,micro.capture,state.space,true,actual,observed) ||
            resource.resource.get_id()!=micro.observation.resource.resource_id ||
            resource.destination_generation!=micro.observation.resource.destination_generation ||
            resource.transaction!=micro.observation.transaction || actual.observation.x!=micro.observation.x ||
            actual.observation.y!=micro.observation.y ||
            !near(std::remainder(actual.observation.rotation-micro.observation.rotation,6.283185307179586),0.) ||
            actual.observation.vx!=micro.observation.vx || actual.observation.vy!=micro.observation.vy ||
            actual.observation.angular_velocity!=micro.observation.angular_velocity ||
            actual.observation.sleeping!=micro.observation.sleeping) return false;
        auto& owner=boundary.owners[boundary.owner_count++];owner={};
        owner.mask=os::Coordinator::microfragment_body_id(static_cast<std::uint32_t>(slot));
        owner.compact_slot=static_cast<std::uint32_t>(slot);owner.resource=resource.resource;
        owner.compact_before=micro.observation;owner.compact_after=micro.observation;
        owner.velocity={micro.observation.vx,micro.observation.vy,micro.observation.angular_velocity};
        owner.shape_count=actual.shape_count;std::copy_n(actual.shapes.begin(),owner.shape_count,owner.shapes.begin());
        if(!effective(owner,micro.capture.mass))return false;
    }
    object_shard_m5_sleep_load_prune_anchors();
    if(lane.debris_sleep()){
        // Translation parallel to a wide support can leave its raster unchanged.
        std::array<std::uint16_t,std::tuple_size_v<decltype(boundary.owners)>> moving{};
        std::size_t count=0;
        for(std::size_t i=0;i<boundary.owner_count;++i){
            const auto& owner=boundary.owners[i];
            const auto& v=owner.velocity;
            // Over the 12-interval quiet window allow 0.1 cell or 0.002 radian
            // of residual motion. An exact zero test prevents resting stacks sleeping.
            const bool legacy_moving=v.x*v.x+v.y*v.y>0.25 || std::abs(v.angular)>0.01;
            // Carried sleeping load replaces the speed rule with displacement hysteresis.
            // Bounded local rectangle coordinates and a validated local COM.
            // Compare squared radii and take one root per owner. The newer
            // libm hypot symbol would raise the Linux bundle ABI floor.
            double reach_squared=0.0;
            for(std::size_t k=0;k<owner.shape_count;++k){
                const auto& r=owner.shapes[k];
                for(const double x:{double(r.x),double(r.x)+r.width})for(const double y:{double(r.y),double(r.y)+r.height}){
                    const double dx=x-owner.mass.com_x,dy=y-owner.mass.com_y;
                    reach_squared=std::max(reach_squared,dx*dx+dy*dy);
                }
            }
            const double reach=std::sqrt(reach_squared);
            if(object_shard_m5_sleep_load_support_moving(owner.mask,owner.resource,owner.transform,
                v.x,v.y,v.angular,reach,legacy_moving))
                moving[count++]=owner.mask;
        }
        if(!lane.set_moving_supports(std::span(moving.data(),count)))return false;
    }
    if(!lane.set_owner_contact_resolver(this,
        [](void* context,const m5_debris::world_v2::OwnerContactRequest& request) noexcept {
            return static_cast<CyberNativeCellWorld*>(context)->object_shard_m5_resolve_native_contact(request);
        },[](void* context,const m5_debris::world_v2::OwnerContactRequest& request,
              const m5_debris::world_v2::OwnerContactDecision& decision) noexcept {
            return static_cast<CyberNativeCellWorld*>(context)->object_shard_m5_commit_native_contact(request,decision);
        })) return false;
    boundary.prepared=true;return true;
}

m5_debris::world_v2::OwnerContactDecision CyberNativeCellWorld::object_shard_m5_resolve_native_contact(
        const m5_debris::world_v2::OwnerContactRequest& request) noexcept {
    using namespace m5_bridge;using namespace m5_debris::world_v2;
    namespace nc=cybersand::object_shard::native_contact;
    try {
        if(!object_shard_m5_ || !object_shard_m5_->debris || !world_ || !shard_owner())return {};
        auto& boundary=object_shard_m5_->native_boundary;
        auto refuse=[&](const char* reason) {
            boundary.hold_reason=reason;++boundary.lifetime_holds;
            boundary.last_refused=request;boundary.last_refused_reason=reason;boundary.has_last_refused=true;
            boundary.last_refused_tick=request.completed_tick;++boundary.lifetime_refusals;
            return OwnerContactDecision{};
        };
        // Distinct literal predicates (M5-TOWER-CONTINUATION-006 evidence); the
        // admitted set and every refusal are unchanged.
        if(!Thread::is_main_thread() || !boundary.prepared || boundary.applied || boundary.held || boundary.pending)
            return refuse("native_contact_identity_or_tied_boundary");
        if(request.incompatible_tie&&!request.single_owner_raster&&!request.second_mask)
            return refuse("native_contact_incompatible_tie");
        if(request.world!=world_->material_audition_world_id() ||
            request.session!=boundary.session || request.completed_tick!=boundary.tick ||
            request.completed_tick!=world_->completed_tick_index() || world_->is_tick_in_progress() ||
            request.lane_generation!=boundary.lane_generation)
            return refuse("native_contact_identity_or_tied_boundary");
        if(world_->stored_mutation_witness(request.source.x,request.source.y)!=request.witness)
            return refuse("native_contact_source_witness");
        if(world_->transient_obstacle_at(request.blocker.x,request.blocker.y)!=request.mask_id)
            return refuse("native_contact_blocker_mask");
        if(request.second_mask && (request.second_mask==request.mask_id ||
            !request.incompatible_tie || request.single_owner_raster))
            return refuse("native_contact_invalid_mask_pair");
        bool bound_mask=false,second_bound=!request.second_mask;
        for(std::size_t i=0;i<boundary.owner_count;++i) {
            bound_mask=bound_mask||boundary.owners[i].mask==request.mask_id;
            second_bound=second_bound||boundary.owners[i].mask==request.second_mask;
        }
        if(!bound_mask||!second_bound)return refuse("native_contact_unbound_owner");
        os::contact::Vec start{request.sweep_from_q.x/double(m5_debris::Q),request.sweep_from_q.y/double(m5_debris::Q)};
        // P1 transit prototype (default off): a grain with a committed transit
        // footprint is swept from that footprint, the box the coordinator tested.
        bool transit_footprint=false;
        {double fx=0,fy=0;
         if(shard_lab_.is_valid() && shard_lab_->coordinator_ && shard_lab_->coordinator_->rubble_transit_footprint(
            request.serial,request.source.x,request.source.y,request.witness,fx,fy)){start={fx,fy};transit_footprint=true;}}
        const os::contact::Vec delta{(request.sweep_to_q.x-request.sweep_from_q.x)/double(m5_debris::Q),
            (request.sweep_to_q.y-request.sweep_from_q.y)/double(m5_debris::Q)};
        std::uint32_t budget=65536;
        std::size_t index=boundary.owner_count;nc::SweptContact hit{};
        double other_contact_lower=std::numeric_limits<double>::infinity();
        // Different normals from one or two bound raster owners do not prove
        // simultaneous physical contacts. The exact bounded owner cohort below
        // still has to prove one earliest contact; static/mixed raster ties
        // remain refused above and physical ties remain refused below.
        // A raster cell retains one mask ID even when different parts of that
        // cell meet several disjoint bodies. It authenticates occupancy, not
        // which finite mass receives an impulse. Sweep the complete bounded
        // cohort before selecting the earliest physical contact.
        for(std::size_t i=0;i<boundary.owner_count;++i) {
            const auto& candidate=boundary.owners[i];const auto origin=candidate.transform.get_origin();
            const os::contact::Pose before{origin.x,origin.y,candidate.transform.get_rotation()};
            // Relative translation keeps the unit carrier fixed for the
            // shared conservative contact helper. No solver pose is changed.
            const os::contact::Pose after{before.x-delta.x,before.y-delta.y,before.angle};
            const auto current=nc::sweep(before,after,{candidate.mass.com_x,candidate.mass.com_y},
                std::span(candidate.shapes.data(),candidate.shape_count),start,budget);
            if(!current.valid)return refuse(current.initial_penetration?
                "native_contact_initial_penetration":"native_contact_sweep_capacity");
            if(!current.hit)continue;
            if(index==boundary.owner_count||current.fraction<hit.fraction) {
                if(index!=boundary.owner_count)other_contact_lower=std::min(other_contact_lower,hit.fraction_lower);
                index=i;hit=current;
            }else other_contact_lower=std::min(other_contact_lower,current.fraction_lower);
        }
        if(index==boundary.owner_count){++boundary.lifetime_mask_misses;return {OwnerContactDisposition::broad_phase_only,{},{},0};}
        if(!(hit.fraction<other_contact_lower))return refuse("native_contact_simultaneous_owners_require_coupled_response");
        if(request.second_mask && boundary.owners[index].mask!=request.mask_id &&
            boundary.owners[index].mask!=request.second_mask)
            return refuse("native_contact_unrelated_mask_pair");
        // The raster's last-clear cell is only a storage proposal. A rotating
        // owner's exact boundary can contact the unit carrier before that cell
        // centre (issue983 tower serial37 at tick82). Certify the retained
        // prefix against both native storage and every actual physical owner.
        const auto retained=clear_owner_prefix(request.source,request.destination,[&](m5_debris::Pos candidate) {
            if(world_->transient_obstacle_at(candidate.x,candidate.y))return false;
            const auto native=m5_debris::world_v2::finite_prefix(request.source,candidate,[&](m5_debris::Pos at) {
                return at!=request.source && (world_->stored_material(at.x,at.y)!=cybersand::Material::Empty ||
                    world_->transient_obstacle_at(at.x,at.y)!=0);
            });
            if(native.blocked || native.last!=candidate)return false;
            // Transit custody: retained at the anchor means the physical carrier
            // stays at its footprint (storage stays at the anchor); certify that box.
            const bool hold_footprint=transit_footprint && candidate==request.source;
            const os::contact::Vec advance=hold_footprint ? os::contact::Vec{0.0,0.0} :
                os::contact::Vec{candidate.x+.5-start.x,candidate.y+.5-start.y};
            for(std::size_t i=0;i<boundary.owner_count;++i) {
                const auto& peer=boundary.owners[i];const auto origin=peer.transform.get_origin();
                const os::contact::Pose first{origin.x,origin.y,peer.transform.get_rotation()};
                const os::contact::Pose last{first.x-advance.x,first.y-advance.y,first.angle};
                const auto swept=nc::sweep(first,last,{peer.mass.com_x,peer.mass.com_y},
                    std::span(peer.shapes.data(),peer.shape_count),start,budget);
                if(!swept.valid || swept.hit)return false;
            }
            return true;
        });
        if(!retained)return refuse(budget ? "native_contact_no_clear_lattice_prefix" : "native_contact_prefix_capacity");
        auto& owner=boundary.owners[index];
        const os::contact::Vec native_before{request.velocity.x*(60.0/256.0),
            (15*request.velocity.y+request.velocity_residual)/64.0};
        // Native placement retains the actual last clear lattice carrier.
        // Exchange impulse at that retained centre and disclose the separate
        // discrete placement contribution to orbital angular momentum.
        const os::contact::Vec center=transit_footprint && *retained==request.source ? start :
            os::contact::Vec{retained->x+.5,retained->y+.5};
        const std::array<os::contact::Vec,1> velocities{{native_before}};
        const auto response=nc::chain_response(owner.mass,owner.velocity,owner.world_com,center,hit.normal,velocities);
        if(!response.valid)return refuse("native_contact_response_invalid");
        const auto projected=native_before.x*hit.normal.x+native_before.y*hit.normal.y;
        const auto amount=response.common_normal_velocity-projected;
        const os::contact::Vec desired{native_before.x+amount*hit.normal.x,native_before.y+amount*hit.normal.y};
        if(!os::contact::finite(desired) || std::abs(desired.x)>480.0 || std::abs(desired.y)>480.0)
            return refuse("native_contact_unrepresentable_velocity");
        auto qx=std::llround(desired.x*(256.0/60.0));
        const auto vy15=std::llround(desired.y*64.0);
        auto qy=std::llround(double(vy15)/15.0);
        auto residual=static_cast<std::int8_t>(vy15-qy*15);
        if(qx < -m5_debris::speed_cap || qx>m5_debris::speed_cap ||
            std::abs(vy15)>m5_debris::speed_cap*15LL || std::abs(int(residual))>7)
            return refuse("native_contact_velocity_capacity");
        os::contact::Vec native_after{double(qx)*(60.0/256.0),double(15*qy+residual)/64.0};
        os::contact::Vec impulse{native_after.x-native_before.x,native_after.y-native_before.y};
        double torque=(center.x-owner.world_com.x)*impulse.y-(center.y-owner.world_com.y)*impulse.x;
        nc::Velocity unrounded{owner.velocity.x-impulse.x/owner.mass.mass,
            owner.velocity.y-impulse.y/owner.mass.mass,owner.velocity.angular-torque/owner.mass.inertia};
        nc::Velocity actual{static_cast<float>(unrounded.x),static_cast<float>(unrounded.y),static_cast<float>(unrounded.angular)};
        const std::array<os::contact::Vec,1> outgoing{{native_after}};
        auto energy=nc::energy_check(owner.mass,owner.velocity,unrounded,actual,velocities,outgoing);
        std::uint8_t corner=0;
        if(!energy.admissible && !shard_lab_->coordinator_->contact_arrest_enabled()) {
            // Single carrier: no inter-grain constraint. The physical normal
            // still gates body tension. Preserve the nearest successful path.
            const std::array<os::contact::Vec,1> targets{{desired}};
            const auto q=nc::quantize_chain_response(owner.mass,owner.velocity,owner.world_com,
                center,hit.normal,{1.,0.},velocities,targets);
            if(q.outcome==nc::QuantizationOutcome::Accepted) {
                corner=q.selected_candidate;
                qx=q.encoded[0].x;qy=q.encoded[0].y;residual=q.encoded[0].residual;
                native_after=q.velocities[0];impulse=q.impulse;torque=q.torque;
                unrounded=q.unrounded;actual=q.rigid;energy=q.energy;
            }
        }
        if(!energy.admissible) {
            // Opt-in jam response: the lattice cannot represent this reciprocal
            // impulse without energy gain; stop the grain instead (no impulse).
            if(shard_lab_->coordinator_->contact_arrest_enabled()) {
                OwnerContactDecision absorbed{};absorbed.disposition=OwnerContactDisposition::absorb;
                return absorbed;
            }
            return refuse("native_contact_quantized_energy");
        }
        if(boundary.next_receipt==UINT64_MAX || boundary.receipts.size()==boundary.receipts.capacity())
            return refuse("native_contact_receipt_capacity");
        ObjectShardM5State::NativeBoundary::Receipt receipt;
        receipt.id=boundary.next_receipt++;receipt.native_serial=request.serial;receipt.mask=owner.mask;
        receipt.broad_phase_mask=request.mask_id;receipt.owner=index;
        receipt.source=request.source;receipt.destination=*retained;receipt.raster_destination=request.destination;
        receipt.sweep_from_q=request.sweep_from_q;receipt.sweep_to_q=request.sweep_to_q;receipt.before_witness=request.witness;
        receipt.normal=hit.normal;receipt.fraction=hit.fraction;receipt.fraction_lower=hit.fraction_lower;receipt.probes=65536-budget;
        receipt.native_before=native_before;receipt.native_after=native_after;receipt.impulse=impulse;
        receipt.body_before=owner.velocity;receipt.body_after=actual;receipt.energy=energy;receipt.angular_impulse=torque;
        receipt.velocity_corner=corner;
        receipt.quantization_error=os::contact::magnitude(native_after.x-desired.x,native_after.y-desired.y);
        receipt.lattice_angular_change=(retained->x-request.source.x)*native_before.y-
            (retained->y-request.source.y)*native_before.x;
        boundary.pending_receipt=receipt;
        boundary.pending_decision={OwnerContactDisposition::resolve,{static_cast<int>(qx),static_cast<int>(qy)},residual,receipt.id,*retained,true,request.second_mask};
        boundary.pending=true;return boundary.pending_decision;
    }catch(...){if(object_shard_m5_){object_shard_m5_->native_boundary.held=true;object_shard_m5_->native_boundary.hold_reason="native_contact_exception";}return {};}
}

bool CyberNativeCellWorld::object_shard_m5_commit_native_contact(
        const m5_debris::world_v2::OwnerContactRequest& request,
        const m5_debris::world_v2::OwnerContactDecision& decision) noexcept {
    try {
        if(!object_shard_m5_ || !world_ || !Thread::is_main_thread() || !mechanical_owner())return false;
        auto& boundary=object_shard_m5_->native_boundary;
        if(!boundary.prepared || boundary.held || boundary.applied || decision.receipt==0)return false;
        if(decision.receipt==boundary.acknowledged_receipt)return !boundary.pending;
        const auto& staged=boundary.pending_decision;auto& receipt=boundary.pending_receipt;
        if(!boundary.pending || decision.verified_second_mask!=staged.verified_second_mask ||
            request.second_mask!=staged.verified_second_mask || decision.receipt!=staged.receipt || decision.velocity.x!=staged.velocity.x ||
            decision.velocity.y!=staged.velocity.y || decision.velocity_residual!=staged.velocity_residual ||
            !decision.destination_override || decision.destination!=staged.destination ||
            request.serial!=receipt.native_serial || request.mask_id!=receipt.broad_phase_mask ||
            request.source!=receipt.source || request.destination!=receipt.raster_destination || decision.destination!=receipt.destination ||
            request.witness!=receipt.before_witness || request.completed_tick!=boundary.tick ||
            world_->completed_tick_index()!=boundary.tick || receipt.owner>=boundary.owner_count ||
            boundary.receipts.size()==boundary.receipts.capacity() ||
            world_->transient_obstacle_at(receipt.destination.x,receipt.destination.y))return false;
        const auto at=receipt.destination;
        if(world_->stored_material(at.x,at.y)!=static_cast<cybersand::Material>(request.cell.material) ||
            world_->stored_state_a(at.x,at.y)!=request.cell.a || world_->stored_state_b(at.x,at.y)!=request.cell.b ||
            world_->stored_temperature(at.x,at.y)!=request.cell.temperature)return false;
        receipt.after_witness=world_->stored_mutation_witness(at.x,at.y);
        if(!receipt.after_witness.available())return false;
        auto& owner=boundary.owners[receipt.owner];owner.velocity=receipt.body_after;owner.changed=true;
        boundary.receipts.push_back(receipt);boundary.acknowledged_receipt=receipt.id;
        boundary.pending=false;++boundary.lifetime_contacts;
        if(receipt.velocity_corner)++boundary.lifetime_corner_contacts;
        if(receipt.destination!=receipt.raster_destination)++boundary.lifetime_placement_clamps;
        // Acknowledge retained reciprocal custody. Actual backend/native owner
        // ACK follows after World::tick; refusal retains this complete ledger.
        return true;
    }catch(...){if(object_shard_m5_)object_shard_m5_->native_boundary.held=true;return false;}
}

bool CyberNativeCellWorld::object_shard_m5_apply_native_contacts() {
    using namespace m5_bridge;
    if(!object_shard_m5_ || !object_shard_m5_->debris)return true;
    auto& boundary=object_shard_m5_->native_boundary;
    if(!boundary.prepared)return true;
    auto refuse=[&](const char* reason){boundary.held=true;boundary.hold_reason=reason;++boundary.lifetime_holds;return false;};
    if(!Thread::is_main_thread() || !mechanical_owner() || !shard_owner() || boundary.held || boundary.pending ||
        boundary.applied || world_->completed_tick_index()!=boundary.tick+1 || world_->is_tick_in_progress())
        return refuse("native_contact_completion_frontier");
    auto* server=PhysicsServer2D::get_singleton();if(!server)return refuse("native_contact_backend_missing");
    // Optional Wake sleeping load joins this same validated cohort write.
    object_shard_m5_stage_sleep_load_impulses();
    const auto proof=shard_lab_->coordinator_->m4_owner_readback();
    std::array<os::PoseSample,os::OwnerReadback::kBodySlots> before{},after{};
    std::array<os::MicrofragmentObservation,os::kMicrofragmentSlots> micro_before{},micro_after{};
    std::size_t full_count=0,micro_count=0;
    // OBJECTSHARD-SUPPORTED-REST-001 (opt-in): a sealed owner on immovable
    // matter absorbs a contact that only presses it into that support; it
    // stays asleep and the support carries the reaction. Debris custody is
    // unchanged; the receipt keeps its decided velocity as evidence.
    if(shard_lab_->coordinator_->supported_rest_mode()) {
        for(std::size_t i=0;i<boundary.owner_count;++i) {
            auto& owner=boundary.owners[i];if(!owner.changed)continue;
            const double bx=owner.compact_slot==UINT32_MAX?owner.full_before.vx:owner.compact_before.vx;
            const double by=owner.compact_slot==UINT32_MAX?owner.full_before.vy:owner.compact_before.vy;
            const double bw=owner.compact_slot==UINT32_MAX?owner.full_before.angular_velocity:owner.compact_before.angular_velocity;
            const bool asleep=owner.compact_slot==UINT32_MAX?owner.full_before.sleeping:owner.compact_before.sleeping;
            if(asleep && shard_lab_->coordinator_->absorb_rest_contact(owner.compact_slot,owner.full_before.shard,
                owner.velocity.x-bx,owner.velocity.y-by,owner.velocity.angular-bw)) owner.changed=false;
        }
    }
    // Validate the whole response cohort before its first velocity mutation.
    for(std::size_t i=0;i<boundary.owner_count;++i) {
        auto& owner=boundary.owners[i];if(!owner.changed)continue;
        const auto rid=owner.resource;
        if(!rid.is_valid() || server->body_get_space(rid)!=boundary.space ||
            server->body_get_mode(rid)!=PhysicsServer2D::BODY_MODE_RIGID ||
            Transform2D(server->body_get_state(rid,PhysicsServer2D::BODY_STATE_TRANSFORM))!=owner.transform)
            return refuse("native_contact_resource_changed_after_commit");
        double vx{},vy{},omega{};
        if(owner.compact_slot==UINT32_MAX) {
            const os::BodyView* current=nullptr;
            for(std::size_t j=0;j<proof.copied_count;++j)if(proof.bodies[j].shard==owner.full_before.shard)current=&proof.bodies[j];
            const auto* shard=shard_lab_->coordinator_->registry().find(owner.full_before.shard);
            auto* node=Object::cast_to<RigidBody2D>(ObjectDB::get_instance(owner.object));
            if(!current || current->pose!=owner.full_before || !shard || !node || node->get_rid()!=rid ||
                !bool(body(node,*shard,owner.full_before,false,boundary.space).get("verified",false)))
                return refuse("native_contact_full_owner_changed");
            vx=owner.full_before.vx;vy=owner.full_before.vy;omega=owner.full_before.angular_velocity;
        }else {
            const auto slots=shard_lab_->coordinator_->registry().microfragments();
            if(owner.compact_slot>=slots.size())return refuse("native_contact_compact_slot");
            const auto& micro=slots[owner.compact_slot];
            os::MicrofragmentInstallation actual;Dictionary observed;
            if(!micro.active || micro.observation!=owner.compact_before ||
                !micro_body(rid,micro.capture,boundary.space,true,actual,observed))return refuse("native_contact_compact_owner_changed");
            vx=owner.compact_before.vx;vy=owner.compact_before.vy;omega=owner.compact_before.angular_velocity;
        }
        const Vector2 velocity=server->body_get_state(rid,PhysicsServer2D::BODY_STATE_LINEAR_VELOCITY);
        if(velocity!=Vector2(vx,vy) || double(server->body_get_state(rid,PhysicsServer2D::BODY_STATE_ANGULAR_VELOCITY))!=omega)
            return refuse("native_contact_velocity_changed_before_exchange");
    }
    for(std::size_t i=0;i<boundary.owner_count;++i) {
        auto& owner=boundary.owners[i];if(!owner.changed)continue;
        const auto rid=owner.resource;
        server->body_set_state(rid,PhysicsServer2D::BODY_STATE_SLEEPING,false);
        server->body_set_state(rid,PhysicsServer2D::BODY_STATE_LINEAR_VELOCITY,Vector2(owner.velocity.x,owner.velocity.y));
        server->body_set_state(rid,PhysicsServer2D::BODY_STATE_ANGULAR_VELOCITY,owner.velocity.angular);
        owner.backend_applied=true;
        const Vector2 actual=server->body_get_state(rid,PhysicsServer2D::BODY_STATE_LINEAR_VELOCITY);
        const double angular=server->body_get_state(rid,PhysicsServer2D::BODY_STATE_ANGULAR_VELOCITY);
        if(actual!=Vector2(owner.velocity.x,owner.velocity.y) || angular!=owner.velocity.angular ||
            bool(server->body_get_state(rid,PhysicsServer2D::BODY_STATE_SLEEPING)) ||
            Transform2D(server->body_get_state(rid,PhysicsServer2D::BODY_STATE_TRANSFORM))!=owner.transform)
            return refuse("native_contact_backend_readback_partial_hold");
        if(owner.compact_slot==UINT32_MAX) {
            auto p=owner.full_before;p.vx=actual.x;p.vy=actual.y;p.angular_velocity=angular;p.sleeping=false;
            before[full_count]=owner.full_before;after[full_count++]=p;owner.full_after=p;
        }else {
            auto p=owner.compact_before;p.vx=actual.x;p.vy=actual.y;p.angular_velocity=angular;p.sleeping=false;
            micro_before[micro_count]=owner.compact_before;micro_after[micro_count++]=p;owner.compact_after=p;
        }
    }
    if(full_count||micro_count) {
        const auto result=shard_lab_->coordinator_->apply_native_boundary_response(
            std::span(before.data(),full_count),std::span(after.data(),full_count),
            std::span(micro_before.data(),micro_count),std::span(micro_after.data(),micro_count));
        if(result.outcome!=os::Outcome::Accepted)return refuse("native_contact_owner_acknowledgement_partial_hold");
    }
    boundary.applied=true;boundary.applied_tick=world_->completed_tick_index();return true;
}

Dictionary CyberNativeCellWorld::object_shard_m5_native_contact_status(bool full) const {
    using namespace m5_bridge;Dictionary result;
    if(!object_shard_m5_)return result;
    const auto& boundary=object_shard_m5_->native_boundary;
    result["contract"]="cybersand.m5.native-coherent-contact.v1";
    result["bound"]=boundary.bound;result["prepared"]=boundary.prepared;result["applied"]=boundary.applied;
    result["held"]=boundary.held;result["pending_reciprocal_receipt"]=boundary.pending;
    result["hold_reason"]=boundary.hold_reason?boundary.hold_reason:"";
    result["native_tick"]=number(boundary.tick);result["applied_tick"]=number(boundary.applied_tick);
    result["owners"]=int(boundary.owner_count);result["contacts"]=int(boundary.receipts.size());
    result["lifetime_contacts"]=number(boundary.lifetime_contacts);result["lifetime_holds"]=number(boundary.lifetime_holds);
    result["lifetime_mask_misses"]=number(boundary.lifetime_mask_misses);
    result["lifetime_corner_contacts"]=number(boundary.lifetime_corner_contacts);
    result["lifetime_placement_clamps"]=number(boundary.lifetime_placement_clamps);
    result["receipt_capacity"]=int(boundary.receipts.capacity());
    result["lifetime_refusals"]=number(boundary.lifetime_refusals);
    if(boundary.has_last_refused && world_) {
        // Recover the tied contact set of the refused sweep from the held
        // (unchanged) World: every blocking cell whose exact unit-square entry
        // equals the request's entry fraction.
        const auto& r=boundary.last_refused;Dictionary w;
        w["reason"]=boundary.last_refused_reason?boundary.last_refused_reason:"";
        w["native_tick"]=number(boundary.last_refused_tick);w["serial"]=number(r.serial);
        w["source"]=values({double(r.source.x),double(r.source.y)});
        w["destination"]=values({double(r.destination.x),double(r.destination.y)});
        w["blocker"]=values({double(r.blocker.x),double(r.blocker.y)});w["mask_id"]=int(r.mask_id);
        w["sweep_from_q"]=values({double(r.sweep_from_q.x),double(r.sweep_from_q.y)});
        w["sweep_to_q"]=values({double(r.sweep_to_q.x),double(r.sweep_to_q.y)});
        w["origin_q"]=values({double(r.origin_q.x),double(r.origin_q.y)});w["target_q"]=values({double(r.target_q.x),double(r.target_q.y)});
        w["entry_fraction"]=r.mask_entry_fraction;w["normal"]=values({r.normal_x,r.normal_y});
        w["point"]=values({r.point_x,r.point_y});
        w["velocity_q"]=values({double(r.velocity.x),double(r.velocity.y),double(r.velocity_residual)});
        w["incompatible_tie"]=r.incompatible_tie;w["single_owner_raster"]=r.single_owner_raster;w["second_mask"]=int(r.second_mask);
        Array tied;
        auto floor_q=[](int q){return q>=0?q/m5_debris::Q:-((-q+m5_debris::Q-1)/m5_debris::Q);};
        const auto b=r.sweep_from_q,e=r.sweep_to_q;
        for(int y=floor_q(std::min(b.y,e.y)-m5_debris::Q/2);y<=floor_q(std::max(b.y,e.y)+m5_debris::Q/2);++y)
            for(int x=floor_q(std::min(b.x,e.x)-m5_debris::Q/2);x<=floor_q(std::max(b.x,e.x)+m5_debris::Q/2);++x) {
                if(m5_debris::Pos{x,y}==r.source)continue;
                const auto mask=world_->transient_obstacle_at(x,y);
                const auto material=world_->stored_material(x,y);
                if(!mask && material==cybersand::Material::Empty)continue;
                const auto c=m5_debris::world_v2::unit_square_contact(b,e,{x,y});
                if(!c.intersects)continue;
                Dictionary cell;cell["cell"]=values({double(x),double(y)});cell["mask_id"]=int(mask);
                cell["material"]=int(material);cell["entry"]=c.entry.value();
                cell["normal"]=values({double(c.normal_x),double(c.normal_y)});cell["axis_tie"]=c.incompatible_tie;
                cell["tied_with_request"]=std::abs(c.entry.value()-r.mask_entry_fraction)<1e-12;
                cell["live_claim"]=object_shard_m5_->debris && object_shard_m5_->debris->has_motion_claim({x,y});
                tied.push_back(cell);
            }
        w["swept_blockers"]=tied;
        result["last_refusal"]=w;
    }
    result["receipt_memory_bytes"]=number(boundary.receipts.capacity()*sizeof(ObjectShardM5State::NativeBoundary::Receipt));
    result["fixed_state_bytes"]=number(sizeof(ObjectShardM5State::NativeBoundary));
    result["mass_contract"]="one structural unit per native cell, matching coherent unit-square mass";
    result["time_contract"]="one native interval; velocity-only reaction at its completed boundary";
    if(full) {
        Array rows;
        for(const auto& r:boundary.receipts) {
            Dictionary row;row["receipt"]=number(r.id);row["native_serial"]=number(r.native_serial);row["mask_id"]=int(r.mask);
            row["broad_phase_mask_id"]=int(r.broad_phase_mask);
            Array sweep_from; sweep_from.push_back(r.sweep_from_q.x); sweep_from.push_back(r.sweep_from_q.y);
            Array sweep_to; sweep_to.push_back(r.sweep_to_q.x); sweep_to.push_back(r.sweep_to_q.y);
            row["sweep_from_q"]=sweep_from;row["sweep_to_q"]=sweep_to;
            row["source"]=values({double(r.source.x),double(r.source.y)});row["destination"]=values({double(r.destination.x),double(r.destination.y)});
            row["raster_destination"]=values({double(r.raster_destination.x),double(r.raster_destination.y)});
            row["lattice_prefix_clamped"]=r.destination!=r.raster_destination;
            row["normal"]=values({r.normal.x,r.normal.y});row["fraction"]=r.fraction;row["fraction_lower"]=r.fraction_lower;
            row["sweep_probes"]=int(r.probes);row["native_before"]=values({r.native_before.x,r.native_before.y});
            row["native_after"]=values({r.native_after.x,r.native_after.y});
            row["body_before"]=values({r.body_before.x,r.body_before.y,r.body_before.angular});
            row["body_after"]=values({r.body_after.x,r.body_after.y,r.body_after.angular});
            row["native_impulse"]=values({r.impulse.x,r.impulse.y});row["angular_impulse"]=r.angular_impulse;
            row["energy_before"]=r.energy.before;row["energy_after"]=r.energy.after;
            row["unrounded_energy_after"]=r.energy.unrounded_after;row["backend_rounding_bound"]=r.energy.backend_rounding_bound;
            row["velocity_corner"]=int(r.velocity_corner);
            row["energy_numerical_bound"]=r.energy.numerical_bound;row["quantization_error"]=r.quantization_error;
            row["lattice_projection_angular_change"]=r.lattice_angular_change;
            row["claim_write_revision_before"]=number(r.before_witness.revision);
            row["claim_write_revision_after"]=number(r.after_witness.revision);rows.push_back(row);
        }
        result["receipts"]=rows;
    }
    return result;
}
// Opt-in diagnostic proof only: bound, full-body pair at one prepared segment.
// No load, contact response, seal, counter, or other native state is changed.
Dictionary CyberNativeCellWorld::object_shard_sealed_weight_shadow_pair(
        const Dictionary& identity,std::int64_t cargo_id,std::int64_t receiver_id) const {
    using namespace m5_bridge;
    namespace os=cybersand::object_shard;
    const auto refuse=[](const char* reason) {
        Dictionary d;d["accepted"]=false;d["reason"]=reason;return d;
    };
    if (!shard_owner() || !mechanical_owner() || mechanical_.phase!=MechanicalPhase::Prepared ||
        !mechanical_world_matches() || !mechanical_interval_detail::same_dictionary(identity,mechanical_identity(true)))
        return refuse("stale_prepared_segment");
    if (cargo_id<=0 || receiver_id<=0 || cargo_id==receiver_id)
        return refuse("invalid_distinct_pair");
    const auto& coordinator=*shard_lab_->coordinator_;
    if (coordinator.support_reaction_mode()!=1)
        return refuse("shadow_mode_required");
    if (!object_shard_m5_) return refuse("unbound_native_pair");
    const auto& boundary=object_shard_m5_->native_boundary;
    const auto proof=coordinator.m4_owner_readback();
    if (!boundary.bound || boundary.held || !boundary.space.is_valid() || !proof.world_available ||
        proof.paused || proof.quarantined || proof.truncated || proof.promotion_pending ||
        boundary.bound_tick!=proof.tick || proof.tick!=mechanical_.native_tick ||
        boundary.generation!=mechanical_.generation || boundary.native_generation!=mechanical_.native_generation ||
        boundary.world_incarnation!=proof.world_incarnation || proof.session!=mechanical_.shard_session)
        return refuse("unbound_native_pair");
    const os::RestCertificate* cert=nullptr;
    for (const auto& existing:coordinator.rest_certificates()) {
        if (!existing.active || !existing.sealed || existing.compact_slot!=UINT32_MAX ||
            existing.shard.id!=static_cast<std::uint64_t>(cargo_id)) continue;
        if (cert) return refuse("ambiguous_seal");
        cert=&existing;
    }
    if (!cert || cert->support.kind!=os::SupportKind::FullBody)
        return refuse("full_body_seal_required");
    if (cert->support.shard.id!=static_cast<std::uint64_t>(receiver_id))
        return refuse("support_identity");
    const auto witness=[&](const os::Handle& handle,bool cargo) -> Dictionary {
        for (std::size_t i=0;i<proof.copied_count;++i) {
            const auto& current=proof.bodies[i];
            if (!current.has_body || current.geometry_pending || current.shard!=handle) continue;
            if (cargo && (!current.pose.sleeping || cert->identity_a!=current.body_generation ||
                cert->identity_b!=current.pose.geometry_revision || cert->x!=current.pose.x ||
                cert->y!=current.pose.y || cert->rotation!=current.pose.rotation ||
                current.pose.vx!=0 || current.pose.vy!=0 || current.pose.angular_velocity!=0)) return {};
            const auto* shard=coordinator.registry().find(current.shard);
            if (!shard) return {};
            for (std::size_t j=0;j<boundary.binding_count;++j) {
                const auto& bind=boundary.bindings[j];
                if (bind.shard!=handle || bind.body_generation!=current.body_generation) continue;
                auto* node=Object::cast_to<RigidBody2D>(ObjectDB::get_instance(bind.object));
                if (!node || node->get_rid()!=bind.resource ||
                    !bool(body(node,*shard,current.pose,false,boundary.space).get("verified",false))) return {};
                Dictionary row;row["id"]=number(handle.id);row["session"]=number(handle.session);
                row["generation"]=number(handle.generation);row["body_generation"]=number(current.body_generation);
                row["geometry_revision"]=number(current.pose.geometry_revision);row["pose_serial"]=number(current.pose.pose_serial);
                row["object"]=number(bind.object);row["rid"]=number(bind.resource.get_id());
                row["space"]=number(boundary.space.get_id());row["mask"]=int(coordinator.body_occupancy_id(handle));
                row["mass"]=shard->geometry().mass.mass;row["sleeping"]=current.pose.sleeping;
                return row;
            }
        }
        return {};
    };
    const Dictionary cargo=witness(cert->shard,true),receiver=witness(cert->support.shard,false);
    if (cargo.is_empty() || receiver.is_empty() || cargo["rid"]==receiver["rid"] ||
        static_cast<int>(cargo["mask"])==0 || static_cast<int>(receiver["mask"])==0 ||
        cargo["mask"]==receiver["mask"])
        return refuse("full_body_binding_unverified");
    Dictionary result;result["accepted"]=true;result["diagnostic_only"]=true;
    result["identity"]=identity.duplicate();result["tick"]=number(proof.tick);
    result["seal_since"]=number(cert->since);result["cargo"]=cargo;result["receiver"]=receiver;
    result["contact"]=values({cert->contact_x,cert->contact_y,cert->normal_x,cert->normal_y});
    return result;
}
