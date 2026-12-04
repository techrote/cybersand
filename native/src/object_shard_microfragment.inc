// Included by object_shard_coordinator.cpp inside cybersand::object_shard.
// One Registry, one transient composer, and no physical stepping live here.

Outcome Registry::credit_microfragment(const MicrofragmentInstallation& installation) noexcept {
    auto& hold=fragment_hold_;
    if (microfragment_.active) return Outcome::Capacity;
    if (hold.stage!=FragmentHoldStage::Complete || hold.reservation!=installation.reservation ||
        hold.reservation.destination!=FragmentDestination::Microfragment ||
        hold.committed_atoms!=hold.capture.atoms.size() || hold.world_credited_atoms ||
        !microfragment_detail::exact_geometry(hold.capture,installation))
        return Outcome::Stale;
    // All fallible physical/mask validation precedes this noexcept vector move.
    // The same atoms cease held custody exactly as micro custody becomes live.
    microfragment_.installed=installation;
    microfragment_.observation=installation.observation;
    microfragment_.completed_native_tick=installation.observation.completed_tick;
    microfragment_.last_completed_physics_step=installation.observation.physics_step;
    microfragment_.segments_since_tick=0;
    microfragment_.capture=std::move(hold.capture);
    microfragment_.active=true;
    hold={};
    peak_retained_bytes_=std::max(peak_retained_bytes_,memory_usage().retained_bytes);
    return Outcome::Accepted;
}

Outcome Coordinator::microfragment_domain() const {
    if (!attached_ || !world_) return Outcome::Unsupported;
    if (world_->has_failed() || world_->is_tick_in_progress() ||
        world_->object_shard_mutations_->exhausted()) return Outcome::Fenced;
    // This first compact slot has no chemistry/thermal adapter. Explicitly
    // refuse other material laws before their next semantic interval; do not
    // suppress their chemistry while claiming participation.
    const auto quantities=world_->quantity_ledger();
    for (std::size_t m=1;m<kQuantityMaterialSlots;++m)
        if (m!=static_cast<std::uint8_t>(Material::Wall) &&
            m!=static_cast<std::uint8_t>(Material::RedBrick) &&
            quantities.material_cells[m]) return Outcome::Unsupported;
    const auto bounds=config_.world_bounds;
    for (std::int64_t y=bounds.y;y<bounds.y+bounds.height;++y)
        for (std::int64_t x=bounds.x;x<bounds.x+bounds.width;++x) {
            const auto value=inspect_world(x,y);
            if (value.material==Material::Empty) continue;
            if ((value.material!=Material::Wall && value.material!=Material::RedBrick) ||
                value.state_a || value.state_b || value.temperature!=200)
                return Outcome::Unsupported;
        }
    for (const auto& shard:registry_.shards()) if (shard.owns_inventory())
        for (std::size_t at=0;at<shard.area();++at) if (shard.occupied(at)) {
            const auto value=shard.payload(at);
            if (shard.role(at)!=Role::Structural || value.material!=Material::RedBrick ||
                value.state_a || value.state_b || value.temperature!=200)
                return Outcome::Unsupported;
        }
    for (const auto& atom:registry_.fragment_hold().inventory())
        if (atom.role!=Role::Structural || atom.payload.material!=Material::RedBrick ||
            atom.payload.state_a || atom.payload.state_b || atom.payload.temperature!=200)
            return Outcome::Unsupported;
    return Outcome::Accepted;
}

