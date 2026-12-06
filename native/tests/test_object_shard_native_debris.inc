// Actual World/Registry/Coordinator contract tests. Physical receipts remain
// SYNTHETIC here; the source-matched Godot/Rapier specimen is a separate gate.
Handle m5_native_debris_parent(Coordinator& c, Payload payload={Material::RedBrick}) {
    for (int y=20;y<23;++y) for (int x=20;x<27;++x)
        CHECK(c.edit(x,y,payload).outcome==Outcome::Accepted);
    const auto prepared=discover(c);CHECK(prepared.outcome==Outcome::Accepted);
    if (prepared.outcome!=Outcome::Accepted || !activate(c,prepared.shard)) return {};
    const auto* shard=c.registry().find(prepared.shard);
    const auto bounds=shard->bounds();
    for (int y=20;y<23;++y) {
        const auto at=static_cast<std::uint32_t>((y-bounds.y)*bounds.width+23-bounds.x);
        const auto* physical=CoordinatorTestAccess::body(c,prepared.shard);
        const ShardEditRequest cut{prepared.shard,c.next_transaction(),physical->body_generation,
            shard->geometry().revision,physical->pose.pose_serial,shard->material_revision(),at,
            shard->schedule(at).incarnation,shard->payload(at)};
        CHECK(c.erase_shard(cut).outcome==Outcome::Accepted);install_geometry(c);
    }
    CHECK(shard->counts().structural==18 && shard->geometry().islands==2);
    return prepared.shard;
}

