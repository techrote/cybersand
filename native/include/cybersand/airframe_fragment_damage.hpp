#pragma once

#include "cybersand/airframe_lab.hpp"
#include <type_traits>

namespace cybersand::airframe_lab {

struct FragmentIntegrity {
    bool accepted = false, coherent = false;
    std::string reason;
    std::uint64_t fragment_id = 0;
    std::uint32_t cells = 0, components = 0, visited_cells = 0;
};

[[nodiscard]] inline FragmentIntegrity inspect_fragment_integrity(const Model& model, std::uint64_t fragment_id) {
    FragmentIntegrity result; result.fragment_id = fragment_id;
    if (!model.configured()) { result.reason = "unconfigured_airframe"; return result; }
    const auto& snapshot = model.snapshot();
    const auto found = std::find_if(snapshot.fragments.begin(), snapshot.fragments.end(),
        [&](const Fragment& fragment) { return fragment.id == fragment_id; });
    if (found == snapshot.fragments.end()) { result.reason = "unknown_fragment"; return result; }
    if (snapshot.cells.size() > kMaximumCells || found->cells.size() > kMaximumCells) {
        result.reason = "fragment_integrity_capacity"; return result;
    }
    std::array<std::uint8_t, kMaximumCells> selected{}, seen{};
    for (const auto index : found->cells) {
        if (index >= snapshot.cells.size() || snapshot.cells[index].custody != Custody::Fragment ||
            snapshot.cells[index].fragment_id != fragment_id || selected[index]) {
            result.reason = "invalid_fragment_custody"; return result;
        }
        selected[index] = 1;
    }
    std::vector<std::uint16_t> queue; queue.reserve(found->cells.size());
    for (const auto seed : found->cells) {
        if (seen[seed]) continue;
        ++result.components; queue.clear(); queue.push_back(seed); seen[seed] = 1;
        for (std::size_t head = 0; head < queue.size(); ++head) {
            const auto index = queue[head]; ++result.visited_cells;
            detail::neighbors(model.state(), index, [&](std::uint16_t next) {
                if (selected[next] && !seen[next]) { seen[next] = 1; queue.push_back(next); }
            });
        }
    }
    result.cells = static_cast<std::uint32_t>(found->cells.size());
    result.coherent = result.components == 1;
    result.accepted = true;
    return result;
}

struct FragmentDamageIdentity {
    std::uint64_t generation = 0, revision = 0, signature = 0, fragment_id = 0;
};
enum class FragmentDamageDisposition : std::uint8_t { Refused, RetainedCoherent, DemotedIncoherent, RetiredEmpty };
struct FragmentDamageOutcome {
    Result mutation;
    FragmentDamageDisposition disposition = FragmentDamageDisposition::Refused;
    std::uint64_t fragment_id = 0;
    bool retire_body = false;
    std::uint32_t components_before = 0, components_after_damage = 0;
    std::uint32_t damage_changed_cells = 0, demoted_cells = 0;
    std::uint32_t required_debris_slots = 0, connectivity_visits = 0;
};
[[nodiscard]] inline const char* fragment_damage_disposition_name(FragmentDamageDisposition disposition) noexcept {
    switch (disposition) {
    case FragmentDamageDisposition::Refused: return "refused";
    case FragmentDamageDisposition::RetainedCoherent: return "retained_coherent";
    case FragmentDamageDisposition::DemotedIncoherent: return "demoted_incoherent";
    case FragmentDamageDisposition::RetiredEmpty: return "retired_empty";
    }
    return "invalid";
}

// Lab policy for a second impact on one actual detached body. It deliberately
// does not recursively promote child islands. If that body's material loses
// connectivity, all of its remaining cells enter the existing native debris
// outbox with the SAME source_fragment_id. This retires one incoherent physics
// owner without creating unbounded child bodies or discarding material.
//
// Call only at the existing exclusive physics/material mutation boundary.
// The host must stop publishing/stepping a retired body and retain its last
// transform and point-velocity source until every parcel is acknowledged.
// Material coordinates alone cannot supply that departed body's world pose.
// Native state is staged privately: capacity/identity/refusal leaves it intact.
[[nodiscard]] inline FragmentDamageOutcome apply_fragment_damage(Model& model,
    const FragmentDamageIdentity& identity, std::uint64_t current_generation,
    std::span<const Damage> edits, std::size_t available_debris_slots = kMaximumCells) {
    static_assert(std::is_nothrow_move_assignable_v<Model>, "fragment custody commit must not allocate");
    FragmentDamageOutcome outcome; outcome.fragment_id = identity.fragment_id;
    const auto refuse = [&](const char* reason) {
        outcome.mutation = {false, reason, 0, model.configured() ? model.snapshot().revision : 0, {}};
        outcome.disposition = FragmentDamageDisposition::Refused; outcome.retire_body = false;
        outcome.damage_changed_cells = 0; outcome.demoted_cells = 0;
        outcome.components_after_damage = outcome.components_before;
        return outcome;
    };
    if (!model.configured()) return refuse("unconfigured_airframe");
    if (!current_generation || current_generation > kMaximumSerial || identity.generation != current_generation)
        return refuse("stale_fragment_generation");
    if (identity.revision != model.snapshot().revision || identity.signature != model.snapshot().signature)
        return refuse("stale_fragment_snapshot");
    if (edits.size() > kMaximumCells || available_debris_slots > kMaximumCells)
        return refuse("fragment_damage_capacity");
    const auto before = inspect_fragment_integrity(model, identity.fragment_id);
    if (!before.accepted) return refuse("unknown_or_invalid_fragment");
    outcome.components_before = before.components;
    outcome.connectivity_visits = before.visited_cells;
    for (const auto& edit : edits) {
        if (edit.index >= model.state().cells.size()) return refuse("invalid_fragment_damage_cell");
        const auto& cell = model.state().cells[edit.index];
        if (cell.custody != Custody::Fragment || cell.fragment_id != identity.fragment_id)
            return refuse("fragment_damage_owner_mismatch");
    }
    Model staged = model;
    const auto damage = staged.damage(edits, identity.revision);
    if (!damage.accepted) return refuse(damage.reason.c_str());
    outcome.disposition = FragmentDamageDisposition::RetainedCoherent;
    outcome.damage_changed_cells = damage.changed_cells;
    const auto found = std::find_if(staged.snapshot().fragments.begin(), staged.snapshot().fragments.end(),
        [&](const Fragment& fragment) { return fragment.id == identity.fragment_id; });
    if (found == staged.snapshot().fragments.end()) {
        outcome.disposition = FragmentDamageDisposition::RetiredEmpty; outcome.retire_body = true;
    } else {
        const auto after = inspect_fragment_integrity(staged, identity.fragment_id);
        if (!after.accepted) return refuse("invalid_post_damage_fragment");
        outcome.components_after_damage = after.components;
        outcome.connectivity_visits += after.visited_cells;
        if (!after.coherent) {
            const auto demotion = staged.demote_fragment(staged.snapshot().revision, identity.fragment_id);
            if (!demotion.accepted) return refuse(demotion.reason.c_str());
            outcome.disposition = FragmentDamageDisposition::DemotedIncoherent;
            outcome.retire_body = true; outcome.demoted_cells = demotion.changed_cells;
        }
    }
    const auto new_debris = staged.snapshot().pending_debris.size() - model.snapshot().pending_debris.size();
    outcome.required_debris_slots = static_cast<std::uint32_t>(new_debris);
    if (new_debris > available_debris_slots) return refuse("fragment_demotion_debris_capacity");
    std::uint32_t changed = 0;
    for (std::size_t i = 0; i < model.state().cells.size(); ++i) {
        const auto& old = model.state().cells[i]; const auto& now = staged.state().cells[i];
        if (old.strength != now.strength || old.custody != now.custody ||
            old.fragment_id != now.fragment_id || old.parcel_serial != now.parcel_serial) ++changed;
    }
    model = std::move(staged);
    outcome.mutation = {true, {}, changed, model.snapshot().revision, {}};
    return outcome;
}

} // namespace cybersand::airframe_lab