Outcome Coordinator::prepare_microfragment_hold(Handle parent_handle,FragmentReservation& result) {
    result={};
    if (registry_.microfragment_.active || registry_.fragment_hold_.stage!=FragmentHoldStage::Empty)
        return Outcome::Capacity;
    if (next_transaction_==std::numeric_limits<std::uint64_t>::max())
        return Outcome::GenerationExhausted;
    FragmentCandidate candidate;
    const auto captured=inspect_fragment(parent_handle,candidate);
    if (captured!=Outcome::Accepted) return captured;
    const auto domain=microfragment_domain();
    if (domain!=Outcome::Accepted) return domain;
    std::array<Rect,kMicrofragmentShapes> rectangles{};
    std::uint32_t rectangle_count{};
    const auto geometry=microfragment_detail::cover(candidate.capture,rectangles,rectangle_count);
    if (geometry!=Outcome::Accepted) return geometry;
    for (const auto& cell:immutable_occupancy_)
        if (cell.body_id==kMicrofragmentBodyId) return Outcome::Capacity;
    if (pending_conflict(config_.world_bounds)) return Outcome::PendingEvent;
    for (const auto& fence:ingress_fences_)
        if (fence.shard_id==parent_handle.id) return Outcome::PendingEvent;
    for (const auto& exposure:exposures_)
        if (exposure.shard==parent_handle && !exposure.consumed &&
            exposure.expiry_tick>=candidate.capture.captured_tick) return Outcome::PendingEvent;
    if (!world_->transient_composition_current(candidate.composition)) return Outcome::Stale;
    // These bounded buffers are reserved before source debit. The combined
    // mask cannot exceed the already configured World occupancy capacity.
    micro_occupancy_.reserve(kMicrofragmentAtoms*9U);
    micro_composed_immutable_.reserve(immutable_occupancy_.capacity());
    MicrofragmentObservation proposed;
    proposed.x=candidate.proposed_pose.x;proposed.y=candidate.proposed_pose.y;
    proposed.rotation=candidate.proposed_pose.rotation;
    proposed.vx=candidate.proposed_pose.vx;proposed.vy=candidate.proposed_pose.vy;
    proposed.angular_velocity=candidate.proposed_pose.angular_velocity;
    const auto projected=build_microfragment_mask(candidate.capture,proposed);
    micro_occupancy_.clear();micro_composed_immutable_.clear();
    if (projected!=Outcome::Accepted) return projected;
    const auto reserved=registry_.reserve_fragment_hold(std::move(candidate.capture),next_transaction_,
        candidate.composition.revision,candidate.composition.world_token,result,FragmentDestination::Microfragment);
    if (reserved!=Outcome::Accepted) return reserved;
    ++next_transaction_;
    fragment_hold_barrier_={};
    fragment_hold_barrier_.source_pose=candidate.parent_pose;
    fragment_hold_barrier_.destination_pose=candidate.proposed_pose;
    fragment_hold_barrier_.composition=candidate.composition;
    fragment_hold_barrier_.watch_incarnation=candidate.watch_incarnation;
    fragment_hold_barrier_.watch_revision=candidate.watch_revision;
    return Outcome::Accepted;
}

std::span<const World::TransientCompositionCell>
Coordinator::effective_immutable_occupancy() const noexcept {
    return micro_occupancy_.empty()
        ? std::span<const World::TransientCompositionCell>{immutable_occupancy_}
        : std::span<const World::TransientCompositionCell>{micro_composed_immutable_};
}

Outcome Coordinator::build_microfragment_mask(const FragmentCapture& capture,
        const MicrofragmentObservation& observation) {
    if (!microfragment_detail::eligible(capture) || !microfragment_detail::finite(observation))
        return Outcome::Unsupported;
    const auto bounds=config_.world_bounds;
    // Bound floating-to-integer conversion before floor/cast, including hostile
    // finite values. The occupied projection must remain entirely resident.
    if (observation.x<static_cast<double>(bounds.x)-65536.0 ||
        observation.y<static_cast<double>(bounds.y)-65536.0 ||
        observation.x>static_cast<double>(bounds.x)+bounds.width+65536.0 ||
        observation.y>static_cast<double>(bounds.y)+bounds.height+65536.0)
        return Outcome::NotResident;
    const auto cosine=std::cos(observation.rotation),sine=std::sin(observation.rotation);
    const auto half=(std::abs(cosine)+std::abs(sine))*.5;
    std::size_t count=0;
    for (const auto& atom:capture.atoms) {
        const auto lx=static_cast<double>(atom.local_index%capture.bounds.width)+.5;
        const auto ly=static_cast<double>(atom.local_index/capture.bounds.width)+.5;
        const auto cx=observation.x+cosine*lx-sine*ly;
        const auto cy=observation.y+sine*lx+cosine*ly;
        const auto minx=static_cast<std::int64_t>(std::floor(cx-half));
        const auto maxx=static_cast<std::int64_t>(std::floor(cx+half));
        const auto miny=static_cast<std::int64_t>(std::floor(cy-half));
        const auto maxy=static_cast<std::int64_t>(std::floor(cy+half));
        for (auto y=miny;y<=maxy;++y) for (auto x=minx;x<=maxx;++x) {
            const auto dx=static_cast<double>(x)+.5-cx,dy=static_cast<double>(y)+.5-cy;
            // Same conservative unit-square SAT as ordinary shard masks.
            if (std::abs(dx)>=half+.5-1e-9 || std::abs(dy)>=half+.5-1e-9 ||
                std::abs(dx*cosine+dy*sine)>=half+.5-1e-9 ||
                std::abs(-dx*sine+dy*cosine)>=half+.5-1e-9) continue;
            if (!resident(x,y)) return Outcome::NotResident;
            if (count==micro_mask_scratch_.size()) return Outcome::Capacity;
            micro_mask_scratch_[count++]={x,y,kMicrofragmentBodyId};
        }
    }
    const auto row_order=[](const auto& a,const auto& b) {
        return std::pair{a.y,a.x}<std::pair{b.y,b.x};
    };
    std::sort(micro_mask_scratch_.begin(),micro_mask_scratch_.begin()+static_cast<std::ptrdiff_t>(count),row_order);
    const auto end=std::unique(micro_mask_scratch_.begin(),
        micro_mask_scratch_.begin()+static_cast<std::ptrdiff_t>(count),
        [](const auto& a,const auto& b){return a.x==b.x && a.y==b.y;});
    const auto unique=static_cast<std::size_t>(end-micro_mask_scratch_.begin());
    if (unique>micro_occupancy_.capacity()) return Outcome::Capacity;
    micro_occupancy_.assign(micro_mask_scratch_.begin(),end);
    return Outcome::Accepted;
}