void m5_native_debris_translation_preserves_exact_custody() {
    WorldConfig wc;wc.backend=SimulationBackend::SerialInPlace;wc.worker_threads=1;
    World owner(wc);const RectI64 domain{0,0,128,96};
    owner.reserve_region({-32,-32,192,160});owner.reserve_temperature_region({-32,-32,192,160});
    owner.set_simulation_region(domain);owner.configure_transient_obstacles(domain,true);(void)owner.tick();
    Coordinator c(owner,small_config());
    const auto parent=m5_native_debris_parent(c);if (!parent.id) return;
    const auto* shard=c.registry().find(parent);
    const auto initial_digest=shard->payload_digest();
    const auto initial_tick=owner.completed_tick_index();
    auto motion=next_poses(c);motion[0].x+=2.;motion[0].y+=1.;
    motion[0].vx=60.;motion[0].vy=-30.;motion[0].sleeping=false;
    CHECK(c.accept_motion(motion).outcome==Outcome::Accepted);
    const auto translating=CoordinatorTestAccess::body(c,parent)->pose;
    FragmentReservation token;
    CHECK(c.prepare_fragment_hold(parent,token)==Outcome::Unsupported);
    CHECK(c.registry().fragment_hold().stage==FragmentHoldStage::Empty);
    CHECK(shard->payload_digest()==initial_digest);
    auto source_stale=parent;++source_stale.generation;
    CHECK(c.prepare_native_debris_hold(source_stale,token)==Outcome::Stale);
    // Exact lattice admission refuses subcell projection, rotation and spin.
    for (int variant=0;variant<3;++variant) {
        auto changed=next_poses(c);
        if (variant==0) changed[0].x+=.25;
        if (variant==1) changed[0].rotation=.125;
        if (variant==2) changed[0].angular_velocity=.25;
        CHECK(c.accept_motion(changed).outcome==Outcome::Accepted);
        CHECK(c.prepare_native_debris_hold(parent,token)==Outcome::Unsupported);
        CHECK(c.registry().fragment_hold().stage==FragmentHoldStage::Empty);
        CHECK(shard->payload_digest()==initial_digest);
        auto restore=next_poses(c);const auto serial=restore[0].pose_serial;
        restore[0]=translating;restore[0].pose_serial=serial;
        CHECK(c.accept_motion(restore).outcome==Outcome::Accepted);
    }
    auto nonfinite=next_poses(c);nonfinite[0].vx=std::numeric_limits<double>::infinity();
    CHECK(c.accept_motion(nonfinite).outcome!=Outcome::Accepted);
    CHECK(shard->payload_digest()==initial_digest);
    CHECK(c.set_immutable_occupancy({}).outcome==Outcome::Accepted);
    FragmentCandidate candidate;
    CHECK(c.inspect_fragment(parent,candidate)==Outcome::Accepted);
    CHECK(candidate.capture.atoms.size()==9);
    CHECK(candidate.parent_pose.vx==60. && candidate.parent_pose.vy==-30.);
    CHECK(candidate.proposed_pose.vx==60. && candidate.proposed_pose.vy==-30.);
    CHECK(candidate.parent_pose.x!=candidate.capture.source_bounds.x);
    const auto before=owned_population(c,Material::RedBrick);
    FragmentReservation cancelled;
    CHECK(c.prepare_native_debris_hold(parent,cancelled)==Outcome::Accepted);
    CHECK(cancelled.destination==FragmentDestination::NativeDebris);
    CHECK(c.registry().fragment_hold().inventory().empty() && c.paused());
    CHECK(c.begin_owner_world_tick().outcome==Outcome::Fenced);
    CHECK(c.cancel_fragment_hold(cancelled)==Outcome::Cancelled);
    CHECK(c.prepare_native_debris_hold(parent,token)==Outcome::Accepted);
    CHECK(token.destination==FragmentDestination::NativeDebris && token.generation>cancelled.generation);
    FragmentPhysicalReceipt frozen{token,FragmentPhysicalKind::SourceFrozen,19,initial_tick,
        shard->payload_digest(),shard->geometry().mask_digest,shard->geometry().shape_digest,candidate.parent_pose};
    auto forged=frozen;forged.reservation.destination=FragmentDestination::ReferenceHold;
    CHECK(c.acknowledge_fragment_hold(forged)==Outcome::Stale);
    CHECK(c.registry().fragment_hold().inventory().empty());
    CHECK(c.acknowledge_fragment_hold(frozen)==Outcome::Accepted);
    CHECK(c.acknowledge_fragment_hold(frozen)==Outcome::Accepted);
    CHECK(c.registry().fragment_hold().inventory().size()==9 && shard->counts().structural==9);
    CHECK(owned_population(c,Material::RedBrick)==before);
    CHECK(c.cancel_fragment_hold(token)==Outcome::Fenced);
    auto installed_pose=CoordinatorTestAccess::body(c,parent)->pose;
    installed_pose.geometry_revision=shard->geometry().revision;
    FragmentPhysicalReceipt installed{token,FragmentPhysicalKind::SourceGeometryInstalled,19,initial_tick,
        shard->payload_digest(),shard->geometry().mask_digest,shard->geometry().shape_digest,installed_pose};
    CHECK(c.acknowledge_fragment_hold(installed)==Outcome::Accepted);
    CHECK(c.registry().fragment_hold().stage==FragmentHoldStage::Complete && c.paused());
    CHECK(c.begin_owner_world_tick().outcome==Outcome::Fenced);
    CHECK(c.accept_motion(next_poses(c)).outcome==Outcome::Fenced);
    CHECK(c.edit(80,80,{Material::RedBrick}).outcome==Outcome::Fenced);
    CHECK(owner.completed_tick_index()==initial_tick);
    CHECK(installed_pose.vx==candidate.parent_pose.vx && installed_pose.vy==candidate.parent_pose.vy);
    check_population_balance(c);

    // An erroneous external edit after debit cannot erase held custody. The
    // exact occupied destination refuses; after explicit removal the same
    // committed transaction completes forward without a second source debit.
    const auto& first=candidate.capture.atoms.front();
    const auto x=static_cast<std::int64_t>(candidate.parent_pose.x)+first.source_index%candidate.capture.source_bounds.width;
    const auto y=static_cast<std::int64_t>(candidate.parent_pose.y)+first.source_index/candidate.capture.source_bounds.width;
    const Payload empty{Material::Empty,0,0,200},brick{Material::RedBrick,0,0,200};
    const auto witness=owner.stored_mutation_witness(x,y);
    auto stale_token=token;++stale_token.transaction;
    CHECK(c.diagnostic_obstruction_edit_v3(stale_token,first.source_index,witness,empty,brick).outcome==Outcome::Stale);
    auto stale_witness=witness;++stale_witness.revision;
    CHECK(c.diagnostic_obstruction_edit_v3(token,first.source_index,stale_witness,empty,brick).outcome==Outcome::Stale);
    CHECK(c.diagnostic_obstruction_edit_v3(token,UINT32_MAX,witness,empty,brick).outcome==Outcome::Stale);
    CHECK(c.diagnostic_obstruction_edit_v3(token,first.source_index,witness,empty,{Material::Wall}).outcome==Outcome::Unsupported);
    CHECK(c.diagnostic_obstruction_edit_v3(token,first.source_index,witness,empty,brick).outcome==Outcome::Accepted);
    CHECK(owned_population(c,Material::RedBrick)==before+1);check_population_balance(c);
    CHECK(c.diagnostic_obstruction_edit_v3(token,first.source_index,witness,empty,brick).outcome==Outcome::Stale);
    const auto& second=candidate.capture.atoms[1];
    const auto second_x=static_cast<std::int64_t>(candidate.parent_pose.x)+second.source_index%candidate.capture.source_bounds.width;
    const auto second_y=static_cast<std::int64_t>(candidate.parent_pose.y)+second.source_index/candidate.capture.source_bounds.width;
    CHECK(c.diagnostic_obstruction_edit_v3(token,second.source_index,owner.stored_mutation_witness(second_x,second_y),empty,brick).outcome==Outcome::Stale);
    FragmentPlacementReservation placement;
    CHECK(c.prepare_fragment_placement(token,placement)==Outcome::DestinationUnavailable);
    CHECK(c.registry().fragment_hold().inventory().size()==9 && c.paused());
    CHECK(c.edit(x,y,empty).outcome==Outcome::Fenced);
    CHECK(c.diagnostic_obstruction_edit_v3(token,first.source_index,owner.stored_mutation_witness(x,y),brick,empty).outcome==Outcome::Accepted);
    CHECK(c.diagnostic_obstruction_edit_v3(token,first.source_index,owner.stored_mutation_witness(x,y),brick,empty).outcome==Outcome::Stale);
    CHECK(owned_population(c,Material::RedBrick)==before);check_population_balance(c);
    CHECK(c.prepare_fragment_placement(token,placement)==Outcome::Accepted);
    CHECK(placement.completed_tick==initial_tick && c.paused());
    auto stale_placement=placement;++stale_placement.source.world_incarnation;
    CHECK(c.commit_fragment_placement(stale_placement)==Outcome::Stale);
    CHECK(c.commit_fragment_placement(placement)==Outcome::Accepted);
    CHECK(c.commit_fragment_placement(placement)==Outcome::Accepted);
    CHECK(c.registry().fragment_hold().inventory().empty());
    CHECK(c.registry().fragment_hold().world_credited_atoms==9);
    CHECK(c.begin_owner_world_tick().outcome==Outcome::Fenced);
    for (const auto& atom:candidate.capture.atoms) {
        const auto wx=static_cast<std::int64_t>(candidate.parent_pose.x)+atom.source_index%candidate.capture.source_bounds.width;
        const auto wy=static_cast<std::int64_t>(candidate.parent_pose.y)+atom.source_index/candidate.capture.source_bounds.width;
        CHECK(c.inspect_world(wx,wy)==atom.payload);
        CHECK(!owner.transient_obstacle_at(wx,wy));
        CHECK(!shard->occupied(atom.source_index));
    }
    CHECK(owned_population(c,Material::RedBrick)==before);
    const auto terrain=c.fragment_placement_terrain();
    CHECK(!terrain.empty());
    CHECK(c.acknowledge_fragment_placement(placement,{})==Outcome::Stale);
    CHECK(c.acknowledge_fragment_placement(placement,terrain)==Outcome::Accepted);
    CHECK(c.registry().fragment_hold().stage==FragmentHoldStage::Empty && !c.paused());
    CHECK(c.m4_owner_readback().active_count==1 && owner.completed_tick_index()==initial_tick);
    check_population_balance(c);
    CHECK(c.begin_owner_world_tick().outcome==Outcome::Accepted);
    (void)owner.tick();CHECK(c.after_owner_world_tick().outcome==Outcome::Accepted);
    CHECK(owner.completed_tick_index()==initial_tick+1);
    CHECK(owned_population(c,Material::RedBrick)==before);
    check_population_balance(c);
    std::printf("M5_NATIVE_TRANSLATION exact_credit=9 retained=9 vx=60 vy=-30 native_ticks=1 physical_receipts=SYNTHETIC\n");
}

