#pragma once
#include <condition_variable>
#include <functional>
#include <mutex>
#include <thread>

namespace cybersand {

// One thread that does one job at a time beside its owner. The job may touch only what the
// owner leaves alone until wait() returns; a job is never dropped and never overtakes another.
// The thread starts with the first job. All calls come from one owner at a time.
class Beside {
public:
    Beside() = default;
    Beside(const Beside&) = delete;
    Beside& operator=(const Beside&) = delete;
    ~Beside() {
        { std::lock_guard lock(mutex_); stopping_ = true; }
        changed_.notify_all();
        if (thread_.joinable()) thread_.join();
    }
    void start(std::function<void()> job) {
        wait();
        if (!thread_.joinable()) thread_ = std::thread([this] { run(); });
        { std::lock_guard lock(mutex_); job_ = std::move(job); busy_ = true; }
        changed_.notify_all();
    }
    void wait() {
        std::unique_lock lock(mutex_);
        changed_.wait(lock, [this] { return !busy_; });
    }

private:
    void run() {
        std::unique_lock lock(mutex_);
        for (;;) {
            changed_.wait(lock, [this] { return stopping_ || busy_; });
            if (!busy_) return; // A job already given is finished first.
            const auto job = std::move(job_);
            lock.unlock();
            job();
            lock.lock();
            busy_ = false;
            changed_.notify_all();
        }
    }
    std::mutex mutex_;
    std::condition_variable changed_;
    std::function<void()> job_;
    bool busy_{}, stopping_{};
    std::thread thread_;
};

} // namespace cybersand
