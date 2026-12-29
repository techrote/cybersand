// OBJECTSHARD-M5-SLEEP-LOAD-TRANSMISSION-001: deliver the gravity that
// optional sleeping debris skipped to the physical owner carrying it.
//
// The lane's SleepLoadLedger publishes, at each completed native interval,
// how many carriers actually skipped gravity per terminal owner mask and the
// exact first moments of their cells. Nothing here trusts a mask: each row is
// rebound to the owner cohort that object_shard_m5_prepare_native_contacts
// authenticated for this same interval (RID, geometry, mass, inertia, COM).
// A row with no authenticated owner is counted and never charged elsewhere.
//
// Two optional deliveries (sleep_load_mode_):
//   Wake: the carriers' 1 cell/s per interval reaches the owner through the
//         same completed-boundary velocity exchange an awake carrier uses,
//         at the carriers' load centre. Like awake rubble, it keeps the owner
//         awake. This is the reference: identical channel, identical units.
//   Rest: the same weight and moment become a persistent constant force and
//         torque inside the Rapier solver. They are re-set only when the
//         sleeping column population, its moment or the owner's COM change,
//         so a settled owner may fall asleep under its load, and Rapier applies
//         the load again the moment anything wakes that owner.
// Off keeps the #1051 behaviour (sleepers load nothing).
static_assert(ObjectShardM5State::NativeBoundary::maximum_owners <=
    cybersand::object_shard::OwnerReadback::kBodySlots + cybersand::object_shard::kMicrofragmentSlots);

namespace {
// Omitted gravity of one sleeping original_60_ballistic carrier per native
// interval: 64/64 cell/s on a unit-mass carrier.
constexpr double kSleepLoadImpulsePerCarrier = 1.0;
// A settled owner's COM jitter below this does not re-set (and wake) it.
constexpr double kSleepLoadComTolerance = 0.25;
// Carried-mode wake hysteresis: half a cell of actual support displacement at
// the sleeping cohort, or a support speed (linear, or angular x reach) above
// 4 cells/s.
constexpr double kSleepLoadWakeDisplacement = 0.5;
constexpr double kSleepLoadFastSpeed = 4.0;
// A payload on a falling support exerts no weight. A carrying support whose
// downward speed exceeds this wakes its cohort at once instead of being driven
// down by its own load (measured: Wake on a compact that lost its cap).
constexpr double kSleepLoadFallSpeed = 1.0;
}

Dictionary CyberNativeCellWorld::object_shard_set_debris_sleep_load(int mode) {
    Dictionary result;result["accepted"]=false;
    if(mode<0 || mode>2){result["reason"]="invalid_mode";return result;}
    if(!shard_owner()){result["reason"]="shard_owner_required";return result;}
    if(mechanical_.internal_operation || mechanical_.phase==MechanicalPhase::Prepared ||
       mechanical_.phase==MechanicalPhase::Constraint){
        result["reason"]="between_segments_required";return result;
    }
    const auto selected=static_cast<SleepLoadMode>(mode);
    if(object_shard_m5_ && object_shard_m5_->debris &&
       !object_shard_m5_->debris->set_sleep_load_record(selected!=SleepLoadMode::Off)){
        result["reason"]="debris_lane_busy_or_unsupported";return result;
    }
    if(selected!=SleepLoadMode::Rest)object_shard_m5_release_sleep_load();
    sleep_load_mode_=selected;
    result["accepted"]=true;result["mode"]=mode;
    return result;
}

bool CyberNativeCellWorld::object_shard_m5_sleep_load_receipt_current(
        const m5_debris::world_v2::SleepLoadReceipt& receipt) const {
    if(!object_shard_m5_ || !world_)return false;
    const auto& boundary=object_shard_m5_->native_boundary;
    return receipt.available && boundary.prepared && receipt.session==boundary.session &&
        receipt.generation==boundary.lane_generation && receipt.tick==boundary.tick+1 &&
        receipt.tick==world_->completed_tick_index() && !world_->is_tick_in_progress();
}