void m5_native_debris_state_and_material_refusals() {
    const std::array<Payload,4> unsupported{{{Material::PaintedSteel,0,0,200},
        {Material::RedBrick,1,0,200},{Material::RedBrick,0,1,200},{Material::RedBrick,0,0,201}}};
    for (const auto payload:unsupported) {
        WorldConfig wc;wc.backend=SimulationBackend::SerialInPlace;wc.worker_threads=1;
        World owner(wc);const RectI64 domain{0,0,128,96};
        owner.reserve_region({-32,-32,192,160});owner.reserve_temperature_region({-32,-32,192,160});
        owner.set_simulation_region(domain);owner.configure_transient_obstacles(domain,true);(void)owner.tick();
        Coordinator c(owner,small_config());
        const auto parent=m5_native_debris_parent(c,payload);if (!parent.id) continue;
        const auto* source=c.registry().find(parent);
        const auto digest=source->payload_digest();
        CHECK(c.set_immutable_occupancy({}).outcome==Outcome::Accepted);
        FragmentReservation refused;
        CHECK(c.prepare_native_debris_hold(parent,refused)==Outcome::Unsupported);
        CHECK(source->payload_digest()==digest && c.registry().fragment_hold().stage==FragmentHoldStage::Empty);
        check_population_balance(c);
    }
}

