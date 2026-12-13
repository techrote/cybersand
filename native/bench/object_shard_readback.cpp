#include "cybersand/object_shard.hpp"
#include <algorithm>
#include <chrono>
#include <cstdio>
#include <cstdlib>
#include <vector>

// Matched source benchmark of exact readback work. This is not owner interval,
// admission, frame time or a physical-machine throughput qualification.
using namespace cybersand;
using namespace cybersand::object_shard;
namespace {
using Clock=std::chrono::steady_clock;
void require(Outcome actual) { if (actual!=Outcome::Accepted) std::abort(); }
std::uint64_t consume{};
void run(unsigned bodies,unsigned side,bool one_dirty) {
    Limits limits;limits.max_shards=16;limits.max_total_area=65536;Registry registry(limits);
    std::vector<Handle> handles;
    for (unsigned body=0;body<bodies;++body) {
        Handle h;require(registry.prepare({std::int64_t(body*128),0,
            static_cast<std::uint16_t>(side),static_cast<std::uint16_t>(side)},1,h));
        auto* shard=registry.find(h);
        for (std::size_t cell=0;cell<shard->area();++cell)
            require(shard->set_cell(cell,{Material::RedBrick,0,0,200},Role::Structural,1));
        require(registry.finish_preparation(h));handles.push_back(h);
        consume^=shard->payload_digest();
    }
    constexpr unsigned samples=101,repetitions=8;
    std::vector<std::uint64_t> times;times.reserve(samples);
    for (unsigned sample=0;sample<samples;++sample) {
        if (one_dirty) require(registry.find(handles[sample%bodies])->set_due(0,100+sample));
        const auto start=Clock::now();
        for (unsigned repeat=0;repeat<repetitions;++repeat)
            for (auto h:handles) consume+=registry.find(h)->payload_digest();
        times.push_back(static_cast<std::uint64_t>(std::chrono::duration_cast<std::chrono::nanoseconds>(Clock::now()-start).count()));
    }
    auto sorted=times;std::sort(sorted.begin(),sorted.end());
    std::printf("{\"scope\":\"exact_payload_digest_batch\",\"bodies\":%u,\"area_each\":%u,\"one_clock_dirty_per_sample\":%s,\"repetitions\":%u,\"p50_ns\":%llu,\"p95_ns\":%llu,\"p99_ns\":%llu,\"max_ns\":%llu,\"samples_ns\":[",
        bodies,side*side,one_dirty?"true":"false",repetitions,
        static_cast<unsigned long long>(sorted[50]),static_cast<unsigned long long>(sorted[95]),
        static_cast<unsigned long long>(sorted[99]),static_cast<unsigned long long>(sorted.back()));
    for (unsigned i=0;i<samples;++i) std::printf("%s%llu",i?",":"",static_cast<unsigned long long>(times[i]));
    std::puts("]}");
}
}
int main() {
    for (const auto bodies:{1U,4U,16U}) for (const auto side:{8U,16U,64U})
        for (const auto dirty:{false,true}) run(bodies,side,dirty);
    std::printf("{\"digest_consumed\":\"%llu\"}\n",static_cast<unsigned long long>(consume));
}
