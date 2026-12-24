// Included by object_shard_coordinator.cpp inside cybersand::object_shard.
// One Registry, one transient composer, and no physical stepping live here.

Outcome Registry::credit_microfragment(const MicrofragmentInstallation& installation) noexcept {
    auto& hold=fragment_hold_;
    if (installation.reservation.micro_slot>=kMicrofragmentSlots) return Outcome::Invalid;
    auto& microfragment=microfragments_[installation.reservation.micro_slot];
    if (microfragment.active) return Outcome::Capacity;
    if (hold.stage!=FragmentHoldStage::Complete || hold.reservation!=installation.reservation ||
        hold.reservation.destination!=FragmentDestination::Microfragment ||
        hold.committed_atoms!=hold.capture.atoms.size() || hold.world_credited_atoms ||
        !microfragment_detail::canonical_geometry(hold.capture,installation))
        return Outcome::Stale;
    // All fallible physical/mask validation precedes this noexcept vector move.
    // The same atoms cease held custody exactly as micro custody becomes live.
    microfragment.installed=installation;
    microfragment.observation=installation.observation;
    microfragment.completed_native_tick=installation.observation.completed_tick;
    microfragment.last_completed_physics_step=installation.observation.physics_step;
    microfragment.segments_since_tick=0;
    microfragment.capture=std::move(hold.capture);
    microfragment.active=true;
    hold={};
    peak_retained_bytes_=std::max(peak_retained_bytes_,memory_usage().retained_bytes);
    return Outcome::Accepted;
}

Outcome Registry::credit_original_compact(const MicrofragmentInstallation& installation) noexcept {
    auto& hold=fragment_hold_;
    if (hold.stage!=FragmentHoldStage::Reserved || hold.reservation!=installation.reservation ||
        hold.reservation.destination!=FragmentDestination::Microfragment ||
        hold.reservation.captured_tick!=0 || installation.observation.completed_tick!=0 ||
        installation.observation.physics_step!=0 || hold.committed_atoms || hold.world_credited_atoms)
        return Outcome::Stale;
    const auto valid=validate_fragment_capture(hold.capture,0);
    if (valid!=Outcome::Accepted) return valid;
    auto* source=find(hold.capture.source);
    if (!source || source->counts_.total()!=hold.capture.atoms.size() ||
        source->counts_.structural!=hold.capture.atoms.size()) return Outcome::Invalid;
    // The installed resource and native occupancy have already been validated.
    // All remaining operations are noexcept. The detached whole-source
    // retirement and compact credit share this exclusive owner frontier.
    hold.committed_atoms=static_cast<std::uint32_t>(hold.capture.atoms.size());
    hold.stage=FragmentHoldStage::Complete;
    const auto credited=credit_microfragment(installation);
    if (credited!=Outcome::Accepted) {
        hold.stage=FragmentHoldStage::Reserved;hold.committed_atoms=0;return credited;
    }
    source->clear_inventory();source->phase_=Phase::Retired;
    return Outcome::Accepted;
}

