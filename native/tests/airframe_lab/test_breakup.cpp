#include "cybersand/airframe_breakup.hpp"
#include <chrono>
#include <iomanip>
#include <iostream>

using namespace cybersand::airframe_lab;
namespace {
std::size_t checks = 0, cases = 0, lifecycle_cycles = 0, momentum_witnesses = 0;
std::vector<std::string> failures;
std::vector<double> plan_times;
double largest_momentum_error = 0, largest_energy_error = 0;
void check(bool value, const std::string& message) {
    ++checks;
    if (!value) { failures.push_back(message); std::cerr << "FAIL: " << message << '\n'; }
}
bool close(double a, double b, double tolerance = 1e-10) {
    return std::abs(a - b) <= tolerance * std::max({1.0, std::abs(a), std::abs(b)});
}
Model specimen(Fixture fixture = Fixture::Monoplane) {
    Model model;
    const auto result = model.restore(make_fixture(fixture));
    check(result.accepted, std::string("fixture configured: ") + fixture_name(fixture) + ": " + result.reason);
    return model;
}
std::size_t region_index(const Model& model, const std::string& id) {
    for (std::size_t i = 0; i < model.state().regions.size(); ++i)
        if (model.state().regions[i].id == id) return i;
    check(false, "missing region " + id); return 0;
}
void cut_root(Model& model, const std::string& id) {
    const auto region = model.state().regions[region_index(model, id)];
    const int x = region.root % model.state().width;
    const auto result = model.remove_rect({x, region.bounds.y, 1, region.bounds.height});
    check(result.accepted && result.changed_cells > 0, "root cut " + id + ": " + result.reason);
}
BreakupReservation reserved(const BreakupPlan& plan) {
    return {plan.generation, plan.revision, plan.signature, plan.required_bodies,
        plan.required_rectangles, plan.required_debris, true};
}
void balanced(const Model& model, const std::string& context) {
    const auto& ledger = model.snapshot().ledger;
    check(ledger.cell_error == 0 && close(ledger.mass_error, 0), context + " material ledger balances");
    check(ledger.initial_cells == ledger.airframe_cells + ledger.fragment_cells + ledger.debris_cells + ledger.returned_cells,
          context + " exactly one custody for every authored cell");
}
void add(Momentum& sum, const Momentum& value) {
    sum.linear.x += value.linear.x; sum.linear.y += value.linear.y;
    sum.angular_about_origin += value.angular_about_origin; sum.kinetic_energy += value.kinetic_energy;
}
MassProperties cell_properties(const CellView& cell) {
    return {1, cell.mass, cell.center, cell.mass / 6.0};
}

void test_progression_and_reservations() {
    ++cases;
    auto model = specimen();
    check(crash_stage(model.snapshot()) == CrashStage::Coherent, "intact structure is coherent");
    auto skin = std::find_if(model.snapshot().cells.begin(), model.snapshot().cells.end(), [](const CellView& c) {
        return c.role == Role::Skin && c.custody == Custody::Airframe;
    });
    const Damage puncture{skin->index, 1};
    check(model.damage(std::span<const Damage>(&puncture, 1)).accepted, "local skin damage admitted");
    check(crash_stage(model.snapshot()) == CrashStage::DamagedCoherent, "local damage leaves coherent body");
    cut_root(model, "left_wing");
    check(crash_stage(model.snapshot()) == CrashStage::StructuralFailure, "root separation precedes rigid promotion");
    const auto before = model.snapshot();
    const auto plan = prepare_breakup(before, 7);
    check(plan.accepted && plan.required_bodies > 0, "large wing component is eligible for bounded rigid promotion");
    check(model.snapshot().signature == before.signature, "planning has no native side effects");
    auto reservation = reserved(plan); reservation.ready = false;
    check(!commit_breakup(model, plan, 7, reservation).accepted, "missing actual host reservation refuses");
    reservation = reserved(plan); reservation.body_slots = 0;
    check(!commit_breakup(model, plan, 7, reservation).accepted, "insufficient body slots refuse");
    reservation = reserved(plan); reservation.collider_slots = 0;
    check(!commit_breakup(model, plan, 7, reservation).accepted, "insufficient collider slots refuse");
    reservation = reserved(plan);
    check(!commit_breakup(model, plan, 8, reservation).accepted, "stale owner generation refuses");
    auto modified = plan; modified.transfers.front().destination = Custody::Returned;
    check(!commit_breakup(model, modified, 7, reservation).accepted, "modified transfer plan refuses atomically");
    modified = plan; modified.fragments.front().properties.mass += 1;
    check(!commit_breakup(model, modified, 7, reservation).accepted, "modified physical reservation properties refuse");
    check(model.snapshot().signature == before.signature, "failed reservations retain source custody");
    const auto result = commit_breakup(model, plan, 7, reserved(plan));
    check(result.accepted && result.created_fragments.size() == plan.fragments.size(), "reserved breakup commits");
    check(crash_stage(model.snapshot()) == CrashStage::RigidFragmentsAndDebris, "major failure transitions to coherent fragments");
    for (std::size_t i = 0; i < result.created_fragments.size(); ++i) {
        const auto found = std::find_if(model.snapshot().fragments.begin(), model.snapshot().fragments.end(),
            [&](const Fragment& f) { return f.id == result.created_fragments[i]; });
        check(found != model.snapshot().fragments.end() && found->cells.front() == plan.fragments[i].component_id,
              "allocated fragment IDs preserve deterministic candidate ordering");
    }
    check(!commit_breakup(model, plan, 7, reserved(plan)).accepted, "a plan cannot be committed twice");
    balanced(model, "progressive breakup");
}

Model islands(bool tiny, double mass_scale = .00001) {
    const int width = tiny ? 32 : 64, height = tiny ? 16 : 4;
    std::vector<CellSpec> authored(static_cast<std::size_t>(width * height));
    for (int y = 0; y < height; ++y) for (int x = 0; x < width; ++x) {
        const bool occupied = tiny ? x % 2 == 0 && y % 2 == 0 : x % 4 != 3;
        const auto index = static_cast<std::uint16_t>(y * width + x);
        if (occupied) authored[index] = {static_cast<std::uint8_t>(cybersand::Material::Metal), Role::Spar, 100, 0, index};
    }
    Model model;
    check(model.configure(width, height, authored, {}, {0}, mass_scale).accepted, "bounded disconnected test grid configures");
    return model;
}
void test_caps_and_tiny_debris() {
    ++cases;
    auto many = islands(false);
    const auto plan = prepare_breakup(many.snapshot(), 20);
    check(plan.accepted && plan.required_bodies == 8 && plan.deferred_components == 7,
          "eight-fragment hard cap defers surplus large pieces without destroying them");
    check(commit_breakup(many, plan, 20, reserved(plan)).accepted && many.snapshot().fragments.size() == 8,
          "actual native fragment custody obeys cap");
    const auto next = prepare_breakup(many.snapshot(), 20);
    check(next.accepted && next.required_bodies == 0 && next.deferred_components == 7,
          "full rigid budget retains large deferred pieces in parent custody");
    balanced(many, "bounded large fragments");
    auto tiny = islands(true);
    check(tiny.snapshot().components.size() == 128, "tiny fixture has 128 explicit material components");
    auto small_policy = BreakupPolicy{}; small_policy.maximum_pending_debris = 8;
    check(!prepare_breakup(tiny.snapshot(), 21, small_policy).accepted, "insufficient debris outbox refuses whole plan");
    const auto tiny_plan = prepare_breakup(tiny.snapshot(), 21);
    check(tiny_plan.accepted && tiny_plan.required_bodies == 0 && tiny_plan.required_debris == 127,
          "127 tiny detached cells never become rigid bodies");
    auto reservation = reserved(tiny_plan); reservation.debris_slots = 0;
    const auto signature = tiny.snapshot().signature;
    check(!commit_breakup(tiny, tiny_plan, 21, reservation).accepted && tiny.snapshot().signature == signature,
          "debris reservation refusal preserves material");
    check(commit_breakup(tiny, tiny_plan, 21, reserved(tiny_plan)).accepted, "tiny debris commits only after outbox reservation");
    balanced(tiny, "tiny material");
    auto fragile = islands(true, .00000001);
    auto numerical = BreakupPolicy{}; numerical.minimum_rigid_cells = 1;
    const auto numerical_plan = prepare_breakup(fragile.snapshot(), 22, numerical);
    check(numerical_plan.accepted && numerical_plan.required_bodies == 0 && numerical_plan.required_debris == 127,
          "inadmissibly small rigid inertia uses matter without inventing mass or inertia");
    auto restrictive = BreakupPolicy{}; restrictive.maximum_rectangles = 1;
    auto large = islands(false);
    check(!prepare_breakup(large.snapshot(), 23, restrictive).accepted, "exact collider budget refuses instead of filling holes");
    auto invalid = numerical; invalid.minimum_rigid_mass = std::numeric_limits<double>::quiet_NaN();
    check(!prepare_breakup(large.snapshot(), 23, invalid).accepted, "nonfinite physics policy refuses");
}

void test_rigid_velocity_field() {
    ++cases;
    for (const auto fixture : {Fixture::Monoplane, Fixture::Glider, Fixture::TwinEngine, Fixture::Heavy})
        for (const double angle : {0., .37, 1.6}) for (const double omega : {-2., 0., 3.7}) {
            auto model = specimen(fixture);
            const auto original = model.snapshot().properties;
            const BodyMotion source{{140, -20}, angle, {120, -35}, omega};
            const auto before = body_momentum(original, source);
            cut_root(model, "left_wing");
            const auto plan = prepare_breakup(model.snapshot(), 30);
            check(plan.accepted && commit_breakup(model, plan, 30, reserved(plan)).accepted, "kinematic specimen splits");
            Momentum sum;
            add(sum, body_momentum(model.snapshot().properties,
                body_motion_at_com(source, original.center_of_mass, model.snapshot().properties.center_of_mass)));
            for (const auto& fragment : model.snapshot().fragments)
                add(sum, body_momentum(fragment.properties,
                    body_motion_at_com(source, original.center_of_mass, fragment.properties.center_of_mass)));
            for (const auto& parcel : model.snapshot().pending_debris) {
                const auto properties = cell_properties(model.snapshot().cells[parcel.index]);
                add(sum, body_momentum(properties, body_motion_at_com(source, original.center_of_mass, properties.center_of_mass)));
            }
            largest_momentum_error = std::max({largest_momentum_error, std::abs(sum.linear.x - before.linear.x),
                std::abs(sum.linear.y - before.linear.y), std::abs(sum.angular_about_origin - before.angular_about_origin)});
            largest_energy_error = std::max(largest_energy_error, std::abs(sum.kinetic_energy - before.kinetic_energy));
            check(close(sum.linear.x, before.linear.x) && close(sum.linear.y, before.linear.y),
                  "point-velocity split conserves linear momentum");
            check(close(sum.angular_about_origin, before.angular_about_origin),
                  "unit-cell intrinsic inertia accounts for angular momentum before cellular reduction");
            check(close(sum.kinetic_energy, before.kinetic_energy), "rigid velocity field conserves kinetic energy");
            balanced(model, "kinematic decomposition");
            ++momentum_witnesses;
        }
}


void test_demotion_and_material_provenance() {
    ++cases;
    auto model = specimen();
    cut_root(model, "left_wing");
    const auto plan = prepare_breakup(model.snapshot(), 40);
    check(commit_breakup(model, plan, 40, reserved(plan)).accepted, "demotion specimen promotes wing");
    const auto fragment = model.snapshot().fragments.front();
    check(!assess_demotion(fragment, {.1, .01, 120, false}, 4096).accepted, "low speed in midair is not settlement");
    check(!assess_demotion(fragment, {4., .01, 120, true}, 4096).accepted, "moving supported fragment cannot demote");
    check(!assess_demotion(fragment, {.1, .01, 89, true}, 4096).accepted, "settlement requires a quiet interval");
    check(!assess_demotion(fragment, {.1, .01, 120, true}, 0).accepted, "demotion reserves cellular outbox capacity");
    check(assess_demotion(fragment, {.1, .01, 120, true}, 4096).accepted, "settled fragment is eligible");
    const BodyMotion moved{{500, -80}, 1.1, {7, 9}, .3};
    check(model.demote_fragment(model.snapshot().revision, fragment.id).accepted, "settled native custody demotes once");
    check(!model.demote_fragment(model.snapshot().revision, fragment.id).accepted, "already demoted fragment cannot duplicate matter");
    std::size_t provenance_count = 0;
    for (const auto& parcel : model.snapshot().pending_debris) if (parcel.source_fragment_id == fragment.id) {
        ++provenance_count;
        const auto placement = place_parcel(parcel, moved, fragment.properties.center_of_mass);
        const auto expected_position = breakup_detail::plus(moved.origin, breakup_detail::rotate(parcel.center, moved.angle));
        const auto expected_motion = body_motion_at_com(moved, fragment.properties.center_of_mass, parcel.center);
        check(close(placement.world_center.x, expected_position.x) && close(placement.world_center.y, expected_position.y),
              "debris placement uses its moved fragment transform");
        check(close(placement.velocity.x, expected_motion.linear_velocity.x) &&
              close(placement.velocity.y, expected_motion.linear_velocity.y), "debris retains source point velocity");
        check(placement.serial == parcel.serial && placement.material == parcel.material && close(placement.mass, parcel.mass),
              "transformed parcel retains exact material identity and mass");
    }
    check(provenance_count == fragment.cells.size(), "every demoted material cell keeps source fragment provenance");
    balanced(model, "demotion");
    const auto saved = model.state();
    Model restored;
    check(restored.restore(saved).accepted && restored.snapshot().signature == model.snapshot().signature,
          "pending debris and fragment provenance reconstruct exactly");
    std::vector<std::uint64_t> serials;
    for (const auto& parcel : restored.snapshot().pending_debris) serials.push_back(parcel.serial);
    const auto snapshot = restored.snapshot();
    const std::vector<std::uint64_t> duplicate{serials.front(), serials.front()};
    check(!restored.acknowledge_debris(snapshot.revision, duplicate).accepted, "duplicate returns refuse atomically");
    const std::vector<std::uint64_t> unknown{kMaximumSerial};
    check(!restored.acknowledge_debris(snapshot.revision, unknown).accepted, "unknown return serial refuses");
    check(!restored.acknowledge_debris(snapshot.revision + 1, serials).accepted, "stale return revision refuses");
    check(restored.snapshot().signature == snapshot.signature, "failed acknowledgements retain outbox");
    check(restored.acknowledge_debris(snapshot.revision, serials).accepted, "completed-placement acknowledgement protocol");
    check(restored.snapshot().pending_debris.empty(), "acknowledged material leaves outbox exactly once");
    check(!restored.acknowledge_debris(restored.snapshot().revision, serials).accepted, "replaying a return cannot duplicate material");
    balanced(restored, "return acknowledgement");
    // Actual World writes are qualified separately by test_world_return.cpp.
}

void test_stale_reset_and_local_impacts() {
    ++cases;
    auto model = specimen();
    cut_root(model, "left_wing");
    const auto plan = prepare_breakup(model.snapshot(), 50);
    auto replacement = specimen(Fixture::Heavy);
    cut_root(replacement, "left_wing");
    check(model.snapshot().revision == replacement.snapshot().revision &&
          model.snapshot().signature != replacement.snapshot().signature, "fixture reset can reuse revision with different authority");
    check(!commit_breakup(replacement, plan, 50, reserved(plan)).accepted, "signature prevents a stale plan crossing reset");
    model = specimen();
    auto snapshot = model.snapshot();
    auto skin = std::find_if(snapshot.cells.begin(), snapshot.cells.end(), [](const CellView& c) {
        return c.role == Role::Skin && c.custody == Custody::Airframe;
    });
    ImpactEvent event{51, snapshot.revision, snapshot.signature, skin->center, 0, 2.0, ImpactMedium::Ground};
    auto hit = prepare_impact(snapshot, event);
    check(hit.accepted && hit.edits.empty() && commit_impact(model, hit, 51).accepted,
          "zero impulse cannot fabricate structural damage");
    event.normal_impulse = 120;
    hit = prepare_impact(model.snapshot(), event, .25, 8);
    check(hit.accepted && !hit.edits.empty() && hit.edits.size() <= 8, "contact damage remains airframe-local and explicitly capped");
    check(hit.applied_strength_units <= event.normal_impulse * .25, "local damage does not exceed explicit impulse budget");
    check(!commit_impact(model, hit, 52).accepted, "impact owner generation fence");
    auto modified = hit; modified.edits.front().amount += 1;
    check(!commit_impact(model, modified, 51).accepted, "modified contact edit plan refuses");
    check(commit_impact(model, hit, 51).accepted, "observed impact maps to actual material strength edits");
    check(crash_stage(model.snapshot()) != CrashStage::Coherent, "impact changes coherent structural state before breakup");
    check(!commit_impact(model, hit, 51).accepted, "stale impact cannot repeat");
    event.revision = model.snapshot().revision; event.signature = model.snapshot().signature;
    event.normal_impulse = 1000000; event.radius = 64; event.medium = ImpactMedium::Water;
    hit = prepare_impact(model.snapshot(), event, .25, 32);
    check(hit.accepted && hit.edits.size() == 32, "water-impact hook uses same capped structural contract");
    check(commit_impact(model, hit, 51).accepted, "water-impact structural event admitted without owning hydrodynamics");
    balanced(model, "bounded impacts");
    event.radius = std::numeric_limits<double>::quiet_NaN();
    check(!prepare_impact(model.snapshot(), event).accepted, "nonfinite contact refuses");

    auto separated = specimen();
    cut_root(separated, "left_wing");
    const auto separation = prepare_breakup(separated.snapshot(), 53);
    check(commit_breakup(separated, separation, 53, reserved(separation)).accepted,
          "fragment contact specimen has authoritative fragment custody");
    const auto fragment = separated.snapshot().fragments.front();
    const auto parent_before = separated.snapshot().properties;
    ImpactEvent fragment_event{53, separated.snapshot().revision, separated.snapshot().signature,
        fragment.properties.center_of_mass, 1000000, 64, ImpactMedium::Ground, fragment.id};
    const auto fragment_hit = prepare_impact(separated.snapshot(), fragment_event, .25, 4);
    check(fragment_hit.accepted && fragment_hit.edits.size() == 4, "fragment contact remains capped");
    for (const auto& edit : fragment_hit.edits)
        check(separated.snapshot().cells[edit.index].fragment_id == fragment.id &&
              separated.snapshot().cells[edit.index].custody == Custody::Fragment,
              "fragment collision cannot damage overlapping parent-local cells");
    check(commit_impact(separated, fragment_hit, 53).accepted, "fragment impact commits bounded material edits");
    check(close(separated.snapshot().properties.mass, parent_before.mass),
          "fragment impact leaves coherent parent mass unchanged");
    for (const auto& parcel : separated.snapshot().pending_debris)
        if (std::any_of(fragment_hit.edits.begin(), fragment_hit.edits.end(),
            [&](const Damage& edit) { return edit.index == parcel.index; }))
            check(parcel.source_fragment_id == fragment.id, "fragment impact retains owner pose provenance");
    fragment_event.revision = separated.snapshot().revision;
    fragment_event.signature = separated.snapshot().signature;
    fragment_event.source_fragment_id = kMaximumSerial;
    check(!prepare_impact(separated.snapshot(), fragment_event).accepted, "unknown fragment contact owner refuses");
    balanced(separated, "fragment contact");
}


void test_payload_engine_and_catastrophic_loss() {
    ++cases;
    for (const auto fixture : {Fixture::Monoplane, Fixture::Glider, Fixture::TwinEngine, Fixture::Heavy}) {
        auto model = specimen(fixture);
        const auto before = model.snapshot().properties;
        const auto payload = model.state().regions[region_index(model, "left_payload")];
        const Damage sever{payload.root, 65535};
        check(model.damage(std::span<const Damage>(&sever, 1)).accepted, "payload rack release severs real mounting matter");
        auto policy = BreakupPolicy{}; policy.minimum_rigid_cells = 4;
        const auto plan = prepare_breakup(model.snapshot(), 60, policy);
        check(plan.accepted && !plan.fragments.empty(), "detached payload becomes a bounded coherent fixture");
        check(plan.parent_after.mass < before.mass && plan.parent_after.center_of_mass.x > before.center_of_mass.x,
              "asymmetric payload loss shifts real mass and COM toward retained side");
        check(commit_breakup(model, plan, 60, reserved(plan)).accepted, "payload native custody transfer succeeds");
        const auto& observed = model.snapshot().regions[region_index(model, "left_payload")];
        check(observed.attached_cells == 0 && observed.current_cells == 0, "released payload is no longer part of aircraft mass");
        balanced(model, "payload release");
    }
    auto engines = specimen(Fixture::TwinEngine);
    const auto engine = engines.state().regions[region_index(engines, "left_engine")];
    check(engines.remove_rect({engine.bounds.x - 1, engine.bounds.y + engine.bounds.height - 1,
        engine.bounds.width + 2, 1}).accepted, "engine pylon/attachment cut");
    auto policy = BreakupPolicy{}; policy.minimum_rigid_cells = 4;
    auto plan = prepare_breakup(engines.snapshot(), 61, policy);
    check(plan.accepted && !plan.fragments.empty(), "engine loss has coherent fragment candidate");
    check(commit_breakup(engines, plan, 61, reserved(plan)).accepted, "engine fragment custody committed");
    const auto& left = engines.snapshot().regions[region_index(engines, "left_engine")];
    const auto& right = engines.snapshot().regions[region_index(engines, "right_engine")];
    check(left.current_cells == 0 && right.current_cells == right.initial_cells,
          "engine loss remains asymmetric for downstream propulsion owner");
    balanced(engines, "engine loss");
    auto crash = specimen(Fixture::Heavy);
    const auto snapshot = crash.snapshot();
    ImpactEvent impact{62, snapshot.revision, snapshot.signature, {0, 0}, 1e9, 64, ImpactMedium::Ground};
    const auto catastrophic = prepare_impact(snapshot, impact, .25, kMaximumCells);
    check(catastrophic.accepted && catastrophic.edits.size() == snapshot.ledger.initial_cells,
          "explicit catastrophic input reaches the complete bounded airframe");
    check(commit_impact(crash, catastrophic, 62).accepted, "catastrophic material damage commits");
    check(crash_stage(crash.snapshot()) == CrashStage::CellularWreckage && crash.snapshot().fragments.empty() &&
        crash.snapshot().ledger.debris_cells == crash.snapshot().ledger.initial_cells,
        "catastrophic damage remains conserved cells without a body explosion");
    balanced(crash, "catastrophic wreckage");
    auto coherent = specimen();
    const auto ordinary = prepare_breakup(coherent.snapshot(), 63);
    check(ordinary.accepted && ordinary.transfers.empty(), "ordinary breakup cannot steal coherent primary component");
    const auto explicit_primary = prepare_breakup(coherent.snapshot(), 63, {}, true);
    check(explicit_primary.accepted && explicit_primary.required_bodies == 1 && explicit_primary.parent_after.cells == 0,
          "explicit catastrophic primary transfer can preserve a coherent large section");
    check(commit_breakup(coherent, explicit_primary, 63, reserved(explicit_primary)).accepted,
          "explicit primary transfer commits through same reservation contract");
    balanced(coherent, "explicit primary transfer");
}


void test_reconstruction_lifecycle_corpus() {
    ++cases;
    for (std::size_t cycle = 0; cycle < 128; ++cycle) {
        const auto fixture = static_cast<Fixture>(cycle % 4);
        auto model = specimen(fixture);
        cut_root(model, cycle % 2 ? "left_wing" : "right_wing");
        if (cycle % 3 == 0) {
            const auto tail = model.state().regions[region_index(model, "tail")];
            check(model.remove_rect({0, tail.bounds.y - 1, model.state().width, 1}).accepted, "tail-neck cut in lifecycle corpus");
        }
        const auto started = std::chrono::steady_clock::now();
        const auto plan = prepare_breakup(model.snapshot(), 100 + cycle);
        plan_times.push_back(std::chrono::duration<double, std::micro>(std::chrono::steady_clock::now() - started).count());
        check(plan.accepted && !plan.fragments.empty(), "lifecycle breakup prepared");
        check(commit_breakup(model, plan, 100 + cycle, reserved(plan)).accepted, "lifecycle breakup committed");
        const auto saved = model.state();
        const auto signature = model.snapshot().signature;
        model = Model{};
        check(model.restore(saved).accepted && model.snapshot().signature == signature,
              "destroy/recreate retains authoritative damaged and fragmented state");
        std::vector<std::uint64_t> ids;
        for (const auto& fragment : model.snapshot().fragments) ids.push_back(fragment.id);
        for (const auto id : ids)
            check(model.demote_fragment(model.snapshot().revision, id).accepted, "lifecycle fragments demote into retained material");
        balanced(model, "lifecycle demotion");
        const auto pending_state = model.state();
        Model reopened;
        check(reopened.restore(pending_state).accepted && reopened.snapshot().signature == model.snapshot().signature,
              "lifecycle pending debris reopens exactly");
        std::vector<std::uint64_t> serials;
        for (const auto& parcel : reopened.snapshot().pending_debris) serials.push_back(parcel.serial);
        check(reopened.acknowledge_debris(reopened.snapshot().revision, serials).accepted, "lifecycle return acknowledgement protocol");
        balanced(reopened, "lifecycle completion");
        ++lifecycle_cycles;
    }
}
} // namespace