// Wake: called by object_shard_m5_apply_native_contacts before it validates
// and writes the owner cohort, so this joins the incumbent's single
// validated velocity write and owner acknowledgement.
void CyberNativeCellWorld::object_shard_m5_stage_sleep_load_impulses() {
    if(sleep_load_mode_!=SleepLoadMode::Wake || !object_shard_m5_ || !object_shard_m5_->debris)return;
    auto& lane=*object_shard_m5_->debris;
    if(!lane.sleep_load_record())return;
    const auto started=std::chrono::steady_clock::now();
    const auto receipt=lane.sleep_load_receipt();
    auto& stats=sleep_load_stats_;
    if(!object_shard_m5_sleep_load_receipt_current(receipt)){++stats.stale_receipts;return;}
    ++stats.receipts;stats.last_tick=receipt.tick;stats.last_skipped=receipt.skipped;
    stats.last_unresolved=receipt.unresolved;stats.last_refused_rows=receipt.refused_rows;
    stats.unattributed_carriers+=receipt.unresolved;stats.last_impulse=0;stats.last_moment=0;
    auto* server=PhysicsServer2D::get_singleton();
    auto& boundary=object_shard_m5_->native_boundary;
    for(const auto& row:receipt.rows) {
        std::size_t index=boundary.owner_count;
        for(std::size_t i=0;i<boundary.owner_count;++i)if(boundary.owners[i].mask==row.mask){index=i;break;}
        if(index==boundary.owner_count){stats.unattributed_carriers+=row.count;continue;}
        auto& owner=boundary.owners[index];
        if(!server || server->body_get_mode(owner.resource)!=PhysicsServer2D::BODY_MODE_RIGID){
            stats.static_carriers+=row.count;continue;
        }
        const double impulse=double(row.count)*kSleepLoadImpulsePerCarrier;
        const double moment=(double(row.sum_x2)*0.5-double(row.count)*owner.world_com.x)*kSleepLoadImpulsePerCarrier;
        // The backend stores single precision; the apply readback is exact.
        owner.velocity.y=static_cast<float>(owner.velocity.y+impulse/owner.mass.mass);
        owner.velocity.angular=static_cast<float>(owner.velocity.angular+moment/owner.mass.inertia);
        owner.changed=true;
        ++stats.delivered_rows;++stats.wake_impulses;stats.delivered_carriers+=row.count;
        stats.last_impulse+=impulse;stats.last_moment+=moment;
    }
    const auto spent=static_cast<std::uint64_t>(std::chrono::duration_cast<std::chrono::nanoseconds>(
        std::chrono::steady_clock::now()-started).count());
    stats.last_ns=spent;stats.total_ns+=spent;
}

bool CyberNativeCellWorld::object_shard_m5_release_sleep_load_record(const SleepLoadApplied& record) noexcept {
    auto* server=PhysicsServer2D::get_singleton();
    bool live=false;
    if(record.compact_slot==UINT32_MAX) {
        auto* node=Object::cast_to<RigidBody2D>(ObjectDB::get_instance(record.object));
        live=node && node->get_rid()==record.resource;
    } else if(object_shard_m5_ && shard_owner() &&
              record.compact_slot<object_shard_m5_->micro_resources.size()) {
        const auto& slots=shard_lab_->coordinator_->registry().microfragments();
        live=object_shard_m5_->micro_resources[record.compact_slot].resource==record.resource &&
            record.compact_slot<slots.size() && slots[record.compact_slot].active;
    }
    // A retired or replaced body took its forces with it; never touch a reused RID.
    if(!live || !server){++sleep_load_stats_.dropped_records;return false;}
    const Vector2 force=server->body_get_constant_force(record.resource);
    const real_t torque=server->body_get_constant_torque(record.resource);
    // Untouched since our write: restore the exact prior value. Otherwise
    // another writer changed it; remove only our contribution.
    if(force==record.written_force)server->body_set_constant_force(record.resource,record.base_force);
    else{server->body_set_constant_force(record.resource,force-Vector2(0.0,record.force));++sleep_load_stats_.foreign_rebases;}
    if(torque==record.written_torque)server->body_set_constant_torque(record.resource,record.base_torque);
    else{server->body_set_constant_torque(record.resource,torque-record.torque);++sleep_load_stats_.foreign_rebases;}
    ++sleep_load_stats_.force_releases;return true;
}

void CyberNativeCellWorld::object_shard_m5_release_sleep_load() noexcept {
    for(std::size_t i=0;i<sleep_load_applied_count_;++i)
        (void)object_shard_m5_release_sleep_load_record(sleep_load_applied_[i]);
    sleep_load_applied_count_=0;sleep_load_anchor_count_=0;
}

