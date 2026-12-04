#pragma once

#include "cybersand/world.hpp"

#include <algorithm>
#include <array>
#include <cstdint>
#include <limits>
#include <numeric>
#include <string_view>

namespace cybersand {

// Opt-in, exclusive-owner native boundary journal. This is NOT part of Cell or
// the persisted World format. The owner must refuse saves while owned_quantity
// is nonzero, and retire the matching particle population before ending it.
// The native quantity ledger records passage across its existing ExternalEdit
// boundary; this separate journal distinguishes transfer from authored water.
class HybridWaterExchange {
public:
    static constexpr std::size_t maximum_region_cells = 4096;
    enum class Phase { Idle, DebitEscrow, ReturnReserved, ReturnEscrow, Held };
    struct Result {
        bool ok = false;
        std::string_view code = "refused";
        std::uint64_t token = 0;
        std::uint64_t moved = 0;
    };
    struct Calibration {
        std::uint64_t numerator = 0, denominator = 1;
        bool valid = false;
    };

    // Salva2D 0.10.0 default volume is (16/5)*radius^2. Arguments are
    // fixed-point radius and native cell pitch in the SAME physical coordinates.
    // Reduction preserves a fractional native-quantity residual explicitly.
    static Calibration calibrate(std::uint32_t radius_numerator,
                                 std::uint32_t radius_denominator,
                                 std::uint32_t cell_numerator,
                                 std::uint32_t cell_denominator,
                                 std::uint16_t native_maximum) noexcept {
        if (!radius_numerator || !radius_denominator || !cell_numerator ||
            !cell_denominator || !native_maximum || radius_numerator > 4096 ||
            radius_denominator > 4096 || cell_numerator > 4096 || cell_denominator > 4096)
            return {};
        // Reduce factor arrays before multiplication; reject overflow rather
        // than approximating a quantity or changing physical particle volume.
        std::array<std::uint64_t, 6> ns{16, radius_numerator, radius_numerator,
            cell_denominator, cell_denominator, native_maximum};
        std::array<std::uint64_t, 5> ds{5, radius_denominator, radius_denominator,
            cell_numerator, cell_numerator};
        for (auto& n : ns) for (auto& d : ds) { const auto g = std::gcd(n, d); n /= g; d /= g; }
        std::uint64_t n = 1, d = 1;
        for (const auto v : ns) { if (v > UINT64_MAX / n) return {}; n *= v; }
        for (const auto v : ds) { if (v > UINT64_MAX / d) return {}; d *= v; }
        return {n, d, true};
    }

    [[nodiscard]] Phase phase() const noexcept { return phase_; }
    [[nodiscard]] std::uint64_t token() const noexcept { return token_; }
    [[nodiscard]] std::uint64_t escrow() const noexcept { return escrow_; }
    [[nodiscard]] std::uint64_t particle_owned() const noexcept { return particle_owned_; }
    [[nodiscard]] std::uint64_t pending_return() const noexcept { return pending_return_; }
    [[nodiscard]] std::uint64_t native_debited() const noexcept { return native_debited_; }
    [[nodiscard]] std::uint64_t native_credited() const noexcept { return native_credited_; }
    [[nodiscard]] std::uint64_t owned_quantity() const noexcept { return particle_owned_ + escrow_; }
    [[nodiscard]] bool balanced() const noexcept {
        return phase_ != Phase::Held && native_debited_ >= native_credited_ &&
            native_debited_ - native_credited_ == particle_owned_ + escrow_ &&
            pending_return_ <= particle_owned_;
    }
    [[nodiscard]] static std::string_view phase_name(Phase p) noexcept {
        switch (p) {
        case Phase::Idle: return "idle";
        case Phase::DebitEscrow: return "native_debit_escrow";
        case Phase::ReturnReserved: return "retirement_pending";
        case Phase::ReturnEscrow: return "retired_escrow";
        case Phase::Held: return "held";
        }
        return "unknown";
    }