Handle m5_partial_native_reservation(Coordinator& c,World& owner,bool native,
        FragmentCandidate& candidate,FragmentPlacementReservation& placement) {
    const auto parent=m5_native_debris_parent(c);if (!parent.id) return {};
    const auto* shard=c.registry().find(parent);
    CHECK(c.set_immutable_occupancy({}).outcome==Outcome::Accepted);
    CHECK(c.inspect_fragment(parent,candidate)==Outcome::Accepted);
    FragmentReservation token;
    CHECK((native ? c.prepare_native_debris_hold(parent,token) : c.prepare_fragment_hold(parent,token))==Outcome::Accepted);
    const auto tick=owner.completed_tick_index();
    FragmentPhysicalReceipt frozen{token,FragmentPhysicalKind::SourceFrozen,29,tick,
        shard->payload_digest(),shard->geometry().mask_digest,shard->geometry().shape_digest,candidate.parent_pose};
    CHECK(c.acknowledge_fragment_hold(frozen)==Outcome::Accepted);
    auto pose=CoordinatorTestAccess::body(c,parent)->pose;pose.geometry_revision=shard->geometry().revision;
    FragmentPhysicalReceipt installed{token,FragmentPhysicalKind::SourceGeometryInstalled,29,tick,
        shard->payload_digest(),shard->geometry().mask_digest,shard->geometry().shape_digest,pose};
    CHECK(c.acknowledge_fragment_hold(installed)==Outcome::Accepted);
    CHECK(c.prepare_fragment_placement(token,placement)==Outcome::Accepted);
    return parent;
}