int main() {
    test_progression_and_reservations();
    test_caps_and_tiny_debris();
    test_rigid_velocity_field();
    test_demotion_and_material_provenance();
    test_stale_reset_and_local_impacts();
    test_payload_engine_and_catastrophic_loss();
    test_reconstruction_lifecycle_corpus();
    std::sort(plan_times.begin(), plan_times.end());
    std::cout << std::setprecision(17) << "AIRFRAME_BREAKUP_RESULT={\"schema\":\"cybersand-airframe-breakup-v1\",\"passed\":"
        << (failures.empty() ? "true" : "false") << ",\"assertions\":" << checks << ",\"cases\":" << cases
        << ",\"lifecycle_cycles\":" << lifecycle_cycles << ",\"momentum_witnesses\":" << momentum_witnesses
        << ",\"maximum_momentum_error\":" << largest_momentum_error << ",\"maximum_energy_error\":" << largest_energy_error
        << ",\"breakup_plan_us\":{\"samples\":" << plan_times.size() << ",\"p50\":" << plan_times[plan_times.size() / 2]
        << ",\"p95\":" << plan_times[std::min(plan_times.size() - 1, static_cast<std::size_t>(plan_times.size() * .95))]
        << ",\"max\":" << plan_times.back() << "},\"failures\":[";
    for (std::size_t i = 0; i < failures.size(); ++i) {
        if (i) std::cout << ',';
        std::cout << std::quoted(failures[i]);
    }
    std::cout << "]}\n";
    return failures.empty() ? 0 : 1;
}
