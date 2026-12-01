#include "cybersand/airframe_aerodynamics.hpp"
#include <array>
#include <chrono>
#include <cmath>
#include <cstdlib>
#include <iomanip>
#include <iostream>
#include <map>
#include <new>
#include <stdexcept>
#include <string>
#include <string_view>
#include <vector>

// Keep ASan's ordinary allocation interception intact. The non-sanitized
// executable independently counts successful hot-path allocation requests;
// ASan/UBSan execute the same geometry/force/lifetime corpus without overriding it.
#if defined(__has_feature)
#if __has_feature(address_sanitizer)
#define AIRFRAME_AERO_TEST_ASAN 1
#endif
#endif
#if defined(__SANITIZE_ADDRESS__)
#define AIRFRAME_AERO_TEST_ASAN 1
#endif

namespace allocation_probe {
thread_local bool watching = false;
thread_local std::size_t calls = 0;
}
#if !defined(AIRFRAME_AERO_TEST_ASAN)
#if defined(__GNUC__) || defined(__clang__)
#define AIRFRAME_TEST_NOINLINE __attribute__((noinline))
#else
#define AIRFRAME_TEST_NOINLINE
#endif
AIRFRAME_TEST_NOINLINE void* operator new(std::size_t size) {
    if (allocation_probe::watching) ++allocation_probe::calls;
    if (void* result = std::malloc(size ? size : 1)) return result;
    throw std::bad_alloc();
}
AIRFRAME_TEST_NOINLINE void* operator new[](std::size_t size) { return ::operator new(size); }
AIRFRAME_TEST_NOINLINE void operator delete(void* pointer) noexcept { std::free(pointer); }
AIRFRAME_TEST_NOINLINE void operator delete[](void* pointer) noexcept { ::operator delete(pointer); }
AIRFRAME_TEST_NOINLINE void operator delete(void* pointer, std::size_t) noexcept { ::operator delete(pointer); }
AIRFRAME_TEST_NOINLINE void operator delete[](void* pointer, std::size_t) noexcept { ::operator delete(pointer); }
#undef AIRFRAME_TEST_NOINLINE
#endif