// Rest: called after object_shard_m5_apply_native_contacts succeeded at the
// completed frontier of this native interval.
void CyberNativeCellWorld::object_shard_m5_apply_sleep_load() {
    if(sleep_load_mode_!=SleepLoadMode::Rest) {
        if(sleep_load_applied_count_)object_shard_m5_release_sleep_load();
        return;
    }
    if(!object_shard_m5_ || !object_shard_m5_->debris || !object_shard_m5_->debris->sleep_load_record() ||
       !object_shard_m5_->native_boundary.prepared) {
        // No sleeping cohort can exist: nothing may stay charged.
        if(sleep_load_applied_count_)object_shard_m5_release_sleep_load();
        return;
    }
    const auto started=std::chrono::steady_clock::now();
    const auto receipt=object_shard_m5_->debris->sleep_load_receipt();
    auto& stats=sleep_load_stats_;
    if(!object_shard_m5_sleep_load_receipt_current(receipt)) {
        ++stats.stale_receipts;object_shard_m5_release_sleep_load();return;
    }
    ++stats.receipts;stats.last_tick=receipt.tick;stats.last_skipped=receipt.skipped;
    stats.last_unresolved=receipt.unresolved;stats.last_refused_rows=receipt.refused_rows;
    stats.unattributed_carriers+=receipt.unresolved;stats.last_impulse=0;stats.last_moment=0;
    auto* server=PhysicsServer2D::get_singleton();if(!server)return;
    const auto& boundary=object_shard_m5_->native_boundary;
    const double delta=mechanical_.interval_delta>0.0 ? mechanical_.interval_delta : 1.0/60.0;
    std::array<bool,std::tuple_size_v<decltype(sleep_load_applied_)>> seen{};
    for(const auto& row:receipt.rows) {
        std::size_t index=boundary.owner_count;
        for(std::size_t i=0;i<boundary.owner_count;++i)if(boundary.owners[i].mask==row.mask){index=i;break;}
        if(index==boundary.owner_count){stats.unattributed_carriers+=row.count;continue;}
        const auto& owner=boundary.owners[index];
        if(server->body_get_mode(owner.resource)!=PhysicsServer2D::BODY_MODE_RIGID){
            stats.static_carriers+=row.count;continue;
        }
        std::size_t slot=sleep_load_applied_count_;
        for(std::size_t i=0;i<sleep_load_applied_count_;++i)
            if(sleep_load_applied_[i].resource==owner.resource && sleep_load_applied_[i].mask==row.mask){slot=i;break;}
        if(slot==sleep_load_applied_count_) {
            if(slot==sleep_load_applied_.size()){stats.unattributed_carriers+=row.count;continue;}
            auto& fresh=sleep_load_applied_[sleep_load_applied_count_++];fresh={};
            fresh.resource=owner.resource;fresh.object=owner.object;fresh.compact_slot=owner.compact_slot;fresh.mask=row.mask;
            fresh.base_force=fresh.written_force=server->body_get_constant_force(owner.resource);
            fresh.base_torque=fresh.written_torque=server->body_get_constant_torque(owner.resource);
        }
        auto& record=sleep_load_applied_[slot];seen[slot]=true;
        const double impulse=double(row.count)*kSleepLoadImpulsePerCarrier;
        const double moment=(double(row.sum_x2)*0.5-double(row.count)*owner.world_com.x)*kSleepLoadImpulsePerCarrier;
        stats.last_impulse+=impulse;stats.last_moment+=moment;
        ++stats.delivered_rows;stats.delivered_carriers+=row.count;
        if(record.count==row.count && record.sum_x2==row.sum_x2 && record.interval_delta==delta &&
           std::abs(record.com_x-owner.world_com.x)<=kSleepLoadComTolerance) continue;
        // Re-express the unchanged rate only when its inputs change. Compose
        // with any other constant force the owner already carries.
        const double force=impulse/delta,torque=moment/delta;
        // Compose from the exact prior value; rebase if another writer changed it.
        const Vector2 current=server->body_get_constant_force(owner.resource);
        const real_t current_torque=server->body_get_constant_torque(owner.resource);
        if(current!=record.written_force){record.base_force=current-Vector2(0.0,record.force);++stats.foreign_rebases;}
        if(current_torque!=record.written_torque){record.base_torque=current_torque-record.torque;++stats.foreign_rebases;}
        record.written_force=record.base_force+Vector2(0.0,force);
        record.written_torque=record.base_torque+static_cast<real_t>(torque);
        server->body_set_constant_force(owner.resource,record.written_force);
        server->body_set_constant_torque(owner.resource,record.written_torque);
        // Store what the backend actually holds (single precision).
        record.written_force=server->body_get_constant_force(owner.resource);
        record.written_torque=server->body_get_constant_torque(owner.resource);
        record.count=row.count;record.sum_x2=row.sum_x2;record.com_x=owner.world_com.x;record.interval_delta=delta;
        record.force=force;record.torque=torque;++stats.force_updates;
    }
    // Owners whose sleeping columns all woke, moved or vanished: withdraw exactly what was added.
    std::size_t kept=0;
    for(std::size_t i=0;i<sleep_load_applied_count_;++i) {
        if(!seen[i]){(void)object_shard_m5_release_sleep_load_record(sleep_load_applied_[i]);continue;}
        if(kept!=i)sleep_load_applied_[kept]=sleep_load_applied_[i];
        ++kept;
    }
    sleep_load_applied_count_=kept;
    const auto spent=static_cast<std::uint64_t>(std::chrono::duration_cast<std::chrono::nanoseconds>(
        std::chrono::steady_clock::now()-started).count());
    stats.last_ns=spent;stats.total_ns+=spent;
}