    // A source reservation and exact native debit occur in one owner call.
    // No native tick or other mutation may run inside this operation. Partial
    // application is retained in escrow; never rollback by destructive paint.
    Result take(World& world, RectI64 region, std::uint64_t quantity) {
        if (phase_ != Phase::Idle) return refuse("transaction_pending");
        if (const auto reason = eligible(world, region); !reason.empty()) return refuse(reason);
        if (!quantity || quantity > maximum_region_cells * 255ULL) return refuse("quantity_out_of_range");
        const auto capacity = scan(world, region, false, quantity, true);
        if (capacity < quantity) return refuse("insufficient_native_quantity");
        if (native_debited_ > UINT64_MAX - quantity || next_token_ == UINT64_MAX)
            return refuse("journal_capacity");
        token_ = ++next_token_;
        phase_ = Phase::DebitEscrow;
        region_ = region;
        const auto moved = apply(world, false);
        if (phase_ == Phase::Held) return {false, "native_write_ambiguous", token_, moved};
        return {moved == quantity, moved == quantity ? "native_debited" : "partial_debit_retained", token_, moved};
    }

    // This acknowledges an actual backend admission receipt; it does not create
    // a particle. Only an exclusive homogeneous population may use this journal.
    // External brush admissions must use a separate population and ledger.
    Result acknowledge_admission(std::uint64_t token, std::uint64_t quantity) noexcept {
        if (phase_ != Phase::DebitEscrow || token != token_ || !quantity || quantity != escrow_)
            return refuse("admission_identity_or_quantity");
        particle_owned_ += quantity;
        escrow_ = 0;
        phase_ = Phase::Idle;
        return {true, "particle_admitted", token_, quantity};
    }

    // Reservation is a checked capacity claim, not an occupancy mask or native
    // credit. Native simulation may continue. If terrain changes while backend
    // retirement is pending, deposition revalidates and retains any residual.
    Result reserve_return(World& world, RectI64 region, std::uint64_t quantity) {
        if (phase_ != Phase::Idle) return refuse("transaction_pending");
        if (const auto reason = eligible(world, region); !reason.empty()) return refuse(reason);
        if (!quantity || quantity > particle_owned_) return refuse("particle_quantity_unavailable");
        if (scan(world, region, true, quantity, false) < quantity) return refuse("native_capacity_unavailable");
        if (next_token_ == UINT64_MAX) return refuse("journal_capacity");
        token_ = ++next_token_;
        phase_ = Phase::ReturnReserved;
        pending_return_ = quantity;
        region_ = region;
        return {true, "capacity_reserved", token_, 0};
    }

    // The caller must possess a completed mechanical-step removal receipt.
    // Merely submitting delete_points is explicitly insufficient.
    Result acknowledge_retirement(std::uint64_t token, std::uint64_t quantity) noexcept {
        if (phase_ != Phase::ReturnReserved || token != token_ || quantity != pending_return_ || !quantity)
            return refuse("retirement_identity_or_quantity");
        particle_owned_ -= quantity;
        escrow_ += quantity;
        pending_return_ = 0;
        phase_ = Phase::ReturnEscrow;
        return {true, "retirement_acknowledged", token_, quantity};
    }

    // Only use before issuing any backend deletion. Once submitted, the owner
    // keeps the reservation until completed observation resolves it.
    Result cancel_unsubmitted_return(std::uint64_t token) noexcept {
        if (phase_ != Phase::ReturnReserved || token != token_) return refuse("return_identity");
        pending_return_ = 0;
        phase_ = Phase::Idle;
        return {true, "unsubmitted_return_cancelled", token_, 0};
    }

    Result deposit(World& world, RectI64 region, std::uint64_t token) {
        if ((phase_ != Phase::DebitEscrow && phase_ != Phase::ReturnEscrow) || token != token_)
            return refuse("escrow_identity");
        if (const auto reason = eligible(world, region); !reason.empty()) return refuse(reason);
        const auto quantity = escrow_;
        if (!quantity) return refuse("empty_escrow");
        const auto available = scan(world, region, true, quantity, true);
        if (!available) return refuse("native_capacity_unavailable");
        const auto moved = apply(world, true);
        if (phase_ == Phase::Held) return {false, "native_write_ambiguous", token_, moved};
        if (!escrow_) phase_ = Phase::Idle;
        return {true, escrow_ ? "partial_credit_retained" : "native_credited", token_, moved};
    }

private:
    struct Change { std::int64_t x = 0, y = 0; std::uint16_t before = 0, after = 0; std::uint8_t coherence = 0; };
    std::array<Change, maximum_region_cells> changes_{};
    std::size_t change_count_ = 0;
    Phase phase_ = Phase::Idle;
    RectI64 region_{};
    std::uint64_t next_token_ = 0, token_ = 0;
    std::uint64_t escrow_ = 0, particle_owned_ = 0, pending_return_ = 0;
    std::uint64_t native_debited_ = 0, native_credited_ = 0;

