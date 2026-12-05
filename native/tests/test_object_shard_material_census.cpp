#include "cybersand/world.hpp"
#include <cstdio>
#include <limits>

namespace {
using namespace cybersand;
unsigned checks{}, failures{};
constexpr auto fire=static_cast<std::uint8_t>(Material::Fire);
void check(bool value, const char* expression, int line) {
    ++checks;
    if (!value) { ++failures; std::fprintf(stderr,"FAIL %d: %s\n",line,expression); }
}
#define CHECK(value) check((value),#value,__LINE__)
}

int main() {
    WorldConfig config;
    config.chunk_size=64;
    config.worker_threads=1;
    World world(config);
    const RectI64 viewport{0,0,64,64};
    auto empty=world.material_census(viewport,4096);
    CHECK(empty.complete && empty.scanned_cells==0 && empty.material_cells[fire]==0);
    world.set(5,5,Material::Fire);
    world.set(6,5,Material::Fire);
    world.set(5,-1,Material::Fire);
    world.set(5,-65,Material::Fire);
    world.set(-1,5,Material::Sand);
    world.set(64,63,Material::Wood);
    CHECK(world.set_cell_state(64,64,Material::Water,17,0));
    world.configure_transient_obstacles(viewport);
    CHECK(world.set_transient_obstacle(5,5,1));
    CHECK(world.get(5,5)==Material::Wall && world.stored_material(5,5)==Material::Fire);
    const auto before_hash=world.physical_state_hash();
    const auto before_ledger=world.quantity_ledger();
    const auto before_tick=world.completed_tick_index();
    const auto census=world.material_census(viewport,4'194'304);
    CHECK(census.complete);
    CHECK(census.scanned_cells==census.resident_chunks*64*64);
    CHECK(census.material_cells==before_ledger.material_cells);
    CHECK(census.material_cells[fire]==4 && census.outside_region_cells[fire]==2);
    CHECK(census.material_cells[2]==1 && census.outside_region_cells[2]==1);
    CHECK(census.material_cells[7]==1 && census.outside_region_cells[7]==1);
    CHECK(census.material_cells[3]==1 && census.outside_region_cells[3]==1);
    CHECK(census.material_cells[0]==0 && census.outside_region_cells[0]==0);
    const auto exact=world.material_census(viewport,census.scanned_cells);
    CHECK(exact.complete && exact.material_cells==census.material_cells);
    const auto short_read=world.material_census(viewport,census.scanned_cells-1);
    CHECK(!short_read.complete && short_read.scanned_cells==0);
    CHECK(short_read.material_cells[fire]==0 && short_read.outside_region_cells[fire]==0);
    CHECK(!world.material_census({0,0,0,64},census.scanned_cells).complete);
    CHECK(!world.material_census({0,0,64,-1},census.scanned_cells).complete);
    const auto signed_region=world.material_census({-64,-64,128,128},census.scanned_cells);
    CHECK(signed_region.complete && signed_region.outside_region_cells[fire]==1);
    CHECK(signed_region.outside_region_cells[2]==0 && signed_region.outside_region_cells[7]==1);
    const auto extreme=world.material_census({std::numeric_limits<std::int64_t>::max(),
        std::numeric_limits<std::int64_t>::min(),64,64},census.scanned_cells);
    CHECK(extreme.complete && extreme.outside_region_cells==extreme.material_cells);
    CHECK(world.physical_state_hash()==before_hash);
    CHECK(world.quantity_ledger()==before_ledger && world.completed_tick_index()==before_tick);
    std::printf("%u checks, %u failures\n",checks,failures);
    return failures ? 1 : 0;
}