// Carried modes only. The #1051 rule wakes a sleeping column as soon as its
// support moves faster than 0.5 cells/s or 0.01 rad/s. With load carried,
// that first tremor drops the load, the support settles back and the rubble
// re-sleeps: a sleep/wake limit cycle that never lets a lever tip. Instead,
// a support carrying sleepers wakes them once its actual displacement at the
// cohort since it began carrying exceeds half a cell (or it moves fast).
// Raster-signature changes still wake individual sleepers as before. A
// support without sleepers keeps the #1051 speed rule, so rubble cannot
// newly fall asleep on a moving support.
bool CyberNativeCellWorld::object_shard_m5_sleep_load_support_moving(std::uint16_t mask,const RID& resource,
        const Transform2D& transform,double vx,double vy,double angular,double reach,bool legacy_moving) {
    if(sleep_load_mode_==SleepLoadMode::Off || !object_shard_m5_ || !object_shard_m5_->debris)return legacy_moving;
    const auto receipt=object_shard_m5_->debris->sleep_load_receipt();
    const m5_debris::world_v2::SleepLoadRow* carried=nullptr;
    if(receipt.available)for(const auto& row:receipt.rows)if(row.mask==mask){carried=&row;break;}
    std::size_t slot=sleep_load_anchor_count_;
    for(std::size_t i=0;i<sleep_load_anchor_count_;++i)
        if(sleep_load_anchors_[i].mask==mask && sleep_load_anchors_[i].resource==resource){slot=i;break;}
    if(!carried || !carried->count) {
        if(slot<sleep_load_anchor_count_)sleep_load_anchors_[slot]=sleep_load_anchors_[--sleep_load_anchor_count_];
        return legacy_moving;
    }
    // A support already moving fast in the first carrying interval wakes its
    // cohort at once; it is never anchored in motion.
    const bool falling=vy>kSleepLoadFallSpeed;
    const bool fast=falling || vx*vx+vy*vy>kSleepLoadFastSpeed*kSleepLoadFastSpeed || std::abs(angular)*reach>kSleepLoadFastSpeed;
    if(falling)++sleep_load_stats_.fall_wakes;
    if(slot==sleep_load_anchor_count_) {
        if(fast){++sleep_load_stats_.displacement_wakes;++sleep_load_stats_.fast_first_wakes;return true;}
        // Capacity is bounded by authenticated owners (pruned every boundary);
        // overflow keeps the #1051 speed rule for that support.
        if(slot==sleep_load_anchors_.size()){++sleep_load_stats_.anchor_overflows;return legacy_moving;}
        sleep_load_anchors_[sleep_load_anchor_count_++]={resource,mask,transform};
        sleep_load_stats_.anchor_peak=std::max<std::uint64_t>(sleep_load_stats_.anchor_peak,sleep_load_anchor_count_);
        return false;
    }
    const auto& anchor=sleep_load_anchors_[slot];
    const Vector2 centre(double(carried->sum_x2)*0.5/double(carried->count),double(carried->sum_y2)*0.5/double(carried->count));
    const Vector2 now=transform.xform(anchor.transform.affine_inverse().xform(centre));
    const double turn=std::abs(std::remainder(transform.get_rotation()-anchor.transform.get_rotation(),6.283185307179586));
    const double displacement=double((now-centre).length())+turn*reach;
    if(displacement>kSleepLoadWakeDisplacement || fast) {
        ++sleep_load_stats_.displacement_wakes;
        sleep_load_anchors_[slot]=sleep_load_anchors_[--sleep_load_anchor_count_];
        return true;
    }
    if(legacy_moving)++sleep_load_stats_.tolerated_motion;
    return false;
}