Outcome Coordinator::merge_microfragment_occupancy() {
    micro_composed_immutable_.clear();
    if (micro_occupancy_.empty()) return Outcome::Accepted;
    for (const auto& cell:immutable_occupancy_)
        if (cell.body_id==kMicrofragmentBodyId) return Outcome::Capacity;
    std::size_t base=0,micro=0;
    while (base<immutable_occupancy_.size() || micro<micro_occupancy_.size()) {
        if (micro_composed_immutable_.size()==micro_composed_immutable_.capacity())
            return Outcome::Capacity;
        if (micro==micro_occupancy_.size()) {
            micro_composed_immutable_.push_back(immutable_occupancy_[base++]);continue;
        }
        if (base==immutable_occupancy_.size()) {
            micro_composed_immutable_.push_back(micro_occupancy_[micro++]);continue;
        }
        const auto& a=immutable_occupancy_[base];const auto& b=micro_occupancy_[micro];
        const auto ka=std::pair{a.y,a.x},kb=std::pair{b.y,b.x};
        if (ka<=kb) {
            micro_composed_immutable_.push_back(a);++base;
            if (ka==kb) ++micro; // one derived union cell; no material credit
        } else micro_composed_immutable_.push_back(micro_occupancy_[micro++]);
    }
    return Outcome::Accepted;
}

Outcome Coordinator::admit_microfragment(const MicrofragmentInstallation& installation) {
    auto& micro=registry_.microfragment_;
    if (micro.active) {
        // Identical same-frontier delivery is idempotent, never a second credit.
        return world_ && world_->completed_tick_index()==installation.observation.completed_tick &&
            microfragment_detail::same_installation(micro.installed,installation)
            ? Outcome::Accepted : Outcome::Stale;
    }
    const auto& hold=registry_.fragment_hold_;
    const auto& barrier=fragment_hold_barrier_;
    const auto& observed=installation.observation;
    if (!attached_ || !world_ || quarantined_ || world_->has_failed() ||
        world_->is_tick_in_progress() || owner_tick_admitted_)
        return Outcome::Fenced;
    if (hold.stage!=FragmentHoldStage::Complete || hold.reservation!=installation.reservation ||
        hold.reservation.destination!=FragmentDestination::Microfragment ||
        !barrier.freeze_received || !barrier.geometry_received ||
        hold.committed_atoms!=hold.capture.atoms.size() || hold.world_credited_atoms)
        return Outcome::Stale;
    if (world_->completed_tick_index()!=hold.reservation.captured_tick ||
        observed.completed_tick!=hold.reservation.captured_tick ||
        world_->object_shard_mutations_->incarnation()!=barrier.watch_incarnation ||
        world_->object_shard_mutations_->revision()!=barrier.watch_revision ||
        !world_->transient_composition_current(accepted_composition_))
        return Outcome::Stale;
    const auto* parent=registry_.find(hold.reservation.source);
    const auto* physical=body(hold.reservation.source);
    if (!parent || !physical || !physical->has_body || physical->geometry_pending ||
        parent->geometry_dirty() || parent->applied_physics_revision()!=parent->geometry().revision ||
        parent->payload_digest()!=barrier.installed.payload_digest ||
        parent->geometry().shape_digest!=barrier.installed.shape_digest)
        return Outcome::Stale;
    if (!observed.resource.resource_id || !observed.resource.space_id ||
        !observed.resource.owner_generation ||
        observed.resource.resource_id==barrier.frozen.resource_id ||
        observed.resource.destination_generation!=hold.reservation.generation ||
        observed.transaction!=hold.reservation.transaction ||
        observed.reservation_generation!=hold.reservation.generation ||
        observed.component_digest!=hold.capture.component_digest ||
        observed.geometry_revision!=kMicrofragmentGeometryRevision ||
        !observed.pose_serial || !microfragment_detail::finite(observed) ||
        !microfragment_detail::exact_geometry(hold.capture,installation))
        return Outcome::Invalid;
    const auto& expected=barrier.destination_pose;
    if (!microfragment_detail::close(observed.x,expected.x) ||
        !microfragment_detail::close(observed.y,expected.y) ||
        !microfragment_detail::close(std::remainder(observed.rotation-expected.rotation,6.283185307179586),0.) ||
        !microfragment_detail::close(observed.vx,expected.vx) ||
        !microfragment_detail::close(observed.vy,expected.vy) ||
        !microfragment_detail::close(observed.angular_velocity,expected.angular_velocity))
        return Outcome::Stale;
    const auto domain=microfragment_domain();
    if (domain!=Outcome::Accepted) return domain;
    const auto projected=build_microfragment_mask(hold.capture,observed);
    if (projected!=Outcome::Accepted) return projected;
    // The owner is still paused. The raw physical resource already exists, but
    // owns zero material until the actual native mask has been accepted.
    const auto mask=rebuild_mask(false);
    if (mask!=Outcome::Accepted) {
        if (mask==Outcome::Quarantined) {
            registry_.fragment_hold_.stage=FragmentHoldStage::Quarantined;
            quarantined_=true;
        } else {
            micro_occupancy_.clear();micro_composed_immutable_.clear();
        }
        return mask;
    }
    const auto credited=registry_.credit_microfragment(installation);
    if (credited!=Outcome::Accepted) {
        // A derived mask has committed. Keep the real held inventory and pause
        // forward completion; never invent rollback or erase the raw resource.
        registry_.fragment_hold_.stage=FragmentHoldStage::Quarantined;
        quarantined_=true;
        return Outcome::Quarantined;
    }
    fragment_hold_barrier_={};
    return Outcome::Accepted;
}

