#include "materials.hpp"

#include <cstdint>
#include <iostream>
#include <limits>

using cybersand::Material;
using namespace cybersand::terramechanics;

namespace {
unsigned checks = 0;
unsigned failures = 0;
void check(bool condition, const char* message) {
    ++checks;
    if (!condition) { ++failures; std::cerr << "FAIL: " << message << '\n'; }
}

void mapping() {
    check(!classify_terrain(Material::Sand, false), "ordinary native materials are not opted in");
    check(classify_native_cell(Material::Stone, 0, true) == TerrainClass::Rock,
          "brace-aware Stone cannot enter gravel through cell classification");
    check(classify_native_cell(Material::Stone, 1, true) == TerrainClass::Gravel,
          "granular native Stone provides gravel");
    check(classify_terrain(Material::Sand, true, false) == TerrainClass::Sand, "dry Sand");
    check(classify_terrain(Material::Sand, true, true) == TerrainClass::WetSediment, "wet Sand");
    check(classify_terrain(Material::Paste, true) == TerrainClass::Mud, "Paste mud proxy");
    check(classify_terrain(Material::PackedSnow, true) == TerrainClass::Snow, "existing snow ID");
    check(classify_terrain(Material::Ice, true) == TerrainClass::Ice, "existing native Ice ID");
    check(rigid_terrain(TerrainClass::Ice) && !rigid_terrain(TerrainClass::Snow),
          "rigid Ice and compactable PackedSnow remain mechanically distinct");
    check(classify_terrain(Material::RawClay, true) == TerrainClass::Clay, "existing clay ID");
    check(classify_terrain(Material::Plant, true) == TerrainClass::Vegetation, "existing cover ID");
    check(classify_terrain(Material::Concrete, true) == TerrainClass::Rock, "concrete remains rigid");
    check(classify_terrain(Material::RedBrick, true) == TerrainClass::Rock, "brick remains rigid");
    for (const auto material : {Material::Water, Material::Empty, Material::Fire,
                               Material::Acid, Material::Slush, Material::Seed,
                               static_cast<Material>(10), static_cast<Material>(255)})
        check(!classify_terrain(material, true, true, true), "unsupported material refuses");
    check(!valid_terrain_class(static_cast<TerrainClass>(255)), "unknown terrain refuses");
    check(soil_profile(static_cast<TerrainClass>(255)).max_sinkage_cells == 0,
          "invalid enum cannot authorize deformation");
    for (std::size_t i = 0; i < kTerrainClassCount; ++i) {
        const auto& p = soil_profile(static_cast<TerrainClass>(i));
        check(p.friction_q8 <= 256 && p.slip_softening_q8 <= 256, "coefficient bounds");
        check(p.max_sinkage_cells <= 32, "profile depth bounded");
        check(p.shear_scale_q8 > 0 && p.erosion_threshold > 0, "nonzero shear scales");
    }
    const auto& rock = soil_profile(TerrainClass::Rock);
    const auto& gravel = soil_profile(TerrainClass::Gravel);
    const auto& sand = soil_profile(TerrainClass::Sand);
    const auto& mud = soil_profile(TerrainClass::Mud);
    const auto& snow = soil_profile(TerrainClass::Snow);
    const auto& clay = soil_profile(TerrainClass::Clay);
    const auto& ice = soil_profile(TerrainClass::Ice);
    check(ice.max_sinkage_cells==0 && ice.recovery_interval==0 && ice.cohesion==0 &&
          ice.friction_q8>0 && ice.friction_q8*8<rock.friction_q8,"Ice has rigid low finite friction profile");
    check(rock.max_sinkage_cells == 0 && rock.recovery_interval == 0, "rock static");
    check(gravel.base_bearing > sand.base_bearing && sand.base_bearing > mud.base_bearing &&
          mud.base_bearing > snow.base_bearing, "bearing classes are distinct");
    check(snow.compaction_strength > sand.compaction_strength, "snow packing raises support strongly");
    check(clay.cohesion > sand.cohesion && clay.recovery_interval > sand.recovery_interval,
          "clay maintains cohesive slower-recovering walls");
}

void history() {
    auto state = initial_history(Material::Sand, TerrainClass::Sand, 100);
    check(history_is_valid(state), "supported initial history");
    state.compaction_q8 = 75U * 256U;
    state.compaction_residual = 37;
    check(!refresh_history(state, Material::Sand, TerrainClass::Sand, 105), "same surface retains history");
    check(state.reference_y == 100 && state.compaction_q8 == 75U * 256U, "rut reference does not follow its floor");
    check(!refresh_history(state, Material::Sand, TerrainClass::WetSediment, 109), "wetting retains road memory");
    check(state.reference_y == 100 && state.compaction_residual == 37 && state.moisture == 255,
          "wet transition retains reference and compaction fraction");
    check(!refresh_history(state, Material::Sand, TerrainClass::Sand, 109), "drying retains road memory");
    check(state.compaction_q8 == 75U * 256U, "drying does not fabricate loose grains");
    check(refresh_history(state, Material::RawClay, TerrainClass::Clay, 90), "material replacement invalidates history");
    check(state.reference_y == 90 && state.compaction_q8 == 0 && state.compaction_residual == 0,
          "replacement gets new surface reference and no inherited road support");
    check(refresh_history(state, Material::Water, TerrainClass::Mud, 80), "Water cannot become mud via history");
    check(!state.valid, "unsupported material/class combination refused");
    check(!initial_history(Material::Sand, static_cast<TerrainClass>(255), 0).valid,
          "unknown terrain history refused");
    state = initial_history(Material::Sand, TerrainClass::Sand, std::numeric_limits<std::int64_t>::min());
    check(state.reference_y == std::numeric_limits<std::int64_t>::min(), "history does no unsafe coordinate arithmetic");
    state.compaction_q8 = 65535;
    check(!history_is_valid(state), "out-of-domain stored compaction is invalid");
    const auto bad = recover_history(state, {100, true, false});
    check(bad.processed_ticks == 0 && bad.deferred_ticks == 100 && !bad.changed,
          "malformed history cannot age or mutate");
}

void recovery() {
    auto mud = initial_history(Material::Paste, TerrainClass::Mud, 100);
    mud.compaction_q8 = 64U * 256U;
    auto dry = recover_history(mud, {64, false, false});
    auto wet = recover_history(mud, {64, true, false});
    check(dry.state.moisture == 191 && wet.state.moisture == 255, "bounded wetness/drought proxy");
    check(dry.state.compaction_q8 == mud.compaction_q8, "dry packed mud preserves compaction");
    check(wet.state.compaction_q8 < mud.compaction_q8, "wet mud relaxes compacted support");
    check(dry.slump_due && wet.slump_due, "unloaded mud permits local slump proposal");
    auto loaded = recover_history(mud, {64, true, true});
    check(!loaded.slump_due && loaded.state.compaction_q8 == mud.compaction_q8,
          "loaded terrain does not slump/recover beneath active footprint");
    const auto zero = recover_history(mud, {0, false, true});
    check(zero.state == mud && !zero.changed && !zero.slump_due, "zero duration is exact no-op");
    const auto huge = recover_history(mud, {std::numeric_limits<std::uint32_t>::max(), true, false});
    check(huge.processed_ticks == 64 && huge.deferred_ticks == std::numeric_limits<std::uint32_t>::max() - 64,
          "unbounded idle duration has explicit bounded work and deferred remainder");
    check(huge.state == wet.state, "no hidden catch-up proportional to elapsed time");
    auto snow = initial_history(Material::PackedSnow, TerrainClass::Snow, 100);
    snow.compaction_q8 = 200U * 256U;
    const auto packed = recover_history(snow, {64, true, false});
    check(packed.state.compaction_q8 == snow.compaction_q8, "packed snow route persists until native change");
    const auto no_rock = recover_history(initial_history(Material::Concrete, TerrainClass::Rock, 100),
                                         {64, true, false});
    check(!no_rock.slump_due, "rock does not recover/move");
    const auto no_ice = recover_history(initial_history(Material::Ice, TerrainClass::Ice, 100),
                                        {64,true,false});
    check(!no_ice.slump_due && no_ice.state.compaction_q8==0,"native Ice neither slumps nor compacts as soil");
    // Catch-up and splitting yield identical metadata for constant local inputs;
    // slump_due remains an eligibility bit, never a count of completed moves.
    for (const bool adjacent : {false, true}) {
        for (const bool is_loaded : {false, true}) {
            auto whole = recover_history(mud, {64, adjacent, is_loaded}).state;
            auto split = mud;
            for (unsigned i = 0; i < 64; ++i)
                split = recover_history(split, {1, adjacent, is_loaded}).state;
            check(whole == split, "constant-environment metadata is duration-partition invariant");
        }
    }
    auto almost_loose = mud;
    almost_loose.compaction_q8 = 1;
    almost_loose.compaction_residual = 255;
    const auto loose = recover_history(almost_loose, {64, true, false});
    check(loose.state.compaction_q8 == 0 && loose.state.compaction_residual == 0,
          "relaxation saturates without underflow or stale compaction fraction");
}

void vegetation_and_proposals() {
    auto plant = initial_history(Material::Plant, TerrainClass::Vegetation, 100);
    check(plant.cover == 255, "native vegetation starts with intact-cover proxy");
    check(crush_cover(plant, 0) == 0 && plant.cover == 255, "zero crush no-op");
    check(crush_cover(plant, 256) == 1 && plant.cover == 254, "explicit crush decreases cover metadata");
    check(crush_cover(plant, 65535) == 254 && plant.cover == 0, "heavy crush saturates");
    for (unsigned i = 0; i < 20; ++i) plant = recover_history(plant, {64, true, false}).state;
    check(plant.cover == 0 && plant.native_material == Material::Plant,
          "wet recovery neither creates biomass nor fabricates regrowth");
    auto sand = initial_history(Material::Sand, TerrainClass::Sand, 100);
    check(crush_cover(sand, 65535) == 0 && sand.cover == 0, "nonflora cannot acquire or lose cover");
    RecoveryNeighborhood n{false, true, true, 2, 2, false};
    check(propose_recovery_move(TerrainClass::Sand, true, n) == RecoveryMove::Left, "stable tie left");
    n.prefer_right = true;
    check(propose_recovery_move(TerrainClass::Sand, true, n) == RecoveryMove::Right, "explicit stable tie right");
    check(propose_recovery_move(TerrainClass::Clay, true, n) == RecoveryMove::None,
          "cohesive clay wall survives small two-cell drop");
    n.left_drop = 5;
    check(propose_recovery_move(TerrainClass::Clay, true, n) == RecoveryMove::Left,
          "clay can collapse on a sufficiently steep local edge");
    n.left_diagonal_empty = false;
    check(propose_recovery_move(TerrainClass::Clay, true, n) == RecoveryMove::None,
          "occupied destination refuses proposal");
    n.below_empty = true;
    check(propose_recovery_move(TerrainClass::Clay, true, n) == RecoveryMove::Down,
          "unsupported local grain can drop one cell");
    check(propose_recovery_move(TerrainClass::Sand, false, n) == RecoveryMove::None,
          "not-due means no proposal");
    check(propose_recovery_move(TerrainClass::Rock, true, n) == RecoveryMove::None,
          "rock never receives a lab slump move");
    check(propose_recovery_move(static_cast<TerrainClass>(255), true, n) == RecoveryMove::None,
          "unknown enum never receives a lab slump move");
}
}

int main() {
    mapping(); history(); recovery(); vegetation_and_proposals();
    std::cout << "terramechanics materials: " << checks << " checks, " << failures
              << " failures, SoilHistory=" << sizeof(SoilHistory) << " bytes\n";
    return failures == 0 ? 0 : 1;
}