// Anchors of supports that left the authenticated cohort (retired, replaced,
// recut into a new RID, compact slot reused) are dropped at every boundary,
// so a reused mask or slot can never inherit another body's anchor.
void CyberNativeCellWorld::object_shard_m5_sleep_load_prune_anchors() {
    if(!object_shard_m5_){sleep_load_anchor_count_=0;return;}
    const auto& boundary=object_shard_m5_->native_boundary;
    std::size_t kept=0;
    for(std::size_t i=0;i<sleep_load_anchor_count_;++i) {
        bool present=false;
        for(std::size_t j=0;j<boundary.owner_count&&!present;++j)
            present=boundary.owners[j].mask==sleep_load_anchors_[i].mask && boundary.owners[j].resource==sleep_load_anchors_[i].resource;
        if(present)sleep_load_anchors_[kept++]=sleep_load_anchors_[i];
        else ++sleep_load_stats_.anchor_prunes;
    }
    sleep_load_anchor_count_=kept;
}

Dictionary CyberNativeCellWorld::object_shard_debris_sleep_load_status(bool full) const {
    using namespace m5_bridge;
    Dictionary d;const auto& s=sleep_load_stats_;
    static constexpr const char* names[]{"Off","Wake","Rest"};
    d["contract"]="cybersand.m5.debris-sleep-load.v1";
    d["mode"]=static_cast<int>(sleep_load_mode_);d["mode_name"]=names[static_cast<int>(sleep_load_mode_)];
    d["impulse_per_carrier_interval"]=kSleepLoadImpulsePerCarrier;
    const bool recording=object_shard_m5_ && object_shard_m5_->debris && object_shard_m5_->debris->sleep_load_record();
    d["recording"]=recording;
    d["ledger_bytes"]=number(recording ? object_shard_m5_->debris->sleep_load_memory_bytes() : 0);
    d["receipts"]=number(s.receipts);d["stale_receipts"]=number(s.stale_receipts);
    d["delivered_rows"]=number(s.delivered_rows);d["delivered_carriers"]=number(s.delivered_carriers);
    d["unattributed_carriers"]=number(s.unattributed_carriers);d["static_carriers"]=number(s.static_carriers);
    d["wake_impulses"]=number(s.wake_impulses);d["force_updates"]=number(s.force_updates);
    d["force_releases"]=number(s.force_releases);d["dropped_records"]=number(s.dropped_records);
    d["last_tick"]=number(s.last_tick);d["last_skipped"]=number(s.last_skipped);
    d["last_unresolved"]=number(s.last_unresolved);d["last_refused_rows"]=number(s.last_refused_rows);
    d["last_impulse"]=s.last_impulse;d["last_moment"]=s.last_moment;
    d["last_ns"]=number(s.last_ns);d["total_ns"]=number(s.total_ns);
    d["charged_owners"]=static_cast<int>(sleep_load_applied_count_);
    d["anchored_supports"]=static_cast<int>(sleep_load_anchor_count_);
    d["displacement_wakes"]=number(s.displacement_wakes);d["tolerated_motion"]=number(s.tolerated_motion);
    d["fast_first_wakes"]=number(s.fast_first_wakes);d["anchor_prunes"]=number(s.anchor_prunes);
    d["anchor_overflows"]=number(s.anchor_overflows);d["anchor_peak"]=number(s.anchor_peak);
    d["failure_releases"]=number(s.failure_releases);d["fall_wakes"]=number(s.fall_wakes);
    d["wake_fall_speed"]=kSleepLoadFallSpeed;d["foreign_rebases"]=number(s.foreign_rebases);
    d["wake_displacement"]=kSleepLoadWakeDisplacement;d["wake_fast_speed"]=kSleepLoadFastSpeed;
    if(full) {
        Array rows;
        if(recording) {
            const auto receipt=object_shard_m5_->debris->sleep_load_receipt();
            for(const auto& row:receipt.rows) {
                Dictionary r;r["mask"]=int(row.mask);r["count"]=number(row.count);
                r["sum_x2"]=static_cast<std::int64_t>(row.sum_x2);r["sum_y2"]=static_cast<std::int64_t>(row.sum_y2);
                rows.push_back(r);
            }
            d["receipt_tick"]=number(receipt.tick);d["receipt_session"]=number(receipt.session);
            d["receipt_generation"]=number(receipt.generation);d["receipt_segments"]=int(receipt.segments);
        }
        d["rows"]=rows;
        Array applied;
        for(std::size_t i=0;i<sleep_load_applied_count_;++i) {
            const auto& a=sleep_load_applied_[i];Dictionary r;
            r["mask"]=int(a.mask);r["resource_id"]=static_cast<std::int64_t>(a.resource.get_id());
            r["compact_slot"]=a.compact_slot==UINT32_MAX ? -1 : int(a.compact_slot);
            r["count"]=number(a.count);r["force"]=a.force;r["torque"]=a.torque;r["com_x"]=a.com_x;
            r["interval_delta"]=a.interval_delta;applied.push_back(r);
        }
        d["applied"]=applied;
    }
    return d;
}
