#pragma once

#include <algorithm>
#include <array>
#include <cstddef>
#include <cstdint>
#include <span>

namespace cybersand::terramechanics {

// Dimensionless experimental response. Load is a gameplay force unit; area is
// the effective footprint in cells. Speeds are cells/tick Q8 and duration is
// ticks Q8. No output is a calibrated force or a vehicle-progress guarantee.
struct ShearInput {
    std::uint32_t load = 0;
    std::uint32_t area = 1;
    std::int32_t slip_speed_q8 = 0;
    std::int32_t body_speed_q8 = 0;
    std::uint16_t duration_q8 = 256;
    std::uint16_t displacement_cap = 128;
    // Only native excavation dose is scaled; traction and pressure remain unchanged.
    std::uint16_t erosion_work_scale_q8 = 256;
};

// Consolidation resistance experiment, dimensionless and deterministic. The
// existing material's compaction strength governs how much slip work can
// disaggregate a repeatedly compressed bed. Wetting weakens this effect;
// it never changes native Water quantity or adds a mechanical force.
[[nodiscard]] constexpr std::uint16_t consolidation_work_scale_q8(
    std::uint16_t compaction_q8, std::uint16_t material_strength,
    std::uint8_t moisture) noexcept {
    constexpr std::uint32_t maximum_compaction = 255U * 256U;
    const auto compaction = std::min<std::uint32_t>(compaction_q8, maximum_compaction);
    const auto strength = std::min<std::uint32_t>(material_strength, 192U);
    const auto wet_factor = 256U - (std::uint32_t{moisture} * 3U / 4U);
    const auto reduction = std::uint64_t{strength} * compaction * wet_factor /
        (std::uint64_t{maximum_compaction} * 256U);
    return static_cast<std::uint16_t>(256U - reduction);
}

struct ShearParameters {
    std::uint16_t friction_q8 = 154;
    std::uint16_t cohesion_q8 = 0;
    std::uint16_t mobilization_distance_q8 = 256;
    std::uint32_t excavation_resistance = 16;
    std::uint16_t slip_softening_q8 = 128;
};

struct ShearState {
    // Pressure(Q8) * slip-distance(Q16); retained fractional work, not matter.
    // Whole requests above displacement_cap are reported and discarded, so
    // pathological spinning can never build an unbounded deferred-work debt.
    std::uint64_t fractional_dose_q24 = 0;
    std::uint32_t resistance_identity = 0;
};

struct ShearResponse {
    bool valid = false;
    std::uint32_t traction_limit_q8 = 0;
    std::uint32_t traction_proxy_q8 = 0;
    std::uint32_t resistance_proxy_q8 = 0;
    std::uint32_t requested_cells = 0;
    std::uint32_t saturated_cells = 0;
    std::uint64_t residual_dose_q24 = 0;
};

inline ShearResponse evaluate_shear(const ShearInput& input,
                                    const ShearParameters& parameters,
                                    ShearState& state) noexcept {
    ShearResponse result;
    result.residual_dose_q24 = state.fractional_dose_q24;
    constexpr std::int32_t maximum_speed_q8 = 64 * 256;
    constexpr std::uint64_t q24 = std::uint64_t{1} << 24U;
    if (input.load > 1'000'000U || input.area == 0U || input.area > 16'384U ||
        input.slip_speed_q8 < -maximum_speed_q8 || input.slip_speed_q8 > maximum_speed_q8 ||
        input.body_speed_q8 < -maximum_speed_q8 || input.body_speed_q8 > maximum_speed_q8 ||
        input.duration_q8 > 256U || input.displacement_cap > 128U ||
        input.erosion_work_scale_q8 < 64U || input.erosion_work_scale_q8 > 256U ||
        parameters.friction_q8 > 512U ||
        parameters.mobilization_distance_q8 == 0U ||
        parameters.mobilization_distance_q8 > 4096U ||
        parameters.excavation_resistance == 0U ||
        parameters.excavation_resistance > 1'000'000U ||
        parameters.slip_softening_q8 > 256U) {
        return result;
    }
    const auto threshold = static_cast<std::uint64_t>(parameters.excavation_resistance) * q24;
    if ((state.resistance_identity != 0U &&
         state.resistance_identity != parameters.excavation_resistance) ||
        state.fractional_dose_q24 >= threshold) {
        return result;
    }
    result.valid = true;
    if (input.load == 0U || input.duration_q8 == 0U) return result;
    const auto absolute_speed = [](std::int32_t value) {
        return static_cast<std::uint64_t>(value < 0 ? -static_cast<std::int64_t>(value) : value);
    };
    const auto slip = absolute_speed(input.slip_speed_q8);
    const auto body = absolute_speed(input.body_speed_q8);
    const auto limit = static_cast<std::uint64_t>(input.load) * parameters.friction_q8 +
                       static_cast<std::uint64_t>(input.area) * parameters.cohesion_q8;
    result.traction_limit_q8 = static_cast<std::uint32_t>(limit);
    const auto distance_q16 = slip * input.duration_q8;
    const auto mobilization_q16 =
        static_cast<std::uint64_t>(parameters.mobilization_distance_q8) * 256U;
    const auto mobilized = limit * distance_q16 / (distance_q16 + mobilization_q16);
    const auto softened = mobilized * 65'536U /
        (65'536U + slip * parameters.slip_softening_q8);
    result.traction_proxy_q8 = static_cast<std::uint32_t>(softened);
    result.resistance_proxy_q8 = static_cast<std::uint32_t>(limit * body / (body + 256U));

    // Quantize pressure once, before integrating duration. Splitting an admitted
    // step into smaller Q8 durations preserves this work exactly.
    const auto pressure_q8 = static_cast<std::uint64_t>(input.load) * 256U / input.area;
    // Scale before duration integration so fixed-state subdivision remains exact.
    // Keep the original resistance identity and bounded residual; no deferred
    // whole-cell work is hidden in history when consolidation suppresses it.
    const auto erosion_pressure_q8 = pressure_q8 * input.erosion_work_scale_q8 / 256U;
    const auto total = state.fractional_dose_q24 + erosion_pressure_q8 * distance_q16;
    const auto whole = total / threshold;
    result.requested_cells = static_cast<std::uint32_t>(
        std::min<std::uint64_t>(whole, input.displacement_cap));
    result.saturated_cells = static_cast<std::uint32_t>(whole - result.requested_cells);
    state.fractional_dose_q24 = total % threshold;
    state.resistance_identity = parameters.excavation_resistance;
    result.residual_dose_q24 = state.fractional_dose_q24;
    return result;
}

struct TransferRequest {
    std::int64_t sx = 0;
    std::int64_t sy = 0;
    std::int64_t left = 0;
    std::int64_t right = 0;  // inclusive source footprint, at most 128 columns
    std::int8_t direction = 1;  // desired soil displacement, not vehicle direction
    std::uint8_t margin = 16;
    std::uint8_t height = 16;
    // Bounded cyclic berth preference. The caller may rotate this between
    // sources/steps to distribute displaced matter within the same margin.
    std::uint8_t search_start = 0;
    // Limit net upward relocation, independently of route clearance. The
    // default preserves the original transport law. A clearance lift may be
    // needed to cross existing geometry, but is not a licence to stack soil.
    std::uint8_t maximum_deposit_rise = 32;
    // Optional exact destination from a native surface observation. A stale
    // observation cannot authorize a different destination on the same column.
    std::int64_t required_deposit_y = 1'000'000'001;
    // Experimental V8: reuse proven source-column clearance within this
    // single exclusive, non-mutating search. Never cache across relocations.
    bool reuse_source_clearance = false;
};

struct TransferBudget {
    std::uint32_t examinations_remaining = 16'384;
    std::uint32_t moves_remaining = 128;
};

enum class TransferOutcome : std::uint8_t {
    Moved,
    InvalidRequest,
    NoSource,
    SourceBlocked,
    NoBerth,
    BudgetExhausted,
    MoveRefused
};

struct TransferResult {
    TransferOutcome outcome = TransferOutcome::InvalidRequest;
    std::int64_t dx = 0;
    std::int64_t dy = 0;
    std::uint16_t source_material = 0;
    std::uint32_t examined_cells = 0;
    std::uint32_t removed_cells = 0;
    std::uint32_t deposited_cells = 0;
    std::uint32_t transformed_cells = 0;
    std::uint32_t lost_cells = 0;
};

inline bool valid_transfer_request(const TransferRequest& request) noexcept {
    constexpr std::int64_t coordinate_limit = 1'000'000'000;
    return request.sx >= -coordinate_limit && request.sx <= coordinate_limit &&
           request.sy >= -coordinate_limit && request.sy <= coordinate_limit &&
           request.left >= -coordinate_limit && request.right <= coordinate_limit &&
           request.left <= request.sx && request.sx <= request.right &&
           request.right - request.left < 128 &&
           (request.direction == -1 || request.direction == 1) &&
           request.margin >= 1U && request.margin <= 32U &&
           request.height >= 1U && request.height <= 32U &&
           request.search_start < request.margin && request.maximum_deposit_rise <= 32;
}

// Exclusive owner, between native ticks. Store must provide:
//   in_bounds(x,y), is_empty(x,y), is_blocked(x,y), material(x,y), supports(x,y)
//   move(sx,sy,dx,dy) -> bool
// A successful move preserves the complete cell tuple and relevant sidecars.
// A false move must leave authority unchanged. Construction must pre-reserve
// destinations and thermal state; this helper allocates nothing. Source soil
// selection remains the caller's responsibility. Water never supplies support.
//
// A berth must be Empty, unmasked and immediately above supported material.
// The entire up/across/down route is checked before one conservative relocation.
// This is bounded parcel redistribution, not a ballistic particle simulation.
// Every actual examination (including out-of-bounds) consumes the shared
// budget. A V8 source-prefix proof may eliminate redundant reads during one
// search. Failure never removes the source.
template <class Store>
TransferResult transfer_to_berm(Store& store, const TransferRequest& request,
                                TransferBudget& budget) {
    TransferResult result;
    result.dx = request.sx;
    result.dy = request.sy;
    const auto initial_examinations = budget.examinations_remaining;
    const auto finish = [&](TransferOutcome outcome) {
        result.outcome = outcome;
        result.examined_cells = initial_examinations - budget.examinations_remaining;
        return result;
    };
    if (!valid_transfer_request(request)) return finish(TransferOutcome::InvalidRequest);
    if (budget.moves_remaining == 0U) return finish(TransferOutcome::BudgetExhausted);

    struct Probe {
        bool inside = false;
        bool blocked = false;
        bool empty = false;
        bool supported = false;
        std::uint16_t material = 0;
    };
    bool exhausted = false;
    const auto inspect = [&](std::int64_t x, std::int64_t y) {
        Probe probe;
        if (budget.examinations_remaining == 0U) {
            exhausted = true;
            return probe;
        }
        --budget.examinations_remaining;
        probe.inside = store.in_bounds(x, y);
        if (!probe.inside) return probe;
        probe.blocked = store.is_blocked(x, y);
        if (probe.blocked) return probe;
        probe.empty = store.is_empty(x, y);
        if (!probe.empty) {
            probe.material = static_cast<std::uint16_t>(store.material(x, y));
            probe.supported = store.supports(x, y);
        }
        return probe;
    };
    const auto source = inspect(request.sx, request.sy);
    if (exhausted) return finish(TransferOutcome::BudgetExhausted);
    if (!source.inside || source.empty) return finish(TransferOutcome::NoSource);
    if (source.blocked) return finish(TransferOutcome::SourceBlocked);
    result.source_material = source.material;
    const auto empty_at = [&](std::int64_t x, std::int64_t y) {
        const auto probe = inspect(x, y);
        return probe.inside && !probe.blocked && probe.empty;
    };
    // All lift routes share a monotone vertical source prefix. No store
    // mutation is permitted until a complete route succeeds and returns.
    // Retain the first obstruction as well as the verified clear prefix:
    // every higher lift necessarily crosses the same obstruction.
    std::int64_t source_clear_lift = 0;
    bool source_prefix_blocked = false;
    const auto route_clear = [&](std::int64_t tx, std::int64_t ty, std::int64_t clearance) {
        if (request.reuse_source_clearance) {
            const auto lift = request.sy - clearance;
            if (lift > source_clear_lift) {
                if (source_prefix_blocked) return false;
                while (source_clear_lift < lift) {
                    if (!empty_at(request.sx, request.sy - source_clear_lift - 1)) {
                        if (!exhausted) source_prefix_blocked = true;
                        return false;
                    }
                    ++source_clear_lift;
                }
            }
        } else {
            for (auto y = request.sy - 1; y >= clearance; --y) {
                if (!empty_at(request.sx, y)) return false;
            }
        }
        const std::int64_t step = tx > request.sx ? 1 : -1;
        for (auto x = request.sx + step;; x += step) {
            if (!empty_at(x, clearance)) return false;
            if (x == tx) break;
        }
        for (auto y = clearance + 1; y <= ty; ++y) {
            if (!empty_at(tx, y)) return false;
        }
        return true;
    };
    const auto edge = request.direction > 0 ? request.right : request.left;
    for (std::uint32_t attempt = 0; attempt < request.margin; ++attempt) {
        const auto offset = 1U + (request.search_start + attempt) % request.margin;
        const auto tx = edge + static_cast<std::int64_t>(request.direction) * offset;
        bool found_support = false;
        std::int64_t ty = 0;
        if (request.required_deposit_y != 1'000'000'001) {
            // A known rut surface was observed by the native owner. Verify its
            // exact destination and support directly; scanning down from the
            // maximum lift height can encounter a chassis overhead even when
            // the actual parcel route lies entirely below it. Never search
            // through that chassis or bypass the subsequent route checks.
            ty = request.required_deposit_y;
            if (ty < request.sy - request.height - 1 ||
                ty >= request.sy + request.height) continue;
            const auto berth = inspect(tx, ty);
            const auto support = inspect(tx, ty + 1);
            if (exhausted) return finish(TransferOutcome::BudgetExhausted);
            found_support = berth.inside && !berth.blocked && berth.empty &&
                support.inside && !support.blocked && !support.empty && support.supported;
        } else {
            for (auto y = request.sy - request.height; y <= request.sy + request.height; ++y) {
                const auto probe = inspect(tx, y);
                if (exhausted) return finish(TransferOutcome::BudgetExhausted);
                if (!probe.inside) continue;
                if (probe.blocked) break;
                if (probe.empty) continue;
                if (probe.supported) {
                    ty = y - 1;
                    found_support = true;
                }
                // A liquid or unsupported carrier cannot be searched through to
                // invent a solid surface underneath it.
                break;
            }
        }
        if (!found_support || request.sy - ty > request.height ||
            request.sy - ty > request.maximum_deposit_rise ||
            (request.required_deposit_y != 1'000'000'001 &&
             request.required_deposit_y != ty)) continue;
        const auto first_lift = std::max<std::int64_t>(1, request.sy - ty);
        for (auto lift = first_lift; lift <= request.height; ++lift) {
            if (route_clear(tx, ty, request.sy - lift)) {
                if (!store.move(request.sx, request.sy, tx, ty))
                    return finish(TransferOutcome::MoveRefused);
                --budget.moves_remaining;
                result.dx = tx;
                result.dy = ty;
                result.removed_cells = 1;
                result.deposited_cells = 1;
                return finish(TransferOutcome::Moved);
            }
            if (exhausted) return finish(TransferOutcome::BudgetExhausted);
            if (request.reuse_source_clearance && source_prefix_blocked &&
                lift > source_clear_lift) break;
        }
    }
    return finish(TransferOutcome::NoBerth);
}

struct TransferBatchResult {
    bool valid = false;
    std::uint32_t processed = 0;
    std::uint32_t moved = 0;
    std::array<TransferResult, 128> rows{};
};

// The caller supplies a fixed snapshot of distinct source coordinates. All
// sources must share one footprint; destinations are outside it, so a source
// deposited by this batch cannot be processed again. Both pivot directions may
// be mixed. Validation of the entire request list precedes any mutation.
template <class Store>
TransferBatchResult transfer_batch(Store& store,
                                   std::span<const TransferRequest> requests,
                                   TransferBudget& budget) {
    TransferBatchResult result;
    if (requests.size() > result.rows.size()) return result;
    for (std::size_t i = 0; i < requests.size(); ++i) {
        if (!valid_transfer_request(requests[i]) ||
            requests[i].left != requests[0].left || requests[i].right != requests[0].right) {
            return result;
        }
        for (std::size_t j = 0; j < i; ++j) {
            if (requests[i].sx == requests[j].sx && requests[i].sy == requests[j].sy)
                return result;
        }
    }
    result.valid = true;
    for (const auto& request : requests) {
        const auto row = transfer_to_berm(store, request, budget);
        result.rows[result.processed++] = row;
        if (row.outcome == TransferOutcome::Moved) ++result.moved;
        if (row.outcome == TransferOutcome::BudgetExhausted) break;
    }
    return result;
}

}  // namespace cybersand::terramechanics
