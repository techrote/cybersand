// The slot owns both sides of the same-World attachment until collection.
// The worker never dereferences the Godot adapter. Only the owner thread
// mutates the lease and publishes a completed interval.
struct CyberNativeCellWorld::StructuresWorker
#ifdef WINDOWS_ENABLED
    final : ShardMotionLane
#endif
{
#ifdef WINDOWS_ENABLED
    std::unique_ptr<cybersand::World> world;
    std::unique_ptr<cybersand::object_shard::Coordinator> coordinator;
    cybersand::TickStats stats{};
    std::uint64_t before{};
    using Clock = std::chrono::steady_clock;
    Clock::time_point start, submitted, taken, ticked, ready, collecting, joined;
    const bool trace = [] {
        const auto* mode = std::getenv("LEDGER");
        return mode && std::string_view(mode) == "1";
    }();
    double elapsed{};
    const char* failure{};
    std::mutex mutex;
    std::condition_variable signal;
    enum class State { Idle, Submitted, Complete, Stop } state{State::Idle};
    cybersand::object_shard::Coordinator* motion_owner{};
    std::span<const cybersand::object_shard::PoseSample> poses{};
    cybersand::object_shard::Result result{};
    std::exception_ptr motion_error;
    std::chrono::steady_clock::time_point motion_start, motion_end;
    std::int64_t service_us{}, overlap_us{}, wait_us{};
    HullJob hulls;
    std::thread thread;

    void submit_motion(cybersand::object_shard::Coordinator& owner,
                       std::span<const cybersand::object_shard::PoseSample> input) override {
        std::lock_guard lock(mutex);
        if (state != State::Idle) throw std::logic_error("Structures slot occupied");
        motion_owner = &owner;
        poses = input;
        motion_error = {};
        state = State::Submitted;
        signal.notify_one();
    }

    cybersand::object_shard::Result join_motion() override {
        using namespace std::chrono;
        const auto join = steady_clock::now();
        std::unique_lock lock(mutex);
        signal.wait(lock, [&] { return state == State::Complete; });
        service_us = duration_cast<microseconds>(motion_end - motion_start).count();
        overlap_us = std::max<std::int64_t>(0, duration_cast<microseconds>(
            std::min(motion_end, join) - motion_start).count());
        wait_us = duration_cast<microseconds>(steady_clock::now() - join).count();
        motion_owner = nullptr;
        poses = {};
        state = State::Idle;
        if (motion_error) std::rethrow_exception(motion_error);
        return result;
    }

    StructuresWorker() : thread([this] {
        std::unique_lock lock(mutex);
        for (;;) {
            signal.wait(lock, [this] { return state == State::Submitted || state == State::Stop; });
            if (state == State::Stop) return;
            lock.unlock();
            if (motion_owner) {
                motion_start = std::chrono::steady_clock::now();
                try { result = motion_owner->accept_motion(poses); }
                catch (...) { motion_error = std::current_exception(); }
                motion_end = std::chrono::steady_clock::now();
                lock.lock();
                state = State::Complete;
                signal.notify_one();
                continue;
            }
            try {
                using cybersand::object_shard::Outcome;
                if (trace) taken = Clock::now();
                stats = world->tick();
                if (trace) ticked = Clock::now();
                if (coordinator->set_protected_motion_claims({}).outcome != Outcome::Accepted)
                    failure = "motion census refused";
                else if (coordinator->after_owner_world_tick().outcome != Outcome::Accepted)
                    failure = "post-tick Structures service refused";
                else {
                    coordinator->survey_ahead();
                    coordinator->strain_tick();
                    coordinator->prepare_ahead();
                }
                if (!failure && hulls.owners_end) {
                    const auto begin = std::chrono::steady_clock::now();
                    for (std::size_t i = 1; i < hulls.owners_end; ++i) {
                        const auto& body = hulls.owners[i];
                        if (!body.instance || !body.hydro.enabled) continue;
                        hulls.output[i] = sample_hull(*world, hulls.width, hulls.height, i, body,
                            {hulls.proxies.data(), hulls.proxies_end}, {hulls.owner_of.data(), hulls.proxies_end});
                        ++hulls.count;
                    }
                    hulls.usec = std::chrono::duration_cast<std::chrono::microseconds>(
                        std::chrono::steady_clock::now() - begin).count();
                }
            } catch (...) {
                failure = "native Structures worker exception";
            }
            elapsed = std::chrono::duration<double, std::milli>(
                std::chrono::steady_clock::now() - start).count();
            lock.lock();
            if (trace) ready = Clock::now();
            state = State::Complete;
            signal.notify_one();
        }
    }) {}

    ~StructuresWorker() {
        { std::lock_guard lock(mutex); state = State::Stop; }
        signal.notify_one();
        thread.join();
    }
#endif
};

bool CyberNativeCellWorld::mechanical_async_ready() const {
#ifdef WINDOWS_ENABLED
    if (!mechanical_owner() || !structures_in_flight_) return false;
    std::lock_guard lock(structures_worker_->mutex);
    return structures_worker_->state == StructuresWorker::State::Complete;
#else
    return false;
#endif
}

bool CyberNativeCellWorld::collect_structures() {
#ifdef WINDOWS_ENABLED
    auto& job = *structures_worker_;
    if (job.trace) job.collecting = std::chrono::steady_clock::now();
    std::unique_lock lock(job.mutex);
    job.signal.wait(lock, [&] { return job.state == StructuresWorker::State::Complete; });
    if (job.trace) job.joined = std::chrono::steady_clock::now();
    world_.swap(job.world);
    shard_lab_->coordinator_.swap(job.coordinator);
    structures_in_flight_ = false;
    job.state = StructuresWorker::State::Idle;
    lock.unlock();
    simulation_time_ms_ = job.elapsed;
    if (job.failure) {
        shard_quarantined_ = true;
        record_native_failure("Structures worker", job.failure);
        last_stats_ = {};
        clear_observations();
        return false;
    }
    last_stats_ = job.stats;
    if (last_stats_.moved_cells || last_stats_.deferred_events ||
        shard_lab_->coordinator_->world_material_revision() != job.before) ++revision_;
    return true;
#else
    return false;
#endif
}
