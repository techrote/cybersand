#include "cybersand/airframe_fragment_damage.hpp"
#include <iostream>
#include <stdexcept>

using namespace cybersand;
using namespace cybersand::airframe_lab;

namespace {
std::uint64_t assertions = 0, cases = 0, retained_events = 0, demoted_events = 0, retired_events = 0;
constexpr std::uint64_t generation = 7;
constexpr std::uint16_t bridge_index = 16; // x4,y1 in a width12 roster
void require(bool condition, const char* description) {
    ++assertions;
    if (!condition) throw std::runtime_error(description);
}
bool near(double a, double b) { return std::abs(a - b) < 1e-9 * std::max({1., std::abs(a), std::abs(b)}); }
Model specimen() {
    State state; state.width = 12; state.height = 8;
    state.authored.resize(96); state.cells.resize(96);
    const auto put = [&](int x, int y, Material material, Role role) {
        const auto index = static_cast<std::uint16_t>(y * state.width + x);
        state.authored[index] = {static_cast<std::uint8_t>(material), role, 100, 0, index};
        state.cells[index] = {100, Custody::Airframe, 0, 0};
    };
    put(0, 1, Material::Metal, Role::Core); state.anchors = {12};
    for (int y = 0; y < 3; ++y) {
        for (int x = 2; x < 4; ++x) put(x, y, Material::Wood, Role::Spar);
        for (int x = 6; x < 8; ++x) put(x, y, Material::Metal, Role::Spar);
    }
    put(4, 1, Material::WroughtIron, Role::Spar); put(5, 1, Material::WroughtIron, Role::Spar);
    for (int y = 5; y < 7; ++y) for (int x = 2; x < 4; ++x) put(x, y, Material::AluminiumPanel, Role::Spar);
    Model model; require(model.restore(state).accepted, "fragment_specimen_admitted");
    std::vector<ComponentTransfer> transfers;
    for (const auto& component : model.snapshot().components) if (!component.primary) transfers.push_back({component.id, Custody::Fragment});
    require(transfers.size() == 2 && model.transfer_components(model.snapshot().revision, transfers).accepted, "two_fragment_owners_admitted");
    require(model.snapshot().fragments.size() == 2 && model.snapshot().fragments[0].cells.size() == 14 &&
        model.snapshot().fragments[1].cells.size() == 4, "dumbbell_and_independent_fragment_geometry");
    return model;
}
FragmentDamageIdentity identity(const Model& model, std::uint64_t fragment_id) {
    return {generation, model.snapshot().revision, model.snapshot().signature, fragment_id};
}
void accounted(const Model& model) {
    const auto& ledger = model.snapshot().ledger;
    require(ledger.cell_error == 0 && near(ledger.mass_error, 0), "fragment_damage_material_ledger");
    std::array<std::uint32_t, 256> authored{}, retained{};
    for (std::size_t i = 0; i < model.state().authored.size(); ++i) {
        const auto material = model.state().authored[i].material;
        if (!material) continue;
        ++authored[material];
        require(model.state().cells[i].custody != Custody::Empty, "fragment_material_has_custody");
        ++retained[material];
    }
    require(authored == retained && ledger.returned_cells == 0, "fragment_damage_keeps_each_material");
    for (const auto& fragment : model.snapshot().fragments) {
        const auto integrity = inspect_fragment_integrity(model, fragment.id);
        require(integrity.accepted && integrity.coherent && integrity.visited_cells == fragment.cells.size(),
            "successful_policy_never_publishes_disconnected_fragment_body");
    }
}
void unchanged_other(const Model& model, const State& before, const Fragment& other) {
    require(near(model.snapshot().properties.mass, material_definition(Material::Metal).density * .00001),
        "parent_mass_not_touched_by_fragment_impact");
    for (const auto index : other.cells) {
        const auto& old = before.cells[index]; const auto& now = model.state().cells[index];
        require(old.strength == now.strength && old.custody == now.custody &&
            old.fragment_id == now.fragment_id && old.parcel_serial == now.parcel_serial, "other_fragment_custody_unchanged");
    }
}
void retained_and_connected_damage() {
    ++cases;
    auto model = specimen(); const auto first = model.snapshot().fragments.front(); const auto other = model.snapshot().fragments.back();
    const auto before = model.state(); const auto properties = first.properties;
    const auto integrity = inspect_fragment_integrity(model, first.id);
    require(integrity.accepted && integrity.coherent && integrity.components == 1 && integrity.cells == 14 &&
        integrity.visited_cells == 14, "bounded_fragment_integrity_inspection");
    const Damage weaken{first.cells.front(), 1};
    const auto partial = apply_fragment_damage(model, identity(model, first.id), generation, std::span<const Damage>(&weaken, 1), 0);
    require(partial.mutation.accepted && !partial.retire_body && partial.required_debris_slots == 0 &&
        partial.disposition == FragmentDamageDisposition::RetainedCoherent && partial.mutation.changed_cells == 1,
        "strength_only_fragment_damage_retains_coherent_body");
    require(near(model.snapshot().fragments.front().properties.mass, properties.mass), "strength_only_damage_does_not_delete_mass");
    ++retained_events; unchanged_other(model, before, other); accounted(model);
    const Damage corner{first.cells.front(), 65535};
    const auto clipped = apply_fragment_damage(model, identity(model, first.id), generation, std::span<const Damage>(&corner, 1), 1);
    require(clipped.mutation.accepted && !clipped.retire_body && clipped.components_after_damage == 1 &&
        clipped.required_debris_slots == 1 && model.snapshot().fragments.front().cells.size() == 13,
        "connected_fragment_corner_loss_keeps_body");
    require(model.snapshot().pending_debris.back().source_fragment_id == first.id, "connected_damage_keeps_fragment_provenance");
    ++retained_events; unchanged_other(model, before, other); accounted(model);
}

void incoherent_demotion_and_capacity() {
    ++cases;
    auto model = specimen(); const auto first = model.snapshot().fragments.front(); const auto other = model.snapshot().fragments.back();
    const auto before = model.state(); const auto old_identity = identity(model, first.id);
    const auto signature = model.snapshot().signature;
    const Damage sever{bridge_index, 65535};
    const auto refused = apply_fragment_damage(model, old_identity, generation, std::span<const Damage>(&sever, 1), 13);
    require(!refused.mutation.accepted && refused.mutation.reason == "fragment_demotion_debris_capacity" &&
        refused.required_debris_slots == 14 && !refused.retire_body && refused.disposition == FragmentDamageDisposition::Refused,
        "insufficient_demotion_capacity_refuses_whole_event");
    require(model.snapshot().signature == signature && model.snapshot().pending_debris.empty(), "demotion_capacity_refusal_is_atomic");
    const auto outcome = apply_fragment_damage(model, old_identity, generation, std::span<const Damage>(&sever, 1), 14);
    require(outcome.mutation.accepted && outcome.retire_body && outcome.disposition == FragmentDamageDisposition::DemotedIncoherent &&
        outcome.components_before == 1 && outcome.components_after_damage == 2 && outcome.damage_changed_cells == 1 &&
        outcome.demoted_cells == 13 && outcome.required_debris_slots == 14 && outcome.mutation.changed_cells == 14,
        "bridge_cut_demotes_all_incoherent_islands");
    require(model.snapshot().fragments.size() == 1 && model.snapshot().fragments.front().id == other.id &&
        model.snapshot().pending_debris.size() == 14, "incoherent_body_retired_without_child_body_explosion");
    for (const auto& parcel : model.snapshot().pending_debris)
        require(parcel.source_fragment_id == first.id, "all_demoted_cells_keep_departed_body_pose_identity");
    ++demoted_events; unchanged_other(model, before, other); accounted(model);
    const auto final_signature = model.snapshot().signature;
    const auto duplicate = apply_fragment_damage(model, old_identity, generation, std::span<const Damage>(&sever, 1));
    require(!duplicate.mutation.accepted && !duplicate.retire_body && model.snapshot().signature == final_signature,
        "replayed_fragment_impact_cannot_duplicate_debris");
    Model restored; require(restored.restore(model.state()).accepted && restored.snapshot().signature == final_signature, "demoted_fragment_state_reconstructs");
    accounted(restored);
}

void raw_restore_repair_and_complete_loss() {
    ++cases;
    auto raw = specimen(); const auto id = raw.snapshot().fragments.front().id;
    const Damage sever{bridge_index, 65535};
    require(raw.damage(std::span<const Damage>(&sever, 1)).accepted, "raw_cell_edit_retains_exact_material_state");
    const auto disconnected = inspect_fragment_integrity(raw, id);
    require(disconnected.accepted && !disconnected.coherent && disconnected.components == 2,
        "raw_core_fragment_incoherence_is_visible");
    Model reconstructed; require(reconstructed.restore(raw.state()).accepted, "raw_disconnected_state_reconstructs_for_admission_review");
    const auto repaired = apply_fragment_damage(reconstructed, identity(reconstructed, id), generation, {});
    require(repaired.mutation.accepted && repaired.retire_body && repaired.components_before == 2 &&
        repaired.components_after_damage == 2 && repaired.damage_changed_cells == 0 && repaired.demoted_cells == 13 &&
        repaired.required_debris_slots == 13, "reconstruction_can_repair_incoherent_owner_before_physics_admission");
    require(reconstructed.snapshot().pending_debris.size() == 14, "old_cut_and_repaired_islands_both_accounted");
    ++demoted_events; accounted(reconstructed);

    ++cases;
    auto complete = specimen(); const auto fragment = complete.snapshot().fragments.front();
    std::vector<Damage> edits;
    for (const auto index : fragment.cells) edits.push_back({index, 65535});
    const auto removed = apply_fragment_damage(complete, identity(complete, fragment.id), generation, edits);
    require(removed.mutation.accepted && removed.retire_body && removed.disposition == FragmentDamageDisposition::RetiredEmpty &&
        removed.components_after_damage == 0 && removed.demoted_cells == 0 && removed.required_debris_slots == fragment.cells.size(),
        "fully_removed_fragment_retires_without_empty_body");
    ++retired_events; accounted(complete);
}

void identity_and_staged_failure() {
    ++cases;
    auto model = specimen(); const auto fragment = model.snapshot().fragments.front();
    const auto signature = model.snapshot().signature;
    const Damage sever{bridge_index, 65535};
    const auto expect_refusal = [&](FragmentDamageIdentity key, std::uint64_t current_generation, std::span<const Damage> edits) {
        const auto outcome = apply_fragment_damage(model, key, current_generation, edits);
        require(!outcome.mutation.accepted && !outcome.retire_body && outcome.mutation.changed_cells == 0 &&
            outcome.mutation.revision == model.snapshot().revision && outcome.disposition == FragmentDamageDisposition::Refused,
            "fragment_refusal_has_no_physics_retirement_action");
        require(model.snapshot().signature == signature, "fragment_identity_refusal_preserves_authority");
    };
    auto key = identity(model, fragment.id); key.generation += 1;
    expect_refusal(key, generation, std::span<const Damage>(&sever, 1));
    key = identity(model, fragment.id); key.revision -= 1;
    expect_refusal(key, generation, std::span<const Damage>(&sever, 1));
    key = identity(model, fragment.id); key.signature ^= 1;
    expect_refusal(key, generation, std::span<const Damage>(&sever, 1));
    key = identity(model, fragment.id); key.fragment_id = 999;
    expect_refusal(key, generation, std::span<const Damage>(&sever, 1));
    const Damage parent_hit{12, 1};
    expect_refusal(identity(model, fragment.id), generation, std::span<const Damage>(&parent_hit, 1));
    const Damage other_hit{model.snapshot().fragments.back().cells.front(), 1};
    expect_refusal(identity(model, fragment.id), generation, std::span<const Damage>(&other_hit, 1));
    const Damage duplicates[]{sever, sever};
    expect_refusal(identity(model, fragment.id), generation, duplicates);
    const auto unchanged = apply_fragment_damage(model, identity(model, fragment.id), generation, {});
    require(unchanged.mutation.accepted && unchanged.mutation.changed_cells == 0 && !unchanged.retire_body &&
        model.snapshot().signature == signature, "empty_coherent_fragment_edit_is_noop");

    ++cases;
    auto exhausted = specimen(); auto state = exhausted.state(); state.revision = kMaximumSerial - 1;
    require(exhausted.restore(state).accepted, "near_exhausted_revision_restore");
    const auto before = exhausted.snapshot().signature;
    const auto failed = apply_fragment_damage(exhausted, identity(exhausted, exhausted.snapshot().fragments.front().id), generation,
        std::span<const Damage>(&sever, 1));
    require(!failed.mutation.accepted && failed.mutation.reason == "revision_exhausted" && !failed.retire_body &&
        failed.mutation.revision == kMaximumSerial - 1 && failed.damage_changed_cells == 0 && failed.demoted_cells == 0,
        "failed_second_staged_transition_reports_live_revision");
    require(exhausted.snapshot().signature == before && exhausted.snapshot().pending_debris.empty(),
        "failed_staged_demotion_rolls_back_preceding_fragment_cut");
    accounted(exhausted);
}

void exact_geometry_refusal() {
    ++cases;
    State state; state.width = 64; state.height = 8; state.authored.resize(512); state.cells.resize(512);
    state.anchors = {0}; state.next_fragment_id = 2;
    // 127 staggered fragment runs plus one isolated parent cell = 128 exact
    // rectangles. The middle-cell puncture would add another fragment run.
    for (int y = 0; y < 8; ++y)
        for (int start = (y % 2) * 2; start < 64; start += 4) {
            if (y == 0 && start == 0) continue;
            for (int x = start; x < std::min(64, start + 3); ++x) {
                const auto index = static_cast<std::uint16_t>(y * 64 + x);
                state.authored[index] = {static_cast<std::uint8_t>(Material::Metal), Role::Skin, 100, 0, 0};
                state.cells[index] = {100, Custody::Fragment, 1, 0};
            }
        }
    state.authored[0] = {static_cast<std::uint8_t>(Material::Metal), Role::Core, 100, 0, 0};
    state.cells[0] = {100, Custody::Airframe, 0, 0};
    Model model; require(model.restore(state).accepted, "fragment_rectangle_limit_fixture");
    require(model.snapshot().rectangles.size() + model.snapshot().fragments.front().rectangles.size() == 128,
        "fragment_exact_rectangle_capacity");
    require(inspect_fragment_integrity(model, 1).coherent, "capacity_fixture_fragment_connected");
    const auto signature = model.snapshot().signature;
    const Damage puncture{87, 100}; // x23,y1, middle of a width-three run
    const auto rejected = apply_fragment_damage(model, identity(model, 1), generation, std::span<const Damage>(&puncture, 1));
    require(!rejected.mutation.accepted && rejected.mutation.reason == "collider_rectangle_budget" &&
        !rejected.retire_body && model.snapshot().signature == signature, "fragment_damage_preserves_explicit_geometry_capacity_refusal");
    accounted(model);
}

void repeated_fragment_contacts() {
    ++cases;
    std::uint32_t random = 0x7a5d31U;
    const auto next = [&]() { random ^= random << 13; random ^= random >> 17; random ^= random << 5; return random; };
    std::uint32_t contacts = 0, retired = 0;
    for (int cycle = 0; cycle < 64; ++cycle) {
        auto model = specimen(); const auto id = model.snapshot().fragments.front().id;
        const auto other = model.snapshot().fragments.back(); const auto before = model.state();
        for (int hit = 0; hit < 32; ++hit) {
            const auto found = std::find_if(model.snapshot().fragments.begin(), model.snapshot().fragments.end(),
                [&](const Fragment& fragment) { return fragment.id == id; });
            if (found == model.snapshot().fragments.end()) break;
            const auto index = found->cells[next() % found->cells.size()];
            const Damage damage{index, (next() & 3U) == 0 ? std::uint16_t(1) : std::uint16_t(65535)};
            const auto result = apply_fragment_damage(model, identity(model, id), generation, std::span<const Damage>(&damage, 1));
            require(result.mutation.accepted, "repeated_fragment_contact_admitted"); ++contacts;
            if (result.retire_body) {
                ++retired;
                if (result.disposition == FragmentDamageDisposition::DemotedIncoherent) ++demoted_events;
                else ++retired_events;
            } else ++retained_events;
            unchanged_other(model, before, other); accounted(model);
            if (result.retire_body) break;
        }
    }
    require(contacts >= 64 && retired > 0, "repeated_fragment_contacts_exercise_real_retirement");
}
} // namespace

int main() {
    try {
        retained_and_connected_damage(); incoherent_demotion_and_capacity(); raw_restore_repair_and_complete_loss();
        identity_and_staged_failure(); exact_geometry_refusal(); repeated_fragment_contacts();
        std::cout << "AIRFRAME_FRAGMENT_DAMAGE_RESULT={\"passed\":true,\"assertions\":" << assertions << ",\"cases\":" << cases
            << ",\"retained_coherent_events\":" << retained_events << ",\"incoherent_demotions\":" << demoted_events
            << ",\"empty_retirements\":" << retired_events << ",\"recursive_child_bodies\":0,\"replacement_cycles\":64}" << '\n';
        return 0;
    } catch (const std::exception& error) {
        std::cerr << "Fragment-damage regression failed: " << error.what() << '\n';
        std::cout << "AIRFRAME_FRAGMENT_DAMAGE_RESULT={\"passed\":false,\"assertions\":" << assertions << ",\"cases\":" << cases
            << ",\"failure\":\"" << error.what() << "\"}" << '\n';
        return 1;
    }
}