void m5_partial_native_prefix_custody_and_forward_completion() {
    for (const bool native:{false,true}) {
        WorldConfig wc;wc.backend=SimulationBackend::SerialInPlace;wc.worker_threads=1;
        World owner(wc);const RectI64 domain{0,0,128,96};
        owner.reserve_region({-32,-32,192,160});owner.reserve_temperature_region({-32,-32,192,160});
        owner.set_simulation_region(domain);owner.configure_transient_obstacles(domain,true);(void)owner.tick();
        Coordinator c(owner,small_config());FragmentCandidate candidate;FragmentPlacementReservation placement;
        const auto parent=m5_partial_native_reservation(c,owner,native,candidate,placement);
        if (!parent.id) continue;
        const auto* shard=c.registry().find(parent);const auto total=owned_population(c,Material::RedBrick);
        const auto tick=owner.completed_tick_index();const auto first_revision=c.world_material_revision();
        FragmentPlacementProgress progress;
        CHECK(c.advance_fragment_placement(placement,0,0,progress)==Outcome::Invalid);
        CHECK(progress.credited_before==0 && progress.credited_after==0 && progress.total_atoms==9);
        CHECK(c.advance_fragment_placement(placement,1,3,progress)==Outcome::Stale);
        CHECK(c.world_material_revision()==first_revision && c.registry().fragment_hold().inventory().size()==9);
        auto wrong=placement;++wrong.watch_incarnation;
        CHECK(c.advance_fragment_placement(wrong,0,3,progress)==Outcome::Stale);
        CHECK(progress.placement_transaction==0 && progress.total_atoms==0);
        CHECK(c.advance_fragment_placement(placement,0,3,progress)==Outcome::Accepted);
        CHECK(progress.placement_transaction==placement.transaction && progress.completed_tick==tick &&
            progress.watch_revision==c.world_material_revision() && progress.credited_before==0 &&
            progress.credited_after==3 && progress.total_atoms==9 && !progress.world_committed);
        const auto known_revision=c.world_material_revision();
        const auto& hold=c.registry().fragment_hold();
        CHECK(hold.world_credited_atoms==3 && hold.committed_atoms==9 && hold.inventory().size()==6);
        CHECK(shard->counts().structural==9 && c.paused() && !c.can_detach());
        CHECK(c.fragment_placement_terrain().empty());
        for (std::size_t i=0;i<candidate.capture.atoms.size();++i) {
            const auto& atom=candidate.capture.atoms[i];
            const auto x=static_cast<std::int64_t>(candidate.parent_pose.x)+atom.source_index%candidate.capture.source_bounds.width;
            const auto y=static_cast<std::int64_t>(candidate.parent_pose.y)+atom.source_index/candidate.capture.source_bounds.width;
            CHECK(c.inspect_world(x,y)==(i<3 ? atom.payload : empty()));
            CHECK(!shard->occupied(atom.source_index));
            if (i>=3) {
                const auto& held=hold.inventory()[i-3];
                CHECK(held.source_index==atom.source_index && held.local_index==atom.local_index &&
                    held.payload==atom.payload && held.role==atom.role &&
                    held.schedule.birth_tick==atom.schedule.birth_tick &&
                    held.schedule.next_due_tick==atom.schedule.next_due_tick && held.schedule.incarnation==atom.schedule.incarnation);
            }
        }
        CHECK(owned_population(c,Material::RedBrick)==total);check_population_balance(c);
        // snapshot() may refresh derived terrain; it cannot credit the suffix
        // or provide the final placement's physical-installation receipt list.
        (void)c.snapshot();CHECK(c.fragment_placement_terrain().empty());
        CHECK(c.world_material_revision()==known_revision);
        CHECK(c.begin_owner_world_tick().outcome==Outcome::Fenced);
        CHECK(c.accept_motion(next_poses(c)).outcome==Outcome::Fenced);
        CHECK(c.edit(80,80,{Material::RedBrick}).outcome==Outcome::Fenced);
        CHECK(c.cancel_fragment_placement(placement)==Outcome::Fenced);
        CHECK(c.cancel_fragment_hold(placement.source)==Outcome::Fenced);
        FragmentPlacementReservation competing;
        CHECK(c.prepare_fragment_placement(placement.source,competing)==Outcome::Busy);
        CHECK(c.acknowledge_fragment_placement(placement,{})==Outcome::Stale);
        CHECK(c.advance_fragment_placement(placement,0,3,progress)==Outcome::Stale);
        CHECK(progress.credited_before==3 && progress.credited_after==3 && !progress.world_committed &&
            progress.watch_revision==known_revision && c.world_material_revision()==known_revision);
        CHECK(owner.completed_tick_index()==tick && hold.inventory().size()==6);
        CHECK(c.advance_fragment_placement(placement,3,2,progress)==Outcome::Accepted);
        CHECK(progress.credited_before==3 && progress.credited_after==5 && !progress.world_committed);
        CHECK(hold.inventory().size()==4 && owned_population(c,Material::RedBrick)==total);
        check_population_balance(c);
        // The legacy full operation now completes only the known remaining
        // suffix and retains its historical idempotent complete behavior.
        CHECK(c.commit_fragment_placement(placement)==Outcome::Accepted);
        CHECK(hold.world_credited_atoms==9 && hold.inventory().empty());
        CHECK(c.advance_fragment_placement(placement,5,4,progress)==Outcome::Stale);
        CHECK(progress.credited_before==9 && progress.credited_after==9 && progress.world_committed);
        CHECK(c.advance_fragment_placement(placement,9,1,progress)==Outcome::Accepted);
        CHECK(c.commit_fragment_placement(placement)==Outcome::Accepted);
        const auto terrain=c.fragment_placement_terrain();CHECK(!terrain.empty());
        CHECK(c.acknowledge_fragment_placement(placement,terrain)==Outcome::Accepted);
        CHECK(c.registry().fragment_hold().stage==FragmentHoldStage::Empty && !c.paused());
        CHECK(c.advance_fragment_placement(placement,9,1,progress)==Outcome::Accepted);
        CHECK(progress.credited_before==9 && progress.credited_after==9 && progress.world_committed);
        CHECK(c.commit_fragment_placement(placement)==Outcome::Accepted);
        CHECK(owned_population(c,Material::RedBrick)==total && owner.completed_tick_index()==tick);
        check_population_balance(c);
        CHECK(c.begin_owner_world_tick().outcome==Outcome::Accepted);
        (void)owner.tick();CHECK(c.after_owner_world_tick().outcome==Outcome::Accepted);
        CHECK(owner.completed_tick_index()==tick+1 && owned_population(c,Material::RedBrick)==total);
        check_population_balance(c);
    }
    std::printf("M5_PARTIAL_NATIVE_CREDIT prefixes=3,5,9 destinations=reference,native custody=exact physical_receipts=SYNTHETIC\n");
}

