#include "cybersand/world.hpp"
#include <array>
#include <cstdio>
#include <limits>

namespace {
using namespace cybersand;
std::uint64_t checks{}, failures{};
void check(bool okay, const char* expression, int line) {
    ++checks;
    if (!okay) { ++failures; std::fprintf(stderr,"FAIL %d: %s\n",line,expression); }
}
#define CHECK(x) check((x), #x, __LINE__)

void exact(const World& world, std::int64_t x, std::int64_t y) {
    const World::StoredPayload scalar{world.stored_material(x,y),world.stored_state_a(x,y),
        world.stored_state_b(x,y),world.stored_temperature(x,y)};
    auto copied=world.stored_payload(x,y);
    CHECK(copied==scalar);
    copied={Material::Acid,99,127,-999};
    CHECK(world.stored_payload(x,y)==scalar);
}

void specimen(std::int32_t chunk_size, std::int16_t ambient) {
    WorldConfig config;
    config.chunk_size=chunk_size;config.ambient_temperature=ambient;
    config.worker_threads=1;
    World world(config);
    const std::array<std::int64_t,13> coordinates{
        -1'000'000'003LL,-257,-129,-128,-65,-1,0,1,63,64,127,128,1'000'000'007LL};
    for (const auto y:coordinates) for (const auto x:coordinates) exact(world,x,y);
    world.reserve_region({-2*chunk_size,-2*chunk_size,4*chunk_size,4*chunk_size});
    for (const auto y:coordinates) for (const auto x:coordinates) exact(world,x,y);
    world.configure_transient_obstacles({-128,-8,384,16});
    std::uint16_t authored=0;
    for (std::uint16_t id=0;id<kMaterialDefinitions.size();++id) {
        if (!valid_material(id)) continue; // Preserve reserved catalogue IDs.
        const auto material=static_cast<Material>(id);
        const auto x=static_cast<std::int64_t>(id)-100;
        const auto y=static_cast<std::int64_t>(id%7)-3;
        const auto a=static_cast<std::uint16_t>(material==Material::Water
            ? config.water_experiment_policy.maximum() : (id*17U)%256U);
        const auto b=static_cast<std::uint8_t>(material==Material::Water ? 0U : (id*31U)%256U);
        // Empty carries no authored inventory; its setter can truthfully be
        // an unchanged no-op. Other nonzero catalogue tuples must be written.
        const auto changed=world.set_cell_state(x,y,material,a,b);
        CHECK(changed || material==Material::Empty);
        exact(world,x,y);
        for (const auto temperature:{std::numeric_limits<std::int16_t>::min(),
                                    static_cast<std::int16_t>(-173),ambient,
                                    static_cast<std::int16_t>(2800),
                                    std::numeric_limits<std::int16_t>::max()}) {
            world.set_temperature(x,y,temperature);
            exact(world,x,y);
        }
        CHECK(world.set_transient_obstacle(x,y,1));
        CHECK(world.get(x,y)==Material::Wall);
        exact(world,x,y); // Stored observation must not become visible Wall.
        CHECK(world.stored_payload(x,y).material==material);
        ++authored;
    }
    CHECK(authored+1==kMaterialDefinitions.size());
    CHECK(!valid_material(10)); // No reserved identity becomes material.
    world.clear_transient_obstacles();
    world.reserve_temperature_region({chunk_size,chunk_size,chunk_size,chunk_size});
    for (const auto y:coordinates) for (const auto x:coordinates) exact(world,x,y);
    // Sparse chunks outside the directory use the existing fallback lookup.
    CHECK(world.set_cell_state(coordinates.front(),coordinates.back(),Material::Wood,187,221));
    world.set_temperature(coordinates.front(),coordinates.back(),-1276);
    exact(world,coordinates.front(),coordinates.back());
    CHECK(world.stored_payload(coordinates.front(),coordinates.back())==
        (World::StoredPayload{Material::Wood,187,221,-1276}));
}
}

int main() {
    for (const auto size:{64,128,256})
        for (const auto ambient:{static_cast<std::int16_t>(200),static_cast<std::int16_t>(-123)})
            specimen(size,ambient);
    std::printf("{\"test\":\"object_shard_stored_payload\",\"checks\":%llu,\"failures\":%llu,\"catalogue_slots\":%zu}\n",
        static_cast<unsigned long long>(checks),static_cast<unsigned long long>(failures),kMaterialDefinitions.size());
    return failures ? 1 : 0;
}