Outcome Coordinator::microfragment_domain() const {
    if (!attached_ || !world_) return Outcome::Unsupported;
    if (world_->has_failed() || world_->is_tick_in_progress() ||
        !world_->object_shard_mutations_ || world_->object_shard_mutations_->exhausted()) {
        micro_domain_cache_valid_=false;
        return Outcome::Fenced;
    }
    // This experimental compact domain has no chemistry/thermal adapter.
    // This GLOBAL exclusion must precede every cache lookup: e.g. WaveFlow
    // Water state is not universally observed by the dry mutation witness.
    const auto quantities=world_->quantity_ledger();
    for (std::size_t m=1;m<kQuantityMaterialSlots;++m)
        if (m!=static_cast<std::uint8_t>(Material::Wall) &&
            m!=static_cast<std::uint8_t>(Material::RedBrick) &&
            quantities.material_cells[m]) {
            micro_domain_cache_valid_=false;
            return Outcome::Unsupported;
        }
    const auto bounds=config_.world_bounds;
    const auto frontier=world_->stored_mutation_frontier();
    const auto first=world_->stored_mutation_witness(bounds.x,bounds.y);
    const auto last=world_->stored_mutation_witness(bounds.x+bounds.width-1,
        bounds.y+bounds.height-1);
    // The watch is one rectangular region. Both opposite corners, with the
    // same live generation/incarnation, establish complete bounded coverage.
    if (!frontier.available() || !first.available() || !last.available() ||
        first.watch_generation!=frontier.watch_generation ||
        last.watch_generation!=frontier.watch_generation ||
        first.incarnation!=frontier.incarnation || last.incarnation!=frontier.incarnation) {
        micro_domain_cache_valid_=false;
        return Outcome::Fenced;
    }
    const auto world_id=world_->material_audition_world_id();
    const bool cached=micro_domain_cache_valid_ &&
        micro_domain_cache_world_id_==world_id && micro_domain_cache_bounds_==bounds &&
        micro_domain_cache_frontier_==frontier;
    if (cached) {
        if (micro_domain_cache_hits_!=UINT64_MAX) ++micro_domain_cache_hits_;
    } else {
        micro_domain_cache_valid_=false;
        if (micro_domain_full_scans_!=UINT64_MAX) ++micro_domain_full_scans_;
        for (std::int64_t y=bounds.y;y<bounds.y+bounds.height;++y)
            for (std::int64_t x=bounds.x;x<bounds.x+bounds.width;++x) {
                const auto value=inspect_world(x,y);
                if (value.material==Material::Empty) continue;
                if ((value.material!=Material::Wall && value.material!=Material::RedBrick) ||
                    value.state_a || value.state_b || value.temperature!=200)
                    return Outcome::Unsupported;
            }
        if (world_->stored_mutation_frontier()!=frontier) return Outcome::Fenced;
        micro_domain_cache_world_id_=world_id;
        micro_domain_cache_bounds_=bounds;
        micro_domain_cache_frontier_=frontier;
        micro_domain_cache_valid_=true;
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
    if (registry_.microfragment_count()>=config_.limits.compact_slots ||
        registry_.fragment_hold_.stage!=FragmentHoldStage::Empty) return Outcome::Capacity;
    std::uint32_t slot=0;
    while (slot<config_.limits.compact_slots && registry_.microfragments_[slot].active) ++slot;
    if (next_transaction_==std::numeric_limits<std::uint64_t>::max())
        return Outcome::GenerationExhausted;
    FragmentCandidate candidate;
    const auto captured=inspect_fragment(parent_handle,candidate);
    if (captured!=Outcome::Accepted) return captured;
    const auto domain=microfragment_domain();
    if (domain!=Outcome::Accepted) return domain;
    std::array<Rect,kMicrofragmentShapes> rectangles{};
    std::uint32_t rectangle_count{};
    // A transposed union is exact storage geometry but is not an admitted
    // coherent contact decomposition. Capacity retains the complete source.
    const auto geometry=microfragment_detail::row_run_cover(candidate.capture,rectangles,rectangle_count);
    if (geometry!=Outcome::Accepted) return geometry;
    for (const auto& cell:immutable_occupancy_)
        if (cell.body_id==microfragment_body_id(slot)) return Outcome::Capacity;
    if (pending_conflict(config_.world_bounds)) return Outcome::PendingEvent;
    for (const auto& fence:ingress_fences_)
        if (fence.shard_id==parent_handle.id) return Outcome::PendingEvent;
    for (const auto& exposure:exposures_)
        if (exposure.shard==parent_handle && !exposure.consumed &&
            exposure.expiry_tick>=candidate.capture.captured_tick) return Outcome::PendingEvent;
    if (!world_->transient_composition_current(candidate.composition)) return Outcome::Stale;
    // These bounded buffers are reserved before source debit. The combined
    // mask cannot exceed the already configured World occupancy capacity.
    micro_slot_occupancy_[slot].reserve(kMicrofragmentAtoms*9U);
    micro_occupancy_.reserve(kMicrofragmentTotalAtoms*9U);
    micro_composed_immutable_.reserve(immutable_occupancy_.capacity());
    MicrofragmentObservation proposed;
    proposed.x=candidate.proposed_pose.x;proposed.y=candidate.proposed_pose.y;
    proposed.rotation=candidate.proposed_pose.rotation;
    proposed.vx=candidate.proposed_pose.vx;proposed.vy=candidate.proposed_pose.vy;
    proposed.angular_velocity=candidate.proposed_pose.angular_velocity;
    const auto projected=build_microfragment_mask(candidate.capture,proposed,slot);
    micro_slot_occupancy_[slot].clear();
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
        const MicrofragmentObservation& observation,std::uint32_t slot) {
    if (slot>=kMicrofragmentSlots) return Outcome::Invalid;
    auto& destination=micro_slot_occupancy_[slot];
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
            // Same zero-margin positive-area SAT as ordinary shard masks.
            if (std::abs(dx)>=half+.5 || std::abs(dy)>=half+.5 ||
                std::abs(dx*cosine+dy*sine)>=half+.5 ||
                std::abs(-dx*sine+dy*cosine)>=half+.5) continue;
            if (!resident(x,y)) return Outcome::NotResident;
            if (count==micro_mask_scratch_.size()) return Outcome::Capacity;
            micro_mask_scratch_[count++]={x,y,microfragment_body_id(slot)};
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
    if (unique>destination.capacity()) return Outcome::Capacity;
    destination.assign(micro_mask_scratch_.begin(),end);
    return Outcome::Accepted;
}

Outcome Coordinator::merge_microfragment_occupancy() {
    micro_composed_immutable_.clear();micro_occupancy_.clear();
    for (std::uint32_t slot=0;slot<kMicrofragmentSlots;++slot) {
        const auto& source=micro_slot_occupancy_[slot];
        if (source.empty()) continue;
        for (const auto& cell:immutable_occupancy_)
            if (cell.body_id==microfragment_body_id(slot)) return Outcome::Capacity;
        if (source.size()>micro_occupancy_.capacity()-micro_occupancy_.size()) return Outcome::Capacity;
        micro_occupancy_.insert(micro_occupancy_.end(),source.begin(),source.end());
    }
    if (micro_occupancy_.empty()) return Outcome::Accepted;
    std::sort(micro_occupancy_.begin(),micro_occupancy_.end(),[](const auto& a,const auto& b) {
        if (a.y!=b.y) return a.y<b.y;
        if (a.x!=b.x) return a.x<b.x;
        return a.body_id<b.body_id;
    });
    micro_occupancy_.erase(std::unique(micro_occupancy_.begin(),micro_occupancy_.end(),
        [](const auto& a,const auto& b){return a.x==b.x && a.y==b.y;}),micro_occupancy_.end());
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
    if (installation.reservation.micro_slot>=kMicrofragmentSlots) return Outcome::Invalid;
    const auto slot=installation.reservation.micro_slot;
    auto& micro=registry_.microfragments_[slot];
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
        !microfragment_detail::canonical_geometry(hold.capture,installation))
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
    for (const auto& existing:registry_.microfragments_) if (existing.active) {
        const auto& resource=existing.observation.resource;
        if (resource.resource_id==observed.resource.resource_id) return Outcome::Invalid;
        if (resource.space_id!=observed.resource.space_id ||
            resource.owner_generation!=observed.resource.owner_generation) return Outcome::Stale;
    }
    const auto projected=build_microfragment_mask(hold.capture,observed,slot);
    if (projected!=Outcome::Accepted) return projected;
    // The owner is still paused. The raw physical resource already exists, but
    // owns zero material until the actual native mask has been accepted.
    const auto mask=rebuild_mask(false);
    if (mask!=Outcome::Accepted) {
        if (mask==Outcome::Quarantined) {
            registry_.fragment_hold_.stage=FragmentHoldStage::Quarantined;
            quarantined_=true;
        } else {
            micro_slot_occupancy_[slot].clear();(void)merge_microfragment_occupancy();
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
    return accept_motion_with_micro(poses,std::span<const MicrofragmentObservation>{&observation,1});
}

Result Coordinator::accept_motion_with_micro(std::span<const PoseSample> poses,
        std::span<const MicrofragmentObservation> observations) {
    if (!microfragment_active()) return finish({Outcome::Stale});
    if (quarantined_) return finish({Outcome::Quarantined});
    if (!attached_ || !world_ || world_->has_failed() || world_->is_tick_in_progress() ||
        owner_tick_admitted_ || paused() || micro_cohort_dispatch_)
        return finish({Outcome::Fenced});
    std::array<const MicrofragmentObservation*,kMicrofragmentSlots> ordered{};
    // Identity/duplicate/staleness checks have no material or pose effects.
    // The owner must not step again after refusing a completed solver cohort.
    if (observations.size()!=registry_.microfragment_count())
        return finish({Outcome::Stale,{},0,Phase::Suspended,"complete compact cohort required"});
    for (const auto& observation:observations) {
        std::uint32_t slot=0;
        while (slot<kMicrofragmentSlots && (!registry_.microfragments_[slot].active ||
            registry_.microfragments_[slot].observation.resource!=observation.resource)) ++slot;
        if (slot==kMicrofragmentSlots || ordered[slot]) return finish({Outcome::Stale});
        const auto& micro=registry_.microfragments_[slot];const auto& before=micro.observation;
        if (observation.transaction!=before.transaction ||
            observation.reservation_generation!=before.reservation_generation ||
            observation.component_digest!=micro.capture.component_digest ||
            observation.geometry_revision!=kMicrofragmentGeometryRevision ||
            observation.completed_tick!=world_->completed_tick_index() ||
            before.physics_step==std::numeric_limits<std::uint64_t>::max() ||
            observation.physics_step!=before.physics_step+1 ||
            observation.pose_serial<=before.pose_serial || micro.segments_since_tick>=16)
            return finish({Outcome::Stale,{},0,Phase::Suspended,"stale compact cohort frontier"});
        ordered[slot]=&observation;
    }
    const auto retain_failure=[&](const char* detail) {
        for (std::uint32_t slot=0;slot<kMicrofragmentSlots;++slot) if (ordered[slot]) {
            auto& micro=registry_.microfragments_[slot];
            micro.rejected_observation=*ordered[slot];micro.quarantined=true;
        }
        quarantined_=true;micro_cohort_dispatch_=false;
        return finish({Outcome::Quarantined,{},0,Phase::Suspended,detail});
    };
    // Validate every actual observation before publishing any member. Derived
    // masks may stage, but only accept_motion composes the complete cohort.
    for (std::uint32_t slot=0;slot<kMicrofragmentSlots;++slot) if (ordered[slot]) {
        const auto& micro=registry_.microfragments_[slot];
        const auto& observation=*ordered[slot];const auto& before=micro.observation;
        if (!microfragment_detail::finite(observation))
            return retain_failure("nonfinite actual compact observation; complete inventory retained");
        // Compact and full coherent bodies share one physical motion envelope.
        // Measure translation at the authenticated material COM and derive the
        // same occupied/contact-ring radius used by contact::motion_domain().
        // The previous storage-origin + radius*rotation <= max_translation
        // predicate was both representation-specific and too strict: legitimate
        // collision response could consume a Rapier segment and then be refused.
        const auto compact_domain=[&]() noexcept {
            contact::MotionDomain domain{};
            const auto& capture=micro.capture;
            const auto& bounds=capture.bounds;
            const auto& mass=capture.mass;
            if (!bounds.width || !bounds.height || capture.atoms.empty() ||
                !std::isfinite(mass.mass) || mass.mass<=0 ||
                !std::isfinite(mass.com_x) || !std::isfinite(mass.com_y) ||
                mass.com_x<0 || mass.com_y<0 ||
                mass.com_x>bounds.width || mass.com_y>bounds.height) return domain;
            std::size_t min_x=bounds.width,min_y=bounds.height,max_x=0,max_y=0;
            for (const auto& atom:capture.atoms) {
                if (atom.local_index>=bounds.area()) return contact::MotionDomain{};
                const auto x=static_cast<std::size_t>(atom.local_index%bounds.width);
                const auto y=static_cast<std::size_t>(atom.local_index/bounds.width);
                min_x=std::min(min_x,x);min_y=std::min(min_y,y);
                max_x=std::max(max_x,x);max_y=std::max(max_y,y);
            }
            const auto low_x=static_cast<double>(min_x ? min_x-1 : 0);
            const auto low_y=static_cast<double>(min_y ? min_y-1 : 0);
            const auto high_x=static_cast<double>(std::min<std::size_t>(bounds.width,max_x+2));
            const auto high_y=static_cast<double>(std::min<std::size_t>(bounds.height,max_y+2));
            const auto dx=std::max(std::abs(low_x-mass.com_x),std::abs(high_x-mass.com_x));
            const auto dy=std::max(std::abs(low_y-mass.com_y),std::abs(high_y-mass.com_y));
            const auto radius=contact::magnitude(dx,dy);
            const auto rotation_radius=contact::magnitude(high_x-low_x,high_y-low_y);
            domain={{mass.com_x,mass.com_y},radius,rotation_radius,
                std::isfinite(radius) && radius>0 && std::isfinite(rotation_radius) && rotation_radius>0};
            return domain;
        }();
        const auto compact_envelope=contact::motion_envelope(compact_domain,
            config_.max_translation_per_step,config_.max_rotation_per_step);
        const auto compact_sweep=contact::plan_sweep(
            {before.x,before.y,before.rotation},
            {observation.x,observation.y,observation.rotation},
            compact_domain,compact_envelope);
        if (compact_sweep.outcome!=Outcome::Accepted)
            return retain_failure("actual compact motion outside shared coherent-body envelope; time is not rolled back");
        if (build_microfragment_mask(micro.capture,observation,slot)!=Outcome::Accepted)
            return retain_failure("actual compact occupied projection refused; complete inventory retained");
    }
    for (std::uint32_t slot=0;slot<kMicrofragmentSlots;++slot) if (ordered[slot]) {
        auto& micro=registry_.microfragments_[slot];micro_contact_origins_[slot]=micro.observation;
        micro.observation=*ordered[slot];++micro.segments_since_tick;
    }
    micro_cohort_dispatch_=true;
    Result accepted;
    try {accepted=accept_motion(poses);}
    catch (...) {return retain_failure("combined actual cohort installation failed; forward custody held");}
    micro_cohort_dispatch_=false;
    if (accepted.outcome!=Outcome::Accepted)
        return retain_failure("combined actual cohort refused; corrective continuation is not qualified");
    return accepted;
}

Result Coordinator::acknowledge_support_withdrawal(const Acknowledgement& source,
        std::span<const PoseSample> full_before,
        std::span<const MicrofragmentObservation> compact_before) {
    if(!attached_||!world_||owner_tick_admitted_||world_->is_tick_in_progress()||
       world_->has_failed()||paused()||full_before.size()>OwnerReadback::kBodySlots||compact_before.size()>kMicrofragmentSlots)
        return finish({Outcome::Fenced,source.shard,source.transaction});
    const auto* erased=registry_.find(source.shard);const auto* retired=body(source.shard);
    if(!erased||!retired||retired->geometry_pending||retired->transaction!=source.transaction||
       retired->body_generation!=source.body_generation||erased->payload_digest()!=source.payload_digest||
       erased->geometry().revision!=source.geometry_revision||erased->geometry().mask_digest!=source.mask_digest||
       erased->geometry().shape_digest!=source.shape_digest||
       (source.kind==AckKind::GeometryInstalled ? !retired->has_body :
        source.kind!=AckKind::BodyRetired||retired->has_body||erased->counts().structural))
        return finish({Outcome::Stale,source.shard,source.transaction});
    std::array<BodyView*,OwnerReadback::kBodySlots> full{};std::array<MicrofragmentCustody*,kMicrofragmentSlots> compact{};
    for(std::size_t i=0;i<full_before.size();++i) {
        const auto& before=full_before[i];auto* current=body(before.shard);
        if(before.shard==source.shard||!current||!current->has_body||current->geometry_pending||current->pose!=before)
            return finish({Outcome::Stale,source.shard,source.transaction});
        for(std::size_t j=0;j<i;++j)if(full[j]==current)return finish({Outcome::Stale,source.shard,source.transaction});
        full[i]=current;
    }
    for(std::size_t i=0;i<compact_before.size();++i) {
        for(auto& current:registry_.microfragments_)if(current.active&&current.observation==compact_before[i])compact[i]=&current;
        if(!compact[i]||compact[i]->quarantined||compact[i]->retirement_pending||compact[i]->segments_since_tick||
           compact[i]->completed_native_tick!=world_->completed_tick_index())
            return finish({Outcome::Stale,source.shard,source.transaction});
        for(std::size_t j=0;j<i;++j)if(compact[j]==compact[i])return finish({Outcome::Stale,source.shard,source.transaction});
    }
    // Every witness is checked before the first sleep-state mutation.
    for(std::size_t i=0;i<full_before.size();++i)full[i]->pose.sleeping=false;
    for(std::size_t i=0;i<compact_before.size();++i)compact[i]->observation.sleeping=false;
    return finish({Outcome::Accepted,source.shard,source.transaction,erased->phase(),
        "authenticated support withdrawal woke surviving peers without time, impulse or material mutation"});
}

BatchEditResult Coordinator::act_on_shard_batch_with_micro(std::span<const ShardEditRequest> requests,
        std::span<const MicrofragmentObservation> observations,EditSelection selection) {
    const auto refuse=[&](Outcome outcome,const char* detail) {
        BatchEditResult out;out.result=finish({outcome,{},0,Phase::Suspended,detail});return out;
    };
    if (!attached_ || !world_ || !microfragment_active())
        return refuse(Outcome::Unsupported,"continuing compact edit requires an active attached compact cohort");
    if (requests.empty() || requests.size()>kMaximumEditCells || micro_edit_dispatch_)
        return refuse(Outcome::Invalid,"bounded nonempty single-parent cut required");
    if (paused() || owner_tick_admitted_ || world_->is_tick_in_progress() || world_->has_failed() ||
        !world_->transient_composition_current(accepted_composition_))
        return refuse(Outcome::Fenced,"completed uncommitted native/mechanical frontier required");
    if (observations.size()!=registry_.microfragment_count())
        return refuse(Outcome::Stale,"complete current compact readback required");
    std::array<bool,kMicrofragmentSlots> seen{};
    for (const auto& observation:observations) {
        std::uint32_t slot=0;
        while (slot<kMicrofragmentSlots && (!registry_.microfragments_[slot].active ||
            registry_.microfragments_[slot].observation!=observation)) ++slot;
        if (slot==kMicrofragmentSlots || seen[slot])
            return refuse(Outcome::Stale,"changed or duplicate compact readback");
        const auto& micro=registry_.microfragments_[slot];
        if (micro.completed_native_tick!=world_->completed_tick_index() || micro.segments_since_tick)
            return refuse(Outcome::Fenced,"compact edit cannot split a native semantic interval");
        seen[slot]=true;
    }
    const auto parent=requests.front().shard;
    const auto* shard=registry_.find(parent);const auto* physical=body(parent);
    if (!shard || !physical || !physical->has_body || shard->geometry_dirty())
        return refuse(Outcome::Stale,"current installed full parent required");
    const auto& pose=physical->pose;
    if (!std::isfinite(pose.x) || !std::isfinite(pose.y) || !std::isfinite(pose.rotation) ||
        !std::isfinite(pose.vx) || !std::isfinite(pose.vy) || !std::isfinite(pose.angular_velocity))
        return refuse(Outcome::Unsupported,"continuing cut requires finite completed parent motion");
    for (const auto& request:requests) {
        if (request.shard!=parent) return refuse(Outcome::Unsupported,"one full parent per continuing cut");
        if (request.expected.material!=Material::RedBrick || request.expected.state_a || request.expected.state_b ||
            request.expected.temperature!=200) return refuse(Outcome::Unsupported,"ambient zero-state RedBrick erase only");
    }
    for (std::size_t at=0;at<shard->area();++at) if (shard->occupied(at)) {
        const auto value=shard->payload(at);
        if (shard->role(at)!=Role::Structural || value.material!=Material::RedBrick ||
            value.state_a || value.state_b || value.temperature!=200)
            return refuse(Outcome::Unsupported,"complete full parent must remain in admitted inert domain");
    }
    // Erase is a monotone removal from the authenticated occupied unit-square
    // union. Registry reserves the exact surviving cover before its first debit;
    // this path cannot insert a collider, change the transform, or advance time.
    // Consequently neither a nearby compact body nor an existing contact can
    // create new geometric overlap. Preserve the surviving point velocities
    // through the COM shift and keep the geometry barrier until actual physics
    // installation (or final-cell resource retirement) is acknowledged.
    micro_edit_dispatch_=true;
    struct Reset {bool& flag;~Reset(){flag=false;}} reset{micro_edit_dispatch_};
    return act_on_shard_batch(requests,ShardAction::Erase,selection);
}
