#include "cybersand/object_shard_contact.hpp"
#include <algorithm>
#include <bit>
#include <chrono>
#include <cstdio>
#include <cstdlib>
#include <vector>

// Exact occupied motion-domain query cost only; excludes native/physical owner
// stepping, source admission and rendering. Full and sparse carrier geometry
// are preserved; changing Product occupancy must not require rigid rebuilding.
using namespace cybersand;
using namespace cybersand::object_shard;
namespace {
using Clock = std::chrono::steady_clock;
void require(Outcome result) { if (result != Outcome::Accepted) std::abort(); }
std::uint64_t consumed{};
void read(const Shard& shard) {
    const auto domain = contact::motion_domain(shard);
    if (!domain.valid) std::abort();
    consumed += std::bit_cast<std::uint64_t>(domain.radius) ^
        std::bit_cast<std::uint64_t>(domain.rotation_radius) ^
        std::bit_cast<std::uint64_t>(domain.reference.x) ^
        std::bit_cast<std::uint64_t>(domain.reference.y);
}
void run(unsigned bodies, unsigned side, bool one_dirty) {
    Limits limits; limits.max_shards = 16; limits.max_total_area = 65536;
    Registry registry(limits); std::vector<Handle> handles;
    for (unsigned body = 0; body < bodies; ++body) {
        Handle handle; require(registry.prepare({std::int64_t(body*128), 0,
            static_cast<std::uint16_t>(side), static_cast<std::uint16_t>(side)}, 1, handle));
        auto* shard = registry.find(handle);
        for (unsigned y = 2; y < side-2; ++y) for (unsigned x = 2; x < side-2; ++x)
            require(shard->set_cell(y*side+x, {Material::RedBrick,0,0,200}, Role::Structural, 1));
        require(registry.finish_preparation(handle)); handles.push_back(handle); read(*shard);
    }
    constexpr unsigned samples = 101, repetitions = 8;
    std::vector<std::uint64_t> times; times.reserve(samples);
    for (unsigned sample = 0; sample < samples; ++sample) {
        if (one_dirty) {
            const bool add = (sample/bodies)%2 == 0;
            require(registry.find(handles[sample%bodies])->set_cell(0,
                {add ? Material::Fire : Material::Empty, static_cast<std::uint16_t>(add ? 32 : 0),0,200},
                add ? Role::Product : Role::Empty, sample+2));
        }
        const auto started = Clock::now();
        for (unsigned repeat = 0; repeat < repetitions; ++repeat)
            for (auto handle : handles) read(*registry.find(handle));
        times.push_back(static_cast<std::uint64_t>(std::chrono::duration_cast<std::chrono::nanoseconds>(Clock::now()-started).count()));
    }
    auto sorted = times; std::sort(sorted.begin(), sorted.end());
    std::printf("{\"scope\":\"exact_occupied_motion_domain_batch\",\"bodies\":%u,\"area_each\":%u,\"one_product_boundary_dirty_per_sample\":%s,\"repetitions\":%u,\"p50_ns\":%llu,\"p95_ns\":%llu,\"p99_ns\":%llu,\"max_ns\":%llu,\"samples_ns\":[",
        bodies, side*side, one_dirty ? "true" : "false", repetitions,
        static_cast<unsigned long long>(sorted[50]), static_cast<unsigned long long>(sorted[95]),
        static_cast<unsigned long long>(sorted[99]), static_cast<unsigned long long>(sorted.back()));
    for (unsigned sample = 0; sample < samples; ++sample)
        std::printf("%s%llu", sample ? "," : "", static_cast<unsigned long long>(times[sample]));
    std::puts("]}");
}
}
int main() {
    for (const auto bodies : {1U, 4U, 16U}) for (const auto side : {8U, 16U, 64U})
        for (const auto dirty : {false, true}) run(bodies, side, dirty);
    std::printf("{\"motion_domain_consumed\":\"%llu\"}\n", static_cast<unsigned long long>(consumed));
}