namespace {
using namespace cybersand::airframe_lab;
std::size_t assertions = 0;
std::vector<std::string> cases;
std::map<std::string, double> metrics;

void require(bool valid, const char* reason) {
    ++assertions;
    if (!valid) throw std::runtime_error(reason);
}
bool near(double actual, double expected, double tolerance = 1e-10) {
    return std::isfinite(actual) && std::isfinite(expected) &&
        std::abs(actual - expected) <= tolerance * std::max({1., std::abs(actual), std::abs(expected)});
}
void point_near(Point actual, Point expected, const char* reason) {
    require(near(actual.x, expected.x) && near(actual.y, expected.y), reason);
}
Model fixture(Fixture which = Fixture::Monoplane) {
    Model model;
    const auto result = model.restore(make_fixture(which));
    require(result.accepted, "authored fixture must restore");
    return model;
}
std::size_t region_id(const Model& model, const std::string& id) {
    for (std::size_t i = 0; i < model.state().regions.size(); ++i)
        if (model.state().regions[i].id == id) return i;
    throw std::runtime_error("required fixture region missing: " + id);
}
const AerodynamicSurface& surface(const AerodynamicState& state, std::string_view id) {
    for (const auto& row : state.surfaces) if (row.id == id) return row;
    throw std::runtime_error("aerodynamic region missing: " + std::string(id));
}
void remove(Model& model, std::span<const std::uint16_t> indices) {
    std::vector<Damage> edits;
    for (const auto index : indices) edits.push_back({index, std::numeric_limits<std::uint16_t>::max()});
    const auto result = model.damage(edits, model.state().revision);
    require(result.accepted && result.changed_cells == indices.size(), "exact damage fixture refused or omitted");
}
void remove_one(Model& model, std::uint16_t index) {
    const std::array<std::uint16_t, 1> indices{index};
    remove(model, indices);
}
std::vector<std::uint16_t> region_cells(const Model& model, const std::string& name) {
    const auto mask = static_cast<std::uint16_t>(1U << region_id(model, name));
    std::vector<std::uint16_t> indices;
    for (const auto& cell : model.snapshot().cells)
        if (cell.initial_strength && cell.custody == Custody::Airframe && (cell.region_mask & mask))
            indices.push_back(cell.index);
    return indices;
}
void update(Aerodynamics& aero, const Model& model) {
    const auto result = aero.update(model);
    require(result.accepted && aero.state().valid, "aerodynamic state refused authoritative fixture");
}
double lift_moment(const AerodynamicForces& forces, Point com) {
    double total = 0;
    for (std::size_t i = 0; i < forces.surface_count; ++i) {
        const auto& row = forces.surfaces[i];
        total += (row.lift_point.x - com.x) * row.lift.y - (row.lift_point.y - com.y) * row.lift.x;
    }
    return total;
}
void mass_oracle(const Model& model, const AerodynamicState& state) {
    double mass = 0;
    Point com;
    for (const auto& cell : model.snapshot().cells) if (cell.custody == Custody::Airframe) {
        mass += cell.mass;
        com.x += cell.mass * cell.center.x;
        com.y += cell.mass * cell.center.y;
    }
    if (mass > 0) { com.x /= mass; com.y /= mass; }
    double inertia = 0;
    // Direct moment about the independently summed COM, rather than the
    // production model's origin-moment subtraction, supplies a second oracle.
    for (const auto& cell : model.snapshot().cells) if (cell.custody == Custody::Airframe) {
        const double dx = cell.center.x - com.x, dy = cell.center.y - com.y;
        inertia += cell.mass * (dx * dx + dy * dy + 1. / 6.);
    }
    require(near(state.properties.mass, mass), "aerodynamic mass must equal native retained matter");
    point_near(state.properties.center_of_mass, com, "mass-weighted COM oracle mismatch");
    require(near(state.properties.inertia, inertia), "unit-square inertia oracle mismatch");
    require(model.snapshot().ledger.cell_error == 0 && near(model.snapshot().ledger.mass_error, 0),
        "damage-to-aerodynamics must preserve material custody accounting");
}
std::uint16_t interior_skin(const Model& model, const std::string& name) {
    const auto mask = static_cast<std::uint16_t>(1U << region_id(model, name));
    const auto& source = model.snapshot();
    for (const auto& cell : source.cells) {
        const int x = cell.index % source.width, y = cell.index / source.width;
        if (cell.role != Role::Skin || !cell.supported || !(cell.region_mask & mask) ||
            x == 0 || y == 0 || x + 1 >= source.width || y + 1 >= source.height) continue;
        bool inside = true;
        for (const int offset : {-1, 1, -source.width, source.width}) {
            const auto& neighbor = source.cells[static_cast<std::size_t>(int(cell.index) + offset)];
            inside = inside && neighbor.initial_strength && (neighbor.region_mask & mask);
        }
        if (inside) return cell.index;
    }
    throw std::runtime_error("no interior skin specimen");
}

void intact_fixtures_and_force_oracles() {
    cases.push_back("four_intact_fixtures_qA_and_mass_oracles");
    for (const auto which : {Fixture::Monoplane, Fixture::Glider, Fixture::TwinEngine, Fixture::Heavy}) {
        auto model = fixture(which);
        Aerodynamics aero;
        update(aero, model);
        const auto& state = aero.state();
        require(state.effective_area > 0 && near(state.effective_area, state.reference_area),
            "intact supported wing/tail geometry must retain full passive area");
        require(near(state.left_effective_area, state.right_effective_area), "intact bilateral fixture area mismatch");
        for (const auto& row : state.surfaces) {
            require(near(row.area_fraction, 1) && near(row.supported_fraction, 1), "intact region must be retained and supported");
            require(near(row.leading_edge_loss, 0) && near(row.trailing_edge_loss, 0) && near(row.roughness, 0),
                "pristine regions cannot have invented scars or missing edges");
            if (row.kind == RegionKind::Control) require(near(row.control_authority, 1), "intact control authority");
        }
        AerodynamicProxyInput input;
        input.dynamic_pressure = 2.5;
        input.lift_coefficient = .8;
        const auto forces = aero.neutral_forces(input);
        require(forces.valid && forces.surface_count == state.surfaces.size(), "all regions require bounded force receipts");
        point_near(forces.lift, {0, -2.5 * .8 * state.reference_area}, "independent intact qA lift equation");
        require(near(lift_moment(forces, state.properties.center_of_mass), 0), "balanced intact lift must have no planar wing moment");
        double torque = 0;
        Point total;
        for (std::size_t i = 0; i < forces.surface_count; ++i) {
            const auto& f = forces.surfaces[i];
            const Point com = state.properties.center_of_mass;
            torque += (f.lift_point.x - com.x) * (f.lift.y + f.control.y) -
                (f.lift_point.y - com.y) * (f.lift.x + f.control.x) +
                (f.drag_point.x - com.x) * f.drag.y - (f.drag_point.y - com.y) * f.drag.x;
            total.x += f.lift.x + f.drag.x + f.control.x;
            total.y += f.lift.y + f.drag.y + f.control.y;
        }
        require(near(forces.total_torque, torque), "independent sum of force moments about current COM");
        point_near(forces.total_force, total, "independent sum of local forces");
        input.dynamic_pressure *= 2;
        const auto doubled = aero.neutral_forces(input);
        point_near(doubled.total_force, {forces.total_force.x * 2, forces.total_force.y * 2}, "dynamic-pressure scaling");
        require(near(doubled.total_torque, forces.total_torque * 2), "moment must scale with dynamic pressure");
        mass_oracle(model, state);
        metrics[std::string(fixture_name(which)) + "_passive_area"] = state.reference_area;
        metrics[std::string(fixture_name(which)) + "_mass"] = state.properties.mass;
    }
}

void skin_hole_and_edge_topology() {
    cases.push_back("skin_hole_drag_and_matched_leading_trailing_edge_loss");
    auto model = fixture();
    Aerodynamics aero;
    update(aero, model);
    const auto initial = aero.state();
    const auto hole = interior_skin(model, "left_wing");
    remove_one(model, hole);
    update(aero, model);
    const auto& intact = surface(initial, "left_wing");
    const auto& torn = surface(aero.state(), "left_wing");
    require(near(torn.effective_area, intact.effective_area - 1), "skin puncture must remove exactly its own supported area");
    require(torn.root_connected && torn.newly_exposed_edges == 4, "interior puncture must expose four bounded local edges");
    require(torn.drag_coefficient > intact.drag_coefficient && torn.lift_modifier < intact.lift_modifier,
        "puncture must affect shape coefficients before major failure");
    require(torn.retained_area * torn.drag_coefficient > intact.retained_area * intact.drag_coefficient,
        "small hole specimen must actually increase drag, not merely print a higher coefficient");
    require(near(surface(aero.state(), "right_wing").effective_area, surface(initial, "right_wing").effective_area),
        "left skin hole must not symmetrically scale the undamaged right wing");
    metrics["puncture_drag_ratio"] = torn.retained_area * torn.drag_coefficient / (intact.retained_area * intact.drag_coefficient);
    mass_oracle(model, aero.state());

    const auto pristine = make_fixture(Fixture::Monoplane);
    Model original;
    require(original.restore(pristine).accepted, "edge test fixture");
    const auto mask = static_cast<std::uint16_t>(1U << region_id(original, "left_wing"));
    std::uint16_t leading = kNoCell, trailing = kNoCell;
    for (int x = 0; x < pristine.width && leading == kNoCell; ++x) {
        std::uint16_t first = kNoCell, last = kNoCell;
        for (int y = 0; y < pristine.height; ++y) {
            const auto index = static_cast<std::uint16_t>(y * pristine.width + x);
            if (pristine.authored[index].material && (pristine.authored[index].region_mask & mask)) {
                if (first == kNoCell) first = index;
                last = index;
            }
        }
        if (first != kNoCell && first != last && pristine.authored[first].role == Role::Skin &&
            pristine.authored[last].role == Role::Skin) { leading = first; trailing = last; }
    }
    require(leading != kNoCell && trailing != kNoCell, "matched nonstructural leading/trailing witnesses");
    auto leading_model = fixture(), trailing_model = fixture();
    remove_one(leading_model, leading); remove_one(trailing_model, trailing);
    Aerodynamics leading_aero, trailing_aero;
    update(leading_aero, leading_model); update(trailing_aero, trailing_model);
    const auto& l = surface(leading_aero.state(), "left_wing");
    const auto& t = surface(trailing_aero.state(), "left_wing");
    require(near(l.effective_area, t.effective_area), "matched one-cell edge damage must remove equal areas");
    require(l.leading_edge_loss > 0 && near(l.trailing_edge_loss, 0), "leading edge topology missing");
    require(t.trailing_edge_loss > 0 && near(t.leading_edge_loss, 0), "trailing edge topology missing");
    require(l.lift_modifier < t.lift_modifier && l.stall_modifier < t.stall_modifier && l.drag_coefficient > t.drag_coefficient,
        "equal missing area must retain explicit leading/trailing damage distinction");
}

void mirrored_wingtip_and_spar_damage() {
    cases.push_back("mirrored_wingtip_asymmetry_and_spar_hierarchy");
    auto left = fixture(), right = fixture();
    const auto left_bounds = left.state().regions[region_id(left, "left_wing")].bounds;
    const auto right_bounds = right.state().regions[region_id(right, "right_wing")].bounds;
    const int width = std::max(1, left_bounds.width / 4);
    require(left.remove_rect({left_bounds.x, left_bounds.y, width, left_bounds.height}).accepted, "left wingtip cut");
    require(right.remove_rect({right_bounds.x + right_bounds.width - width, right_bounds.y, width, right_bounds.height}).accepted,
        "right wingtip cut");
    Aerodynamics la, ra;
    update(la, left); update(ra, right);
    const auto lf = la.neutral_forces({}), rf = ra.neutral_forces({});
    const double left_moment = lift_moment(lf, la.state().properties.center_of_mass);
    const double right_moment = lift_moment(rf, ra.state().properties.center_of_mass);
    require(left_moment < 0 && right_moment > 0, "mirrored wing damage must yield opposite actual lift moments");
    require(near(left_moment, -right_moment), "mirror force moments must agree after mass/COM changes");
    require(near(la.state().effective_area, ra.state().effective_area), "mirror specimens must retain equal total area");
    require(la.state().left_effective_area < la.state().right_effective_area, "left area must remain separate");
    require(ra.state().right_effective_area < ra.state().left_effective_area, "right area must remain separate");
    metrics["left_wingtip_lift_moment"] = left_moment;
    metrics["right_wingtip_lift_moment"] = right_moment;
    mass_oracle(left, la.state()); mass_oracle(right, ra.state());

    auto skin_model = fixture(), spar_model = fixture();
    const auto wing = spar_model.state().regions[region_id(spar_model, "left_wing")];
    const int root_x = wing.root % spar_model.state().width;
    std::vector<std::uint16_t> spar_cut;
    for (const auto& cell : spar_model.snapshot().cells) {
        const int y = cell.index / spar_model.state().width;
        if (cell.index % spar_model.state().width == root_x && y >= wing.bounds.y &&
            y < wing.bounds.y + wing.bounds.height && cell.initial_strength && load_bearing(cell.role))
            spar_cut.push_back(cell.index);
    }
    require(spar_cut.size() >= 2, "root cut must sever the fixture's two-cell-deep spar");
    remove(spar_model, spar_cut);
    // Match the number of removed skin cells without cutting either load path.
    for (std::size_t i = 0; i < spar_cut.size(); ++i)
        remove_one(skin_model, interior_skin(skin_model, "left_wing"));
    Aerodynamics skin_aero, spar_aero;
    update(skin_aero, skin_model); update(spar_aero, spar_model);
    const auto& skin = surface(skin_aero.state(), "left_wing");
    const auto& spar = surface(spar_aero.state(), "left_wing");
    require(!spar.root_connected && skin.root_connected, "spar and skin loss must have different structural meaning");
    require(spar.effective_area < skin.effective_area, "severed support cannot retain full lift through neighboring skin");
    require(spar.retained_area > spar.effective_area, "unsupported matter remains accounted before breakup transfer");
    metrics["spar_cut_retained_area"] = spar.retained_area;
    metrics["spar_cut_supported_area"] = spar.effective_area;
}

void control_surface_and_linkage_loss() {
    cases.push_back("partial_control_linkage_and_complete_control_loss");
    auto model = fixture();
    Aerodynamics aero;
    update(aero, model);
    const auto id = region_id(model, "left_aileron");
    const auto definition = model.state().regions[id];
    const auto candidates = region_cells(model, "left_aileron");
    std::uint16_t removed = kNoCell;
    for (const auto index : candidates)
        if (index != definition.root && index != definition.linkage && model.state().authored[index].role == Role::Skin) {
            removed = index; break;
        }
    require(removed != kNoCell, "partial control fixture must have non-linkage skin");
    remove_one(model, removed);
    update(aero, model);
    const auto partial = surface(aero.state(), "left_aileron");
    require(partial.control_authority > 0 && partial.control_authority < 1 && partial.linkage_connected,
        "partial control damage must retain proportional connected authority");
    AerodynamicProxyInput input;
    input.dynamic_pressure = 3;
    input.control[id] = 1;
    auto forces = aero.neutral_forces(input);
    require(forces.valid, "partial control force sample");
    point_near(forces.control, {0, -3. * .65 * partial.supported_cells},
        "partial authority must scale by surviving area once, not square the fraction");
    remove_one(model, definition.linkage);
    update(aero, model);
    const auto broken = surface(aero.state(), "left_aileron");
    require(broken.retained_cells > 0 && !broken.linkage_connected && near(broken.control_authority, 0),
        "severed linkage must remove authority while control material remains");
    forces = aero.neutral_forces(input);
    require(forces.valid, "broken-link control force sample");
    point_near(forces.control, {}, "disconnected control must not apply a ghost command force");
    const auto remainder = region_cells(model, "left_aileron");
    remove(model, remainder);
    update(aero, model);
    require(surface(aero.state(), "left_aileron").retained_cells == 0, "complete control removal");
    point_near(aero.neutral_forces(input).control, {}, "lost control must remain unavailable");
    require(aero.state().effective_area > 0, "control loss must not automatically delete the aircraft");
    mass_oracle(model, aero.state());
}

void payload_engine_and_reconstruction() {
    cases.push_back("payload_engine_COM_inertia_and_native_reconstruction");
    auto model = fixture(Fixture::TwinEngine);
    Aerodynamics aero;
    update(aero, model);
    const auto initial = aero.state();
    const auto payload = region_cells(model, "left_payload");
    require(!payload.empty(), "payload specimen missing");
    remove(model, payload);
    update(aero, model);
    require(aero.state().properties.mass < initial.properties.mass, "payload loss must update retained mass");
    require(aero.state().properties.center_of_mass.x > initial.properties.center_of_mass.x,
        "left payload loss must move COM toward remaining right load");
    require(aero.state().properties.inertia < initial.properties.inertia, "payload loss must update physical inertia");
    mass_oracle(model, aero.state());
    metrics["left_payload_loss_COM_shift"] = aero.state().properties.center_of_mass.x - initial.properties.center_of_mass.x;
    const auto engine = region_cells(model, "left_engine");
    remove(model, engine);
    update(aero, model);
    require(near(surface(aero.state(), "left_engine").thrust_fraction, 0), "lost engine must have no thrust availability");
    require(near(surface(aero.state(), "right_engine").thrust_fraction, 1), "opposite engine remains independently available");
    require(aero.state().propulsion_fraction > 0 && aero.state().propulsion_fraction < initial.propulsion_fraction,
        "aggregate propulsion must reflect asymmetric engine loss");
    const auto saved = model.state();
    const auto before = aero.state();
    const auto force_before = aero.neutral_forces({});
    Model rebuilt;
    require(rebuilt.restore(saved).accepted, "damaged native state reconstruction");
    Aerodynamics rebuilt_aero;
    update(rebuilt_aero, rebuilt);
    require(rebuilt_aero.state().revision == before.revision && rebuilt_aero.state().signature == before.signature,
        "reconstruction must preserve authoritative damaged identity");
    point_near(rebuilt_aero.state().properties.center_of_mass, before.properties.center_of_mass, "reconstructed COM");
    require(near(rebuilt_aero.state().properties.inertia, before.properties.inertia), "reconstructed inertia");
    const auto force_after = rebuilt_aero.neutral_forces({});
    point_near(force_after.total_force, force_before.total_force, "reconstructed damaged force state");
    require(near(force_after.total_torque, force_before.total_torque), "reconstructed damaged moment");
    mass_oracle(rebuilt, rebuilt_aero.state());
}

Model capacity_fixture(bool overlapping_passive = false) {
    std::vector<CellSpec> cells(kMaximumCells);
    for (auto& cell : cells) cell = {static_cast<std::uint8_t>(cybersand::Material::Wood), Role::Spar, 100, 65535, kNoCell};
    const auto anchor = static_cast<std::uint16_t>(32 * 64 + 32);
    std::vector<Region> regions;
    for (std::size_t i = 0; i < kMaximumRegions; ++i)
        regions.push_back({"capacity_" + std::to_string(i),
            i == 0 || (i == 1 && overlapping_passive) ? RegionKind::Wing : RegionKind::Control,
            0, {0, 0, 64, 64}, anchor, anchor});
    Model model;
    require(model.configure(64, 64, cells, regions, {anchor}).accepted, "maximum-capacity authored fixture");
    return model;
}

void cadence_capacity_and_invalid_inputs() {
    cases.push_back("bounded_4096_cells_16_regions_cached_allocation_free_force_cadence");
    auto model = capacity_fixture();
    Aerodynamics aero;
    update(aero, model);
    require(aero.state().scanned_cell_regions == kMaximumCells * kMaximumRegions, "bounded local geometry scan count");
    require(near(aero.state().reference_area, kMaximumCells), "control overlays must not duplicate passive area");
    metrics["capacity_rebuild_microseconds"] = aero.state().rebuild_microseconds;
    const auto rebuilds = aero.rebuilds(), hits = aero.cache_hits();
    constexpr std::size_t repetitions = 10000;
    bool all_valid = true;
    double checksum = 0;
    AerodynamicProxyInput input;
    allocation_probe::calls = 0;
    allocation_probe::watching = true;
    const auto started = std::chrono::steady_clock::now();
    for (std::size_t i = 0; i < repetitions; ++i) {
        input.dynamic_pressure = 1. + double(i % 8);
        const auto updated = aero.update(model);
        const auto forces = aero.neutral_forces(input);
        all_valid = all_valid && updated.accepted && !updated.changed && forces.valid;
        checksum += forces.total_force.y;
    }
    const auto elapsed = std::chrono::duration<double, std::micro>(std::chrono::steady_clock::now() - started).count();
    allocation_probe::watching = false;
    require(all_valid, "unchanged high-cadence cache/force samples");
    require(aero.rebuilds() == rebuilds && aero.cache_hits() == hits + repetitions, "unchanged frames must not rescan geometry");
#if !defined(AIRFRAME_AERO_TEST_ASAN)
    require(allocation_probe::calls == 0, "successful force/cache path must allocate no heap storage");
    metrics["hot_path_allocations"] = static_cast<double>(allocation_probe::calls);
#endif
    metrics["cached_update_and_force_microseconds_per_call"] = elapsed / repetitions;
    metrics["force_checksum"] = checksum;
    remove_one(model, 4095);
    update(aero, model);
    require(aero.rebuilds() == rebuilds + 1 && near(aero.state().effective_area, 4095), "one accepted edit requires exactly one rebuild");

    cases.push_back("revision_collision_refusal_and_invalid_force_inputs");
    auto ordinary = fixture(), glider = fixture(Fixture::Glider);
    update(aero, ordinary);
    const auto ordinary_signature = aero.state().signature;
    const auto ordinary_revision = aero.state().revision;
    require(glider.snapshot().revision == ordinary_revision, "reset collision witness uses equal revisions");
    const auto switched = aero.update(glider);
    require(switched.accepted && switched.changed && aero.state().signature != ordinary_signature,
        "revision-only caching must not confuse fresh fixtures");
    auto ambiguous = capacity_fixture(true);
    const auto overlap = aero.update(ambiguous);
    require(!overlap.accepted && !aero.state().valid && !aero.neutral_forces({}).valid,
        "overlapping passive lift must refuse without exposing old-owner forces");
    update(aero, ordinary);
    Model empty;
    require(!aero.update(empty).accepted && !aero.neutral_forces({}).valid, "unconfigured owner cannot reuse prior forces");
    update(aero, ordinary);
    input = {};
    input.dynamic_pressure = -1;
    require(!aero.neutral_forces(input).valid, "negative dynamic pressure refused");
    input.dynamic_pressure = std::numeric_limits<double>::quiet_NaN();
    require(!aero.neutral_forces(input).valid, "nonfinite dynamic pressure refused");
    input = {};
    input.lift_direction = {0, -2};
    require(!aero.neutral_forces(input).valid, "non-unit force axes refused");
    input = {};
    input.drag_direction = input.lift_direction;
    require(!aero.neutral_forces(input).valid, "parallel lift/drag axes refused");
    input = {};
    input.control[region_id(ordinary, "left_wing")] = 1;
    require(!aero.neutral_forces(input).valid, "control command may not target a passive wing row");
    input = {};
    input.control[region_id(ordinary, "left_aileron")] = 1.01;
    require(!aero.neutral_forces(input).valid, "out-of-range control refused");
    input = {};
    input.dynamic_pressure = 0;
    const auto zero = aero.neutral_forces(input);
    require(zero.valid && near(zero.total_torque, 0), "zero-flow sample remains valid");
    point_near(zero.total_force, {}, "zero dynamic pressure means no aerodynamic force");
}

std::string quoted(const std::string& source) {
    std::string output = "\"";
    for (const auto value : source) {
        if (value == '\\' || value == '"') output += '\\';
        if (value == '\n') output += "\\n"; else output += value;
    }
    return output + '"';
}
void report(bool passed, const std::string& reason) {
    std::cout << std::setprecision(17) << "AIRFRAME_AERODYNAMICS_RESULT={\"status\":" << quoted(passed ? "pass" : "fail")
              << ",\"assertions\":" << assertions << ",\"reason\":" << quoted(reason) << ",\"cases\":[";
    for (std::size_t i = 0; i < cases.size(); ++i) {
        if (i) std::cout << ',';
        std::cout << quoted(cases[i]);
    }
    std::cout << "],\"metrics\":{";
    bool first = true;
    for (const auto& [key, value] : metrics) {
        if (!first) std::cout << ',';
        first = false;
        std::cout << quoted(key) << ':' << value;
    }
    std::cout << "},\"allocation_probe\":";
#if defined(AIRFRAME_AERO_TEST_ASAN)
    std::cout << "\"disabled_to_preserve_ASan_interception\"";
#else
    std::cout << "\"successful_ordinary_new_requests\"";
#endif
    std::cout << ",\"physical_flight_acceptance\":false}\n";
}
} // namespace

int main() {
    try {
        intact_fixtures_and_force_oracles();
        skin_hole_and_edge_topology();
        mirrored_wingtip_and_spar_damage();
        control_surface_and_linkage_loss();
        payload_engine_and_reconstruction();
        cadence_capacity_and_invalid_inputs();
        report(true, {});
        return 0;
    } catch (const std::exception& error) {
        allocation_probe::watching = false;
        report(false, error.what());
        return 1;
    }
}