Result Coordinator::accept_motion_with_micro(std::span<const PoseSample> poses,
        const MicrofragmentObservation& observation) {
    auto& micro=registry_.microfragment_;
    if (!micro.active) return finish({Outcome::Stale});
    if (micro.quarantined || quarantined_) return finish({Outcome::Quarantined});
    if (!attached_ || !world_ || world_->has_failed() || world_->is_tick_in_progress() ||
        owner_tick_admitted_ || paused() || micro_cohort_dispatch_)
        return finish({Outcome::Fenced});
    const auto& before=micro.observation;
    if (observation.resource!=before.resource ||
        observation.transaction!=before.transaction ||
        observation.reservation_generation!=before.reservation_generation ||
        observation.component_digest!=micro.capture.component_digest ||
        observation.geometry_revision!=kMicrofragmentGeometryRevision ||
        observation.completed_tick!=world_->completed_tick_index() ||
        before.physics_step==std::numeric_limits<std::uint64_t>::max() ||
        observation.physics_step!=before.physics_step+1 ||
        observation.pose_serial<=before.pose_serial || micro.segments_since_tick>=16)
        return finish({Outcome::Stale,{},0,Phase::Suspended,"stale compact cohort frontier"});
    const auto retain_failure=[&](const char* detail) {
        micro.rejected_observation=observation;
        micro.quarantined=true;quarantined_=true;micro_cohort_dispatch_=false;
        return finish({Outcome::Quarantined,{},0,Phase::Suspended,detail});
    };
    if (!microfragment_detail::finite(observation))
        return retain_failure("nonfinite actual compact observation; complete inventory retained");
    const auto translation=std::hypot(observation.x-before.x,observation.y-before.y);
    const auto rotation=std::abs(std::remainder(observation.rotation-before.rotation,6.283185307179586));
    double radius=0.;
    for (const auto& atom:micro.capture.atoms)
        radius=std::max(radius,std::hypot(
            static_cast<double>(atom.local_index%micro.capture.bounds.width)+.5,
            static_cast<double>(atom.local_index/micro.capture.bounds.width)+.5)+.7071067811865476);
    // A conservative measured motion envelope, not a CCD or collision claim.
    if (translation>config_.max_translation_per_step || rotation>.25 ||
        translation+radius*rotation>config_.max_translation_per_step)
        return retain_failure("actual compact motion outside admitted envelope; time is not rolled back");
    const auto projected=build_microfragment_mask(micro.capture,observation);
    if (projected!=Outcome::Accepted)
        return retain_failure("actual compact occupied projection refused; complete inventory retained");
    // Stage values only: no transient composition, relocation, chemistry or
    // World tick occurs until accept_motion installs ALL completed full poses.
    // Both representations therefore reach rebuild_mask at one real frontier.
    micro.observation=observation;
    ++micro.segments_since_tick;
    micro_cohort_dispatch_=true;
    Result accepted;
    try { accepted=accept_motion(poses); }
    catch (...) {return retain_failure("combined actual cohort installation failed; forward custody held");}
    micro_cohort_dispatch_=false;
    if (accepted.outcome!=Outcome::Accepted)
        return retain_failure("combined actual cohort refused; corrective continuation is not qualified");
    return accepted;
}

