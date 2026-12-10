// The production header's real non-Windows contract. No priority emulation.
#include <atomic>
#include <barrier>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <latch>
#include <memory>
#include <thread>
#include <vector>
#include "worker_owner_priority_scope.hpp"

using Scope = cybersand::host::experiment::WorkerOwnerPriorityScope;
static int checks = 0;
static void check(bool value, const char* label) {
    ++checks;
    if (!value) { std::fprintf(stderr, "FAIL %s\n", label); std::abort(); }
}
int main() {
    {
        Scope scope;
        auto value = scope.snapshot();
        check(!value.supported && !value.enter_attempted && !value.active && !value.restore_required,
              "constructor is inert on non-Windows");
        value = scope.enter(true);
        check(value.main_thread_refused && !value.entered && std::strcmp(value.phase, "refused") == 0,
              "Main refusal remains explicit");
        value = scope.enter(false);
        check(value.reenter_refused && value.enter_calls == 2 && !value.entered, "no reentry after refusal");
    }
    for (int population = 1; population <= 32; ++population) {
        std::vector<std::unique_ptr<Scope>> scopes;
        std::vector<Scope::Status> entries(population), exits(population);
        for (int i = 0; i < population; ++i) scopes.push_back(std::make_unique<Scope>());
        std::barrier gate(population + 1);
        std::atomic<bool> observing{true};
        std::atomic<unsigned> snapshots{0};
        std::latch observer_started(1);
        std::thread observer([&] {
            (void)scopes.front()->snapshot(); snapshots.fetch_add(1); observer_started.count_down();
            while (observing.load(std::memory_order_acquire)) {
                for (auto& scope : scopes) {
                    const auto value = scope->snapshot();
                    if (value.active || value.restore_required || value.supported) std::abort();
                    snapshots.fetch_add(1, std::memory_order_relaxed);
                }
                std::this_thread::yield();
            }
        });
        observer_started.wait();
        std::vector<std::thread> workers;
        for (int i = 0; i < population; ++i) workers.emplace_back([&, i] {
            entries[i] = scopes[i]->enter(false);
            gate.arrive_and_wait();
            exits[i] = scopes[i]->finish();
        });
        gate.arrive_and_wait();
        for (auto& worker : workers) worker.join();
        observing.store(false, std::memory_order_release); observer.join();
        check(snapshots.load() > 0, "live snapshots actually exercised");
        for (int i = 0; i < population; ++i) {
            check(!entries[i].supported && !entries[i].entered &&
                  std::strcmp(entries[i].phase, "inapplicable") == 0 &&
                  std::strcmp(entries[i].reason, "windows_only") == 0, "Linux never applies Windows policy");
            check(exits[i].finish_calls == 1 && !exits[i].active && !exits[i].restore_required &&
                  !exits[i].handle_open && !exits[i].apply_called, "joined non-Windows lifecycle remains inert");
        }
    }
    std::printf("PASS worker owner policy portable: %d checks; populations 1..32; no Windows policy or timing claim\n", checks);
}