    [[nodiscard]] Result refuse(std::string_view code) const noexcept { return {false, code, token_, 0}; }
    [[nodiscard]] static std::string_view eligible(const World& world, RectI64 r) noexcept {
        if (world.has_failed() || world.is_tick_in_progress()) return "native_world_unavailable";
        // Initial contract intentionally admits only mass8 FreeMass. Other
        // solvers' pressure, momentum and indivisible quantity require distinct
        // adapters, not silent normalization to this representation.
        if (world.config().water_experiment_policy.maximum() != 255 || world.pressure_flow_enabled() ||
            world.wave_flow_enabled() || world.whole_cell_water_enabled() || world.ballistic_water_enabled())
            return "native_policy_unsupported";
        if (r.width < 1 || r.height < 1 || r.width > static_cast<std::int64_t>(maximum_region_cells) ||
            r.height > static_cast<std::int64_t>(maximum_region_cells) ||
            r.width > static_cast<std::int64_t>(maximum_region_cells) / r.height ||
            r.x > INT64_MAX - (r.width - 1) || r.y > INT64_MAX - (r.height - 1))
            return "region_out_of_range";
        return {};
    }

    std::uint64_t scan(const World& world, RectI64 r, bool credit,
                       std::uint64_t requested, bool retain) {
        if (retain) change_count_ = 0;
        std::uint64_t total = 0;
        for (std::int64_t dy = 0; dy < r.height && total < requested; ++dy) {
            for (std::int64_t dx = 0; dx < r.width && total < requested; ++dx) {
                const auto x = r.x + dx, y = r.y + dy;
                const auto material = world.stored_material(x, y);
                if ((material != Material::Water && (material != Material::Empty || !credit)) ||
                    world.transient_obstacle_at(x, y) != 0) continue;
                const auto before = material == Material::Water ? world.stored_state_a(x, y) : std::uint16_t{0};
                if (before > 255) continue;
                const auto capacity = credit ? 255U - before : before;
                const auto part = static_cast<std::uint16_t>(std::min<std::uint64_t>(capacity, requested - total));
                if (!part) continue;
                if (retain) changes_[change_count_++] = {x, y, before,
                    static_cast<std::uint16_t>(credit ? before + part : before - part),
                    material == Material::Water ? world.stored_state_b(x, y) : std::uint8_t{0}};
                total += part;
            }
        }
        return total;
    }

    std::uint64_t apply(World& world, bool credit) {
        std::uint64_t moved = 0;
        for (std::size_t i = 0; i < change_count_; ++i) {
            const auto& c = changes_[i];
            // Native World already exists and the adapter holds exclusive
            // ownership. Recheck each site so even an unexpected refusal never
            // writes into a body or a changed foreign material.
            const auto material = world.stored_material(c.x, c.y);
            if ((material != Material::Empty && material != Material::Water) ||
                world.transient_obstacle_at(c.x, c.y) != 0 ||
                (material == Material::Water ? world.stored_state_a(c.x, c.y) : 0U) != c.before)
                break;
            try {
                const bool changed = world.set_cell_state(c.x, c.y, Material::Water, c.after, c.coherence);
                const auto after_material = world.stored_material(c.x, c.y);
                const auto actual = after_material == Material::Water ? world.stored_state_a(c.x, c.y) : 0U;
                if (!changed || (after_material != Material::Water && after_material != Material::Empty) ||
                    actual != c.after) { phase_ = Phase::Held; break; }
            } catch (...) {
                // Keep the original exception and journal. The adapter places
                // the World on HOLD; no particle admission or credit follows.
                phase_ = Phase::Held;
                throw;
            }
            const auto part = static_cast<std::uint64_t>(credit ? c.after - c.before : c.before - c.after);
            if (credit) { escrow_ -= part; native_credited_ += part; }
            else { escrow_ += part; native_debited_ += part; }
            moved += part;
        }
        return moved;
    }
};

} // namespace cybersand