void m5_partial_native_prefix_refuses_mutation() {
    for (int variant=0;variant<6;++variant) {
        WorldConfig wc;wc.backend=SimulationBackend::SerialInPlace;wc.worker_threads=1;
        World owner(wc);const RectI64 domain{0,0,128,96};
        owner.reserve_region({-32,-32,192,160});owner.reserve_temperature_region({-32,-32,192,160});
        owner.set_simulation_region(domain);owner.configure_transient_obstacles(domain,true);(void)owner.tick();
        Coordinator c(owner,small_config());FragmentCandidate candidate;FragmentPlacementReservation placement;
        const auto parent=m5_partial_native_reservation(c,owner,true,candidate,placement);
        if (!parent.id) continue;
        FragmentPlacementProgress progress;
        CHECK(c.advance_fragment_placement(placement,0,3,progress)==Outcome::Accepted);
        if (variant<=2) {
            const auto& atom=candidate.capture.atoms[variant==1 ? 3 : 0];
            const auto x=static_cast<std::int64_t>(candidate.parent_pose.x)+atom.source_index%candidate.capture.source_bounds.width;
            const auto y=static_cast<std::int64_t>(candidate.parent_pose.y)+atom.source_index/candidate.capture.source_bounds.width;
            if (variant==0) {
                CHECK(owner.set_cell_state(x,y,Material::Empty,0,0));
                CHECK(owner.set_cell_state(x,y,Material::RedBrick,0,0));
                CHECK(c.inspect_world(x,y)==atom.payload); // Credited identical-payload ABA.
            } else if (variant==1) {
                CHECK(owner.set_cell_state(x,y,Material::RedBrick,0,0));
                CHECK(owner.set_cell_state(x,y,Material::Empty,0,0));
                CHECK(c.inspect_world(x,y)==empty()); // Uncredited empty ABA.
            } else CHECK(owner.set_cell_state(80,80,Material::Sand,0,0));
        } else if (variant==3) {
            auto* shard=CoordinatorTestAccess::registry(c).find(parent);
            std::uint32_t at=0;while (at<shard->area() && !shard->occupied(at)) ++at;
            CHECK(at<shard->area());const auto payload=shard->payload(at);const auto due=shard->schedule(at).next_due_tick;
            const auto digest=shard->payload_digest();auto changed=payload;++changed.state_a;
            CHECK(shard->set_cell(at,changed,Role::Structural,owner.completed_tick_index())==Outcome::Accepted);
            CHECK(shard->set_cell(at,payload,Role::Structural,owner.completed_tick_index())==Outcome::Accepted);
            CHECK(shard->set_due(at,due)==Outcome::Accepted);
            CHECK(shard->payload_digest()==digest); // Source revision catches equal tuples/schedule.
        } else if (variant==4) ++CoordinatorTestAccess::body(c,parent)->pose.pose_serial;
        else (void)owner.tick(); // Erroneous external owner bypass, never an admitted interval.
        const auto before=c.world_material_revision();
        CHECK(c.advance_fragment_placement(placement,3,2,progress)==Outcome::Stale);
        CHECK(progress.credited_before==3 && progress.credited_after==3 && !progress.world_committed);
        CHECK(progress.watch_revision==before);
        CHECK(c.world_material_revision()==before && c.registry().fragment_hold().inventory().size()==6);
        CHECK(c.registry().fragment_hold().world_credited_atoms==3 && c.paused());
        CHECK(c.cancel_fragment_placement(placement)==Outcome::Fenced);
        CHECK(c.acknowledge_fragment_placement(placement,{})==Outcome::Stale);
    }
    std::printf("M5_PARTIAL_NATIVE_REFUSAL controls=6 credited_prefix=3 held_suffix=6 physical_receipts=SYNTHETIC\n");
}
