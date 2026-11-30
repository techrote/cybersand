// Isolated research instrument. Executes the exact repository pool primitive.
// This is neither a World tick nor a physics step or application frame.
#include "native/src/persistent_worker_pool.hpp"
#include <chrono>
#include <ctime>
#include <iomanip>
#include <iostream>
#include <memory>
#include <string>

namespace {
using Clock = std::chrono::steady_clock;
struct Context { std::vector<std::uint64_t> values; unsigned work; std::uint64_t turn = 0; };
void task(void* opaque, std::size_t index) noexcept {
    auto& context = *static_cast<Context*>(opaque);
    auto value = context.values[index] ^ ((context.turn + 1) * 0x9e3779b97f4a7c15ULL);
    for (unsigned i = 0; i <= context.work; ++i) {
        value ^= value >> 12; value ^= value << 25; value ^= value >> 27;
        value *= 0x2545f4914f6cdd1dULL;
    }
    context.values[index] = value;
}
unsigned number(const std::string& value, unsigned maximum) {
    std::size_t end = 0;
    auto parsed = std::stoul(value, &end);
    if (end != value.size() || parsed > maximum) throw std::invalid_argument("bounded argument");
    return static_cast<unsigned>(parsed);
}
}
int main(int argc, char** argv) {
    try {
        unsigned workers=6, tasks=1, work=0, warmup=40, dispatches=400;
        bool observe=true;
        std::string policy="all-workers";
        for (int i=1; i<argc; i+=2) {
            if (i+1>=argc) throw std::invalid_argument("missing value");
            const std::string key=argv[i], value=argv[i+1];
            if (key=="--workers") workers=number(value,256);
            else if (key=="--tasks") tasks=number(value,4096);
            else if (key=="--work") work=number(value,10000000);
            else if (key=="--warmup") warmup=number(value,100000);
            else if (key=="--dispatches") dispatches=number(value,10000);
            else if (key=="--observe") observe=number(value,1)!=0;
            else if (key=="--policy") policy=value;
            else throw std::invalid_argument("unknown option");
        }
        if (!workers || !tasks || !dispatches || (policy!="serial" && policy!="all-workers" && policy!="actual-tasks"))
            throw std::invalid_argument("invalid workload");
        Context context{std::vector<std::uint64_t>(tasks,0x6a09e667f3bcc909ULL),work};
        std::unique_ptr<cybersand::detail::PersistentWorkerPool> pool;
        if (policy!="serial") pool=std::make_unique<cybersand::detail::PersistentWorkerPool>(workers,policy=="actual-tasks");
        auto execute=[&] {
            if (pool) pool->dispatch(tasks,&context,task);
            else for (std::size_t j=0;j<tasks;++j) task(&context,j);
        };
        for (unsigned i=0;i<warmup;++i) { context.turn=i; execute(); }
        std::vector<double> elapsed; elapsed.reserve(dispatches);
        std::vector<unsigned> participants; participants.reserve(dispatches);
        auto wall_start=Clock::now(); auto cpu_start=std::clock();
        for (unsigned i=0;i<dispatches;++i) {
            context.turn=warmup+i;
            auto begin=Clock::now(); execute();
            elapsed.push_back(std::chrono::duration<double,std::micro>(Clock::now()-begin).count());
            if (observe) participants.push_back(pool ? pool->participating_workers() : 1U);
        }
        auto cpu_seconds=double(std::clock()-cpu_start)/CLOCKS_PER_SEC;
        auto wall_seconds=std::chrono::duration<double>(Clock::now()-wall_start).count();
        auto completed_dispatches=pool ? pool->completed_dispatches() : warmup+dispatches;
        auto completed_tasks=pool ? pool->completed_tasks() : std::uint64_t(warmup+dispatches)*tasks;
        pool.reset(); // Teardown and serial oracle are outside reported measurements.
        Context expected{std::vector<std::uint64_t>(tasks,0x6a09e667f3bcc909ULL),work};
        for (unsigned i=0;i<warmup+dispatches;++i) {
            expected.turn=i;
            for (std::size_t j=0;j<tasks;++j) task(&expected,j);
        }
        bool correct=context.values==expected.values && completed_dispatches==warmup+dispatches && completed_tasks==std::uint64_t(warmup+dispatches)*tasks;
        std::uint64_t checksum=0; for (auto value:context.values) checksum=std::rotl(checksum,1)^value;
        std::cout<<std::setprecision(12)<<"{\"schema\":\"rr002-worker-pool-v2\",\"policy\":\""<<policy
          <<"\",\"pool_workers\":"<<(policy=="serial"?0:workers)<<",\"tasks_per_dispatch\":"<<tasks
          <<",\"arithmetic_rounds_per_task\":"<<work+1<<",\"warmup_dispatches\":"<<warmup<<",\"measured_dispatches\":"<<dispatches
          <<",\"completed_dispatches_including_warmup\":"<<completed_dispatches<<",\"completed_tasks_including_warmup\":"<<completed_tasks
          <<",\"participation_observation\":"<<(observe?"true":"false")<<",\"process_cpu_seconds\":"<<cpu_seconds
          <<",\"measured_loop_wall_seconds\":"<<wall_seconds<<",\"correct\":"<<(correct?"true":"false")
          <<",\"checksum_hex\":\""<<std::hex<<checksum<<std::dec<<"\",\"dispatch_usec\":[";
        for (std::size_t i=0;i<elapsed.size();++i) std::cout<<(i?",":"")<<elapsed[i];
        std::cout<<"],\"participating_workers\":[";
        for (std::size_t i=0;i<participants.size();++i) std::cout<<(i?",":"")<<participants[i];
        std::cout<<"]}\n";
        return correct?0:2;
    } catch (const std::exception& error) { std::cerr<<error.what()<<'\n'; return 1; }
}
