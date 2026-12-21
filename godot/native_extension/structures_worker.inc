// The slot owns both sides of the same-World attachment until collection.
// The worker never dereferences the Godot adapter. Only the owner thread
// mutates the lease and publishes a completed interval.
struct CyberNativeCellWorld::StructuresWorker {
#ifdef WINDOWS_ENABLED
    std::unique_ptr<cybersand::World> world;
    std::unique_ptr<cybersand::object_shard::Coordinator> coordinator;
    cybersand::TickStats stats{};
    std::uint64_t before{};
    std::chrono::steady_clock::time_point start;
    double elapsed{};
    const char* failure{};
    std::mutex mutex;
    std::condition_variable signal;
    enum class State { Idle, Submitted, Complete, Stop } state{State::Idle};
    std::thread thread;

    StructuresWorker() : thread([this] {
        std::unique_lock lock(mutex);
        for (;;) {
            signal.wait(lock, [this] { return state == State::Submitted || state == State::Stop; });
            if (state == State::Stop) return;
            lock.unlock();
            try {
                using cybersand::object_shard::Outcome;
                stats = world->tick();
                if (coordinator->set_protected_motion_claims({}).outcome != Outcome::Accepted)
                    failure = "motion census refused";
                else if (coordinator->after_owner_world_tick().outcome != Outcome::Accepted)
                    failure = "post-tick Structures service refused";
            } catch (...) {
                failure = "native Structures worker exception";
            }
            elapsed = std::chrono::duration<double, std::milli>(
                std::chrono::steady_clock::now() - start).count();
            lock.lock();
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
    std::unique_lock lock(job.mutex);
    job.signal.wait(lock, [&] { return job.state == StructuresWorker::State::Complete; });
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
