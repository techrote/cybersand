#pragma once

#include "cyber_prepared_level_payload.hpp"

#include <string_view>
#include <chrono>
#include <cmath>
#include "workbench_extent.hpp"
#include "wave_hybrid_options.hpp"
#include "workbench_retained_setup.hpp"
#include "cybersand/default_demo_recipe.hpp"

// Implementation of the adapter-owned preparation slot. No native World
// pointer crosses the Godot boundary; only a token and copied value receipts do.
namespace godot {
namespace prepared_liquid_detail {
// Diagnostic-only lap clock; written to a Dictionary on every exit path.
// Laps are sequential and disjoint: each phase runs from the end of the
// previous lap's bookkeeping to this lap's first clock read, so Dictionary
// writes are never charged to a phase. That bookkeeping is measured and
// reported as instrumentation_overhead_duration_nsec. total_duration_usec runs
// from `started` (after constructor bookkeeping) to the destructor's first
// clock read, so it includes lap/put bookkeeping but not the constructor's or
// the destructor's final writes. Values written with
// put() describe nested sub-phases or counts and are named so.
struct PhaseClock {
    using Clock = std::chrono::steady_clock;
    Dictionary& out;
    Clock::time_point started, last;
    Clock::duration overhead{};
    explicit PhaseClock(Dictionary& target, bool report_sha256 = true) : out(target) {
        const auto entered = Clock::now();
        out.clear();
        if (report_sha256) out["sha256_x86_extensions_flag"] = cybersand::Sha256::hardware_accelerated() ? 1 : 0;
        started = last = Clock::now();
        overhead += last - entered;
    }
    void lap(const char* name) {
        const auto now = Clock::now();
        out[name] = static_cast<std::int64_t>(std::chrono::duration_cast<std::chrono::microseconds>(now - last).count());
        last = Clock::now();
        overhead += last - now;
    }
    void put(const char* name, std::int64_t value) {
        const auto before = Clock::now();
        out[name] = value;
        const auto after = Clock::now();
        overhead += after - before;
        last += after - before; // keep put() bookkeeping out of the running phase
    }
    ~PhaseClock() {
        const auto ended = Clock::now();
        out["instrumentation_overhead_duration_nsec"] = static_cast<std::int64_t>(
            std::chrono::duration_cast<std::chrono::nanoseconds>(overhead).count());
        out["total_duration_usec"] = static_cast<std::int64_t>(
            std::chrono::duration_cast<std::chrono::microseconds>(ended - started).count());
    }
};
inline Dictionary encoding(const cybersand::receipt::ReceiptEncoding& value, const char* kind) {
    Dictionary out;
    PackedByteArray bytes;
    const auto source = value.canonical_bytes();
    bytes.resize(static_cast<std::int64_t>(source.size()));
    std::copy(source.begin(), source.end(), bytes.ptrw());
    out["kind"] = kind;
    out["schema_version"] = 1;
    out["canonical_bytes"] = bytes;
    out["receipt_hash"] = String(cybersand::Sha256::hex(value.receipt_hash()).c_str());
    out["qualifications"] = static_cast<std::int64_t>(value.qualifications());
    out["eligible_for_full_matched_evidence"] = value.eligible_for_full_matched_evidence();
    return out;
}
inline String digest(const cybersand::Sha256::Digest& value) {
    return String(cybersand::Sha256::hex(value).c_str());
}

// Workbench's schema-1 Baseline is a fully resolved transport table, so
// unpack() marks it configured even though its behavior is the native default.
// Wave deliberately refuses custom transport. Admit only this exact Baseline
// representation and canonicalize it at the adapter boundary; never relax the
// numerical law's custom-transport refusal or drop a caller's actual tuning.
inline bool is_workbench_baseline_transport(const cybersand::TransportPolicy& policy) {
    constexpr std::array<std::uint8_t, 9> powders{2, 13, 14, 19, 23, 25, 26, 27, 29};
    constexpr auto mercury = static_cast<std::uint8_t>(cybersand::Material::Mercury);
    const cybersand::TransportPair defaults;
    const auto mercury_period = cybersand::InteractionPolicy{}.mercury_exchange_period;
    for (std::size_t source = 0; source < cybersand::TransportPolicy::materials; ++source) {
        if (policy.horizontal[source] != 2 || policy.cadence[source] != 1) return false;
        const bool powder = std::find(powders.begin(), powders.end(), source) != powders.end();
        for (std::size_t target = 0; target < cybersand::TransportPolicy::materials; ++target) {
            const auto& pair = policy.pairs[source * cybersand::TransportPolicy::materials + target];
            const auto permeability = source == mercury || (powder && target == mercury)
                ? mercury_period : 1U;
            if (pair.mixing != defaults.mixing || pair.carrying != defaults.carrying ||
                pair.pickup != defaults.pickup || pair.packing != defaults.packing ||
                pair.erosion != defaults.erosion || pair.permeability != permeability) return false;
        }
    }
    return true;
}
} // namespace prepared_liquid_detail

inline std::int64_t CyberDemoBridge::prepare_liquid_world(
    const Ref<CyberNativeCellWorld>& adapter, const PackedInt32Array& rectangles,
    const PackedInt32Array& profile, const PackedInt32Array& policy,
    const PackedInt32Array& water_fills, const PackedInt32Array& liquid_policy,
    const Dictionary& options) {
    if (options.has("workbench_checkpoint") &&
        (options.has("workbench_continuation") || options.has("workbench_continuation_identity"))) {
        error_ = "Pixelboats and persistent-area continuations require separate transactions";
        return 0;
    }
    if (options.has("workbench_continuation") || options.has("workbench_continuation_identity"))
        return prepare_workbench_continuation(adapter, rectangles, profile, policy, water_fills, liquid_policy, options);
    return prepare_liquid_candidate(adapter, rectangles, profile, policy, water_fills, liquid_policy, options, nullptr);
}

inline std::int64_t CyberDemoBridge::prepare_liquid_level(
    const Ref<CyberNativeCellWorld>& adapter, const PackedByteArray& payload,
    const PackedInt32Array& profile, const PackedInt32Array& policy,
    const PackedInt32Array& liquid_policy, const Dictionary& options) {
    return prepare_liquid_candidate(adapter, {}, profile, policy, {}, liquid_policy, options, &payload);
}

inline std::int64_t CyberDemoBridge::prepare_liquid_default_demo(
    const Ref<CyberNativeCellWorld>& adapter, const PackedInt32Array& liquid_policy,
    const Dictionary& options) {
    // Water precision and independent transport tuning are inherited exactly as
    // in reset_demo_world(), rather than replaced by an implicit Baseline.
    return prepare_liquid_candidate(adapter, {}, {}, {}, {}, liquid_policy, options, nullptr, true);
}

inline std::int64_t CyberDemoBridge::prepare_liquid_candidate(
    const Ref<CyberNativeCellWorld>& adapter, const PackedInt32Array& rectangles,
    const PackedInt32Array& profile, const PackedInt32Array& policy,
    const PackedInt32Array& water_fills, const PackedInt32Array& liquid_policy,
    const Dictionary& options, const PackedByteArray* level_payload, bool default_demo) {
    error_ = String();
    last_liquid_policy_refusal_.clear();
    if (adapter.is_null() || !adapter->world_ || adapter->world_->has_failed()) {
        error_ = "Healthy native World required for prepared replacement";
        return 0;
    }
    // A diagnostic MechanicalTerrain can also precede an ordinary Workbench
    // on the same adapter. Neither inventory belongs to the new World.
    if (adapter->mechanical_terrain_ && !adapter->mechanical_terrain_->empty()) {
        error_ = "Deposit tracked equipment cargo before reconstructing a Workbench World";
        return 0;
    }
    // A newer preparation always retires the preceding token, including when
    // the new request refuses. There is exactly one construction candidate.
    adapter->pending_liquid_world_.reset();
    adapter->liquid_construction_attempt_.clear();
    prepared_liquid_detail::PhaseClock clock(last_liquid_preparation_timing_);
    try {
        // The retained World is only read until commit, so its facts are
        // identical at every refusal point. Capture them only when a refusal
        // receipt needs them (one whole-World pass saved per accepted
        // preparation), but keep the capture's admission preconditions here.
        if (adapter->liquid_policy_session_generation_ != 0) {
            cybersand::setup::validate_setup_descriptor(adapter->applied_liquid_setup_);
            if (adapter->world_->tick_index() != adapter->world_->completed_tick_index())
                throw std::invalid_argument("native receipt capture requires a healthy completed boundary");
        }
        clock.lap("retained_preconditions_duration_usec");
        const auto request = std::span<const std::int32_t>(liquid_policy.ptr(),
            static_cast<std::size_t>(liquid_policy.size()));
        const auto record_refusal = [&](const cybersand::ConstructionRefusal& refusal) {
            if (refusal.policy_refusal()) refuse_liquid_policy(*refusal.policy_refusal());
            else error_ = String(std::string(refusal.failure_detail()).c_str());
            // Initial legacy Worlds have no committed construction generation.
            // Never fabricate a native attempt receipt for that state.
            if (adapter->liquid_policy_session_generation_ != 0) {
                const auto retained_before = std::make_unique<cybersand::receipt::NativeFacts>(
                    cybersand::receipt::capture_native_facts(*adapter->world_, adapter->applied_liquid_setup_));
                const auto after = std::make_unique<cybersand::receipt::NativeFacts>(
                    cybersand::receipt::capture_native_facts(*adapter->world_, adapter->applied_liquid_setup_));
                const auto attempt = cybersand::receipt::build_construction_attempt_receipt(*retained_before, *after,
                    refusal, adapter->liquid_policy_session_generation_, adapter->liquid_policy_session_generation_);
                adapter->liquid_construction_attempt_ = prepared_liquid_detail::encoding(attempt, "construction_attempt");
            }
        };
        if (const auto refused = cybersand::validate_liquid_policy_request(request)) {
            record_refusal(*refused);
            return 0;
        }
        const auto decoded = cybersand::LiquidSolverPolicy::decode(request);
        if (!default_demo && (policy.size() != 4 || policy[0] != 1 || policy[1] < 3 || policy[1] > 8 ||
            policy[2] < 0 || policy[2] > 12 || policy[3] != 0))
            throw std::invalid_argument("Invalid Water experiment policy");
        Vector2i extent{cybersand::demo::kWidth, cybersand::demo::kHeight};
        const bool workbench = options.has("workbench_response");
        String response;
        if (workbench) {
            if (level_payload || default_demo || options["workbench_response"].get_type() != Variant::STRING ||
                options.get("workbench_extent", Variant()).get_type() != Variant::VECTOR2I)
                throw std::invalid_argument("Workbench preparation requires an authored extent and response");
            response = options["workbench_response"];
            if (response != "RFT" && response != "LA" && response != "LA-SELECTIVE" && response != "LA-EVENT-OFF")
                throw std::invalid_argument("Unknown workbench response");
            extent = options["workbench_extent"];
            if (!cybersand::workbench::valid_extent(extent.x, extent.y))
                throw std::invalid_argument("Workbench extent must use 256..8192 sides in multiples of 64 and at most 8388608 cells");
        } else if (options.has("workbench_extent") || options.has("workbench_sample") || options.has("workbench_retain_cells") ||
                   options.has("workbench_convert_liquid_inventory")) {
            throw std::invalid_argument("Incomplete workbench configuration");
        }
        if (options.has("workbench_convert_liquid_inventory") &&
            options["workbench_convert_liquid_inventory"].get_type() != Variant::BOOL)
            throw std::invalid_argument("Workbench inventory conversion intent must be boolean");
        const bool convert = options.get("workbench_convert_liquid_inventory",false);
        const bool retain = options.get("workbench_retain_cells",false);
        if (retain && adapter->shard_retains_inventory())
            throw std::invalid_argument("Retaining live cells requires all physical material inventory to be settled into the same World first");
        // Main-thread telemetry can lag an ingress step. Check actual native
        // reservoir ownership at this serialized construction boundary.
        if (retain && adapter->workbench_) {
            for (const auto& flood : adapter->workbench_->floods)
                if (flood.water.quantity() != 0)
                    throw std::invalid_argument("Bilge all vessel compartments before preserving World through a configuration replacement");
        }
        const bool authoring_patch = options.has("workbench_authoring_patch");
        const bool checkpoint = options.has("workbench_checkpoint");
        if (checkpoint && (!workbench || retain || convert || authoring_patch || default_demo || level_payload ||
            options["workbench_checkpoint"].get_type() != Variant::DICTIONARY ||
            options.has("workbench_generated") || options.has("workbench_material_baseline")))
            throw std::invalid_argument("Pixelboats checkpoint requires its own fresh Workbench transaction");
        Dictionary authoring_patch_receipt;
        if (authoring_patch && (!workbench || !retain || convert || !adapter->workbench_ ||
            options["workbench_authoring_patch"].get_type() != Variant::DICTIONARY ||
            extent != adapter->extent_ || !rectangles.is_empty() || !water_fills.is_empty() ||
            decoded.policy->policy_hash() != adapter->world_->liquid_solver_policy().policy_hash()))
            throw std::invalid_argument("Authoring patch requires unchanged retained Workbench settings and no alternate terrain");
        // EXPLORE-001: copied GEN-007 play-plane bytes are construction-only.
        // Nothing in this input exposes a mutable World, or admits post-commit
        // chunk mutation. Edits are ordered starting-map marks, not live state.
        const bool generated = options.has("workbench_generated");
        const bool material_baseline = options.has("workbench_material_baseline");
        Dictionary generated_claim;
        Dictionary baseline_claim;
        PackedByteArray generated_cells;
        PackedByteArray baseline_cells;
        Array generated_edits;
        String generated_expected_material_sha;
        if (generated) {
            if (!workbench || retain || default_demo || level_payload != nullptr ||
                options["workbench_generated"].get_type() != Variant::DICTIONARY ||
                !rectangles.is_empty() || !water_fills.is_empty())
                throw std::invalid_argument("Generated-grid construction requires a fresh exclusive workbench");
            generated_claim = options["workbench_generated"];
            if (generated_claim.size() != 12 ||
                !generated_claim.has("schema") || !generated_claim.has("extent") ||
                !generated_claim.has("origin") || !generated_claim.has("cells") ||
                !generated_claim.has("sha256") || !generated_claim.has("recipe_sha256") ||
                !generated_claim.has("generator_fingerprint") ||
                !generated_claim.has("plane_revision") ||
                !generated_claim.has("generator_revision") ||
                !generated_claim.has("generator_seed") ||
                !generated_claim.has("receipt_hashes") || !generated_claim.has("edits") ||
                generated_claim["schema"].get_type() != Variant::INT ||
                generated_claim["extent"].get_type() != Variant::VECTOR2I ||
                generated_claim["origin"].get_type() != Variant::VECTOR2I ||
                generated_claim["cells"].get_type() != Variant::PACKED_BYTE_ARRAY ||
                generated_claim["sha256"].get_type() != Variant::STRING ||
                generated_claim["recipe_sha256"].get_type() != Variant::STRING ||
                generated_claim["generator_fingerprint"].get_type() != Variant::STRING ||
                generated_claim["plane_revision"].get_type() != Variant::STRING ||
                generated_claim["generator_revision"].get_type() != Variant::INT ||
                generated_claim["generator_seed"].get_type() != Variant::INT ||
                generated_claim["receipt_hashes"].get_type() != Variant::ARRAY ||
                generated_claim["edits"].get_type() != Variant::ARRAY ||
                static_cast<std::int64_t>(generated_claim["schema"]) != 1 ||
                static_cast<std::int64_t>(generated_claim["generator_revision"]) < 1 ||
                static_cast<std::int64_t>(generated_claim["generator_seed"]) < 0 ||
                static_cast<Vector2i>(generated_claim["extent"]) != extent)
                throw std::invalid_argument("Malformed generated-grid schema or dimensions");
            const auto origin = static_cast<Vector2i>(generated_claim["origin"]);
            const auto valid_origin = [](std::int64_t start, std::int64_t side) {
                return start >= -1'000'000 && side >= 1 &&
                    start <= 1'000'000 - side;
            };
            if (!valid_origin(origin.x, extent.x) || !valid_origin(origin.y, extent.y))
                throw std::invalid_argument("Generated-grid world region is outside bounded coordinates");
            generated_cells = generated_claim["cells"];
            generated_edits = generated_claim["edits"];
            if (generated_cells.size() != static_cast<std::int64_t>(extent.x) * extent.y ||
                generated_edits.size() > 32768)
                throw std::invalid_argument("Generated-grid length or starting edit capacity invalid");
            const auto is_hex = [](const String& value, std::int64_t length) {
                if (value.length() != length) return false;
                for (std::int64_t i = 0; i < value.length(); ++i) {
                    const auto c = value[i];
                    if (!((c >= '0' && c <= '9') || (c >= 'a' && c <= 'f'))) return false;
                }
                return true;
            };
            if (!is_hex(generated_claim["sha256"], 64) ||
                !is_hex(generated_claim["recipe_sha256"], 64) ||
                !is_hex(generated_claim["generator_fingerprint"], 16) ||
                (!String(generated_claim["plane_revision"]).is_empty() &&
                 !is_hex(generated_claim["plane_revision"], 16)))
                throw std::invalid_argument("Generated-grid source identity is malformed");
            const Array receipt_hashes = generated_claim["receipt_hashes"];
            if (receipt_hashes.size() > 1024)
                throw std::invalid_argument("Generated-grid receipt count exceeds capacity");
            for (std::int64_t i = 0; i < receipt_hashes.size(); ++i)
                if (receipt_hashes[i].get_type() != Variant::STRING ||
                    !is_hex(receipt_hashes[i], 16))
                    throw std::invalid_argument("Invalid generated-grid receipt hash");
            const String actual = prepared_liquid_detail::digest(cybersand::Sha256::of(
                {generated_cells.ptr(), static_cast<std::size_t>(generated_cells.size())}));
            if (actual != static_cast<String>(generated_claim["sha256"]))
                throw std::invalid_argument("Generated-grid SHA256 mismatch; existing World preserved");
            for (std::int64_t i = 0; i < generated_cells.size(); ++i)
                if (!cybersand::valid_material(static_cast<std::uint16_t>(generated_cells[i])))
                    throw std::invalid_argument("Generated-grid contains an invalid material ID");
        }
        if (material_baseline) {
            if (!workbench || generated || retain || default_demo || level_payload != nullptr ||
                options["workbench_material_baseline"].get_type() != Variant::DICTIONARY ||
                !rectangles.is_empty() || !water_fills.is_empty())
                throw std::invalid_argument("Material baseline requires a fresh exclusive workbench constructor");
            baseline_claim = options["workbench_material_baseline"];
            if (baseline_claim.size() != 5 ||
                baseline_claim.get("schema",Variant()).get_type() != Variant::INT ||
                baseline_claim.get("extent",Variant()).get_type() != Variant::VECTOR2I ||
                baseline_claim.get("cells",Variant()).get_type() != Variant::PACKED_BYTE_ARRAY ||
                baseline_claim.get("sha256",Variant()).get_type() != Variant::STRING ||
                baseline_claim.get("edits",Variant()).get_type() != Variant::ARRAY ||
                static_cast<std::int64_t>(baseline_claim["schema"]) != cybersand::material_baseline::kSchema ||
                static_cast<Vector2i>(baseline_claim["extent"]) != extent)
                throw std::invalid_argument("Malformed or unsupported material baseline schema or extent");
            baseline_cells = baseline_claim["cells"];
            generated_edits = baseline_claim["edits"];
            if (generated_edits.size() > 32768)
                throw std::length_error("Material baseline subsequent edit capacity exceeded");
            const auto bytes = std::span<const std::uint8_t>{baseline_cells.ptr(),
                static_cast<std::size_t>(baseline_cells.size())};
            cybersand::material_baseline::validate(bytes, extent.x, extent.y);
            const auto actual = prepared_liquid_detail::digest(cybersand::Sha256::of(bytes));
            if (actual != static_cast<String>(baseline_claim["sha256"]))
                throw std::invalid_argument("Material baseline integrity mismatch");
        }
        if (retain && (!adapter->workbench_ || adapter->extent_ != extent))
            throw std::invalid_argument("Live content requires the retained workbench extent");
        // Retaining terrain constructs a new World and retires its predecessor's
        // audition identity. Require an explicit reset before losing live laws.
        if (retain && adapter->world_->material_audition_changes_behavior())
            throw std::invalid_argument("Reset live material overrides in Materials Lab before rebuilding the retained scene");
        const PackedInt32Array region = options.get("region", PackedInt32Array());
        if (region.size() != 4 || region[0] < 0 || region[1] < 0 || region[2] < 1 || region[3] < 1 ||
            region[2] > extent.x || region[3] > extent.y ||
            region[0] > extent.x - region[2] || region[1] > extent.y - region[3])
            throw std::invalid_argument("Controlled preparation requires a finite final simulation region");
        const String intent = options.get("intent", String("controlled"));
        const String pacing = options.get("pacing", String("fixed_steps"));
        if ((intent != "controlled" && intent != "exploratory") ||
            (pacing != "fixed_steps" && pacing != "host_paced"))
            throw std::invalid_argument("Unknown prepared host intent or pacing");
        const bool window = options.get("simulation_window_enabled", true);
        if (!window && (region[0] != 0 || region[1] != 0 ||
            region[2] != extent.x || region[3] != extent.y))
            throw std::invalid_argument("Disabled simulation window requires the full finite World region");
        const bool changed_policy = retain &&
            adapter->world_->liquid_solver_policy().policy_hash() != decoded.policy->policy_hash();
        if (changed_policy && !convert)
            throw std::invalid_argument("Changing a retained workbench liquid policy requires explicit inventory conversion");
        if (convert && (!changed_policy || intent != "exploratory"))
            throw std::invalid_argument("Explicit inventory conversion requires a retained workbench and changed liquid policy");
        const String rule = options.get("normalization", String());
        if (authoring_patch && !rule.is_empty())
            throw std::invalid_argument("Authoring patch may not normalize retained native quantities");
        if (!rule.is_empty() && rule != "water-normalize-v1")
            throw std::invalid_argument("Unknown normalization rule");
        const auto seed = static_cast<std::int64_t>(options.get("seed", std::int64_t{0}));
        if (seed < 0) throw std::invalid_argument("Negative setup seed");
        const String definition_hash = options.get("definition_hash", String());
        const auto definition_bytes = definition_hash.hex_decode();
        if (level_payload == nullptr && !default_demo && !retain && (definition_hash.length() != 64 || definition_bytes.size() != 32))
            throw std::invalid_argument("Controlled preparation requires a definition SHA256 claim");
        if ((level_payload != nullptr || default_demo) && options.has("definition_hash"))
            throw std::invalid_argument("Native prepared input does not accept a caller definition hash claim");
        if (default_demo && seed != 0)
            throw std::invalid_argument("The native default demo recipe has fixed seed zero");
        auto config = std::make_unique<cybersand::WorldConfig>(adapter->world_->config());
        if (options.has("workbench_worker_threads")) {
            if (!workbench || options["workbench_worker_threads"].get_type() != Variant::INT)
                throw std::invalid_argument("Workbench worker threads require a workbench integer");
            const auto workers = static_cast<std::int64_t>(options["workbench_worker_threads"]);
            if (workers < 1 || workers > 32)
                throw std::invalid_argument("Workbench worker threads outside 1..32");
#if defined(__EMSCRIPTEN__) && !defined(__EMSCRIPTEN_PTHREADS__)
            if (workers != 1) throw std::invalid_argument("This Web runtime supports one native worker");
#endif
            config->worker_threads = static_cast<std::uint32_t>(workers);
        }
        // Explicit capacity belongs to the prepared World, never the mutable v1
        // liquid policy envelope. Invalid types and bounds refuse before staging.
        if (options.has("pressure_gas_compartment_capacity") &&
            options["pressure_gas_compartment_capacity"].get_type() != Variant::INT)
            throw std::invalid_argument("Pressure gas capacity must be a signed integer");
        const auto gas_capacity = static_cast<std::int64_t>(
            options.get("pressure_gas_compartment_capacity", std::int64_t{1024}));
        if (gas_capacity != 1024 && gas_capacity != 2048)
            throw std::invalid_argument("Unsupported pressure gas capacity (1024 or 2048)");
        const auto destination_water = decoded.policy->assignment(static_cast<std::uint16_t>(cybersand::Material::Water));
        const bool destination_pressure = destination_water &&
            destination_water->family == cybersand::LiquidSolverFamily::PressureFlowV1;
        // An explicit family conversion already retires/constructs the PF owner
        // and reports its gas/overfill inventory. A capacity-only change while
        // retaining that owner still requires a fresh World.
        const bool pressure_owner_changes = convert && changed_policy &&
            adapter->world_->pressure_flow_enabled() != destination_pressure;
        if (retain && adapter->world_->config().pressure_gas_compartment_capacity != gas_capacity &&
            !pressure_owner_changes)
            throw std::invalid_argument("Retained gas capacity change requires a fresh World");
        config->pressure_gas_compartment_capacity = static_cast<std::uint16_t>(gas_capacity);
        // PF renaissance G2: experimental approximate gas cadence (1 = exact).
        if (options.has("pressure_gas_cadence") && options["pressure_gas_cadence"].get_type() != Variant::INT)
            throw std::invalid_argument("Pressure gas cadence must be a signed integer");
        const auto gas_cadence = static_cast<std::int64_t>(options.get("pressure_gas_cadence", std::int64_t{1}));
        if (gas_cadence < 1 || gas_cadence > 16)
            throw std::invalid_argument("Pressure gas cadence outside 1..16");
        config->pressure_gas_cadence = static_cast<std::uint8_t>(gas_cadence);
        for (const char* key : {"pressure_gas_atmosphere_recheck", "pressure_gas_atmosphere_cells"})
            if (options.has(key) && options[key].get_type() != Variant::INT)
                throw std::invalid_argument(std::string(key) + " must be a signed integer");
        const auto recheck = static_cast<std::int64_t>(options.get("pressure_gas_atmosphere_recheck", std::int64_t{0}));
        if (recheck < 0 || recheck > 64) throw std::invalid_argument("Pressure gas atmosphere recheck outside 0..64");
        config->pressure_gas_atmosphere_recheck = static_cast<std::uint8_t>(recheck);
        const auto atmosphere = static_cast<std::int64_t>(options.get("pressure_gas_atmosphere_cells",
            static_cast<std::int64_t>(cybersand::PressureFlowParameters::kCompartmentVolumeLimit)));
        if (atmosphere < 256 || atmosphere > cybersand::PressureFlowParameters::kCompartmentVolumeLimit)
            throw std::invalid_argument("Pressure gas atmosphere threshold outside 256..16384");
        config->pressure_gas_atmosphere_cells = static_cast<std::uint32_t>(atmosphere);
        // PF renaissance B2: experimental bulk transport on PressureFlow heads.
        if (options.has("pressure_bulk_transport") && options["pressure_bulk_transport"].get_type() != Variant::BOOL)
            throw std::invalid_argument("pressure_bulk_transport must be boolean");
        // 010C: the historical marine spelling aliases the cumulative B2
        // construction setting. Never silently let two UI fields choose
        // different actual native laws, or overwrite the retained PF options.
        if (options.has("workbench_pressure_bulk") &&
            (!workbench || options["workbench_pressure_bulk"].get_type() != Variant::BOOL))
            throw std::invalid_argument("workbench_pressure_bulk requires Workbench and a boolean value");
        if (options.has("pressure_bulk_transport") && options.has("workbench_pressure_bulk") &&
            static_cast<bool>(options["pressure_bulk_transport"]) != static_cast<bool>(options["workbench_pressure_bulk"]))
            throw std::invalid_argument("Conflicting cumulative and marine pressure bulk settings");
        const bool pressure_bulk = options.get("pressure_bulk_transport",
            options.get("workbench_pressure_bulk", false));
        if (options.has("workbench_pressure_bulk") && pressure_bulk && !destination_pressure)
            throw std::invalid_argument("Pressure bulk transport requires PressureFlow Water");
        config->pressure_bulk_transport = destination_pressure && pressure_bulk;
        if (options.has("pressure_bulk_ballistic_pour") && options["pressure_bulk_ballistic_pour"].get_type() != Variant::INT)
            throw std::invalid_argument("pressure_bulk_ballistic_pour must be an integer");
        const auto pour = static_cast<std::int64_t>(options.get("pressure_bulk_ballistic_pour", 0));
        if (pour < 0 || pour > 32) throw std::invalid_argument("pressure_bulk_ballistic_pour outside 0..32");
        config->pressure_bulk_ballistic_pour = config->pressure_bulk_transport ? static_cast<std::uint8_t>(pour) : 0U;
        if (options.has("pressure_bulk_inertia") && options["pressure_bulk_inertia"].get_type() != Variant::BOOL)
            throw std::invalid_argument("pressure_bulk_inertia must be boolean");
        config->pressure_bulk_inertia = config->pressure_bulk_transport &&
            static_cast<bool>(options.get("pressure_bulk_inertia", false));
        config->workbench_parallel_pressure_heads = workbench;
        if (options.has("workbench_pressure_large_repair") &&
            (!workbench || options["workbench_pressure_large_repair"].get_type() != Variant::BOOL))
            throw std::invalid_argument("Large pressure repair requires the workbench and a boolean value");
        const bool large_pressure_repair = options.get("workbench_pressure_large_repair", false);
        if (large_pressure_repair && !destination_pressure)
            throw std::invalid_argument("Large pressure repair requires PressureFlow Water");
        if (options.has("workbench_pressure_voyages") &&
            (!workbench || options["workbench_pressure_voyages"].get_type()!=Variant::BOOL))
            throw std::invalid_argument("Pressure voyages require Workbench and a boolean admission");
        const bool pressure_voyages=options.get("workbench_pressure_voyages",false);
        if (pressure_voyages && (!destination_pressure || gas_capacity!=1024))
            throw std::invalid_argument("Pressure voyages require the explicit C1024 PressureFlow Water law");
        // Explicit maritime execution admission, not a new global solver default.
        // The derived cache identity records the budget; physical state is unchanged.
        config->pressure_optimization.head_repair_cell_budget = large_pressure_repair
            ? std::uint64_t{1} << 28U
            : cybersand::PressureOptimizationConfig{}.head_repair_cell_budget;
        // Bound the finite reservation, halo, eligible chunks and active task list.
        // Ordinary controlled/demo replacements keep their established limits.
        if (options.has("workbench_fine_cores") && (!workbench || options["workbench_fine_cores"].get_type() != Variant::BOOL))
            throw std::invalid_argument("Fine scheduling cores require the workbench and a boolean value");
        if (workbench) {
            const auto halo_columns = (extent.x + config->chunk_size - 1) / config->chunk_size + 2;
            const auto halo_rows = (extent.y + config->chunk_size - 1) / config->chunk_size + 2;
            config->maximum_chunk_count = std::max<std::size_t>(128, halo_columns * halo_rows);
            config->active_chunk_capacity = config->maximum_chunk_count;
            // Workbench performance option: 32-cell scheduling cores split the
            // phased scan's critical path (the slowest core of each phase).
            // A different, equally deterministic update geometry; never exact
            // to the 64-cell default. Capacity covers every halo core.
            if (static_cast<bool>(options.get("workbench_fine_cores", false))) {
                constexpr std::int32_t kFineCore = 32;
                if (config->chunk_size % kFineCore != 0 || kFineCore % config->activity_block_size != 0 ||
                    config->maximum_rule_radius > kFineCore / 2)
                    throw std::invalid_argument("Fine scheduling cores do not fit this chunk geometry");
                config->scheduling_core_size = kFineCore;
            } else {
                // Never inherit a previous build's fine geometry.
                config->scheduling_core_size = cybersand::WorldConfig{}.scheduling_core_size;
            }
            // Every admitted scheduling core may be physically active. The
            // principal finite canvas exceeds the historical 1024-job pool.
            const auto per_chunk=static_cast<std::size_t>(config->chunk_size/config->scheduling_core_size);
            // The constructor's explicit sub-default diagnostic capacity
            // must survive preparation so genuine native failure/recovery
            // witnesses remain meaningful. Only ordinary capacity grows.
            if (config->active_core_capacity >= 1024)
                config->active_core_capacity=std::max(config->active_core_capacity,
                    static_cast<std::size_t>(halo_columns)*halo_rows*per_chunk*per_chunk);
        } else if (adapter->workbench_) {
            config->maximum_chunk_count = 128;
            config->active_chunk_capacity = 128;
        }
        if (!default_demo) {
            config->transport_policy = cybersand::TransportPolicy::unpack(
                {profile.ptr(), static_cast<std::size_t>(profile.size())});
            config->water_experiment_policy = cybersand::WaterExperimentPolicy(
                static_cast<std::uint8_t>(policy[1]), static_cast<std::uint8_t>(policy[2]));
        }
        config->liquid_solver_policy = *decoded.policy;
        const auto radius = static_cast<std::int64_t>(options.get("maximum_rule_radius",
            std::int64_t{CyberNativeCellWorld::kProtectedCurrentRuleRadius}));
        if (radius != CyberNativeCellWorld::kProtectedCurrentRuleRadius && radius != cybersand::InertialParameters::kExecutionRadius)
            throw std::invalid_argument("Prepared application geometry requires explicit rule radius two or three");
        config->maximum_rule_radius = static_cast<std::int32_t>(radius);
        config->interaction_policy = {};
        config->physics_diagnostics = {};
        config->physics_diagnostics.enabled = true;
        // WCX/BW-001 experimental construction options: workbench only, explicit,
        // never inherited from the replaced World. Absent keeps every default.
        config->ballistic_water = {};
        config->inertial_signed_vertical = false;
        config->wave_flow = {};
        for (const char* key : {"workbench_ballistic", "workbench_inertial_signed", "workbench_face_release",
                                "workbench_wave_flow", "workbench_pressure_bulk"}) {
            if (!options.has(key)) continue;
            if (!workbench || options[key].get_type() != Variant::BOOL)
                throw std::invalid_argument("Experimental Water options require the workbench and a boolean value");
        }
        config->ballistic_water.enabled = options.get("workbench_ballistic", false);
        config->inertial_signed_vertical = options.get("workbench_inertial_signed", false);
        config->ballistic_water.face_release = config->ballistic_water.enabled &&
            static_cast<bool>(options.get("workbench_face_release", false));
        // Opt-in PF bulk inertia: a torrent off an open face needs room for
        // its Ballistic Water. At the default 4096 the pool saturates and the
        // refused launches fall as grid strands that stack into spikes where
        // the torrent lands.
        if (config->pressure_bulk_inertia && config->ballistic_water.enabled)
            config->ballistic_water.capacity = std::max<std::uint32_t>(config->ballistic_water.capacity, 32'768U);
        config->wave_flow.enabled = options.get("workbench_wave_flow", false);
        if (pressure_voyages && (config->wave_flow.enabled || !config->ballistic_water.enabled))
            throw std::invalid_argument("Pressure voyages require their own PF law and ballistic custody format");
        if (config->wave_flow.enabled && config->transport_policy.configured) {
            if (!prepared_liquid_detail::is_workbench_baseline_transport(config->transport_policy))
                throw std::invalid_argument("Workbench Wave Flow requires the exact Baseline transport profile; custom transport is not supported");
            config->transport_policy = {};
        }
        if (options.has("workbench_wave_substeps")) {
            if (!workbench || !config->wave_flow.enabled ||
                options["workbench_wave_substeps"].get_type() != Variant::INT)
                throw std::invalid_argument("Wave Flow substeps require an enabled workbench Wave Flow and an integer");
            const auto value = static_cast<std::int64_t>(options["workbench_wave_substeps"]);
            if (value < 1 || value > cybersand::WaveFlowParameters::kMaximumSubsteps)
                throw std::invalid_argument("Wave Flow substeps outside 1..8");
            config->wave_flow.substeps = static_cast<std::uint8_t>(value);
        }
        struct WaveKnob {
            const char* key;
            std::int32_t cybersand::WaveFlowConfig::*member;
        };
        for (const WaveKnob knob : {
                WaveKnob{"workbench_wave_active_rows", &cybersand::WaveFlowConfig::active_rows},
                WaveKnob{"workbench_wave_gain", &cybersand::WaveFlowConfig::gain},
                WaveKnob{"workbench_wave_deep_gain", &cybersand::WaveFlowConfig::deep_gain},
                WaveKnob{"workbench_wave_floor_gain", &cybersand::WaveFlowConfig::floor_gain},
                WaveKnob{"workbench_wave_flux_smoothing", &cybersand::WaveFlowConfig::flux_smoothing},
                WaveKnob{"workbench_wave_gain_confined", &cybersand::WaveFlowConfig::gain_confined},
                WaveKnob{"workbench_wave_stiffness", &cybersand::WaveFlowConfig::stiffness},
                WaveKnob{"workbench_wave_damp_shift", &cybersand::WaveFlowConfig::damp_shift},
                WaveKnob{"workbench_wave_coast", &cybersand::WaveFlowConfig::coast},
                WaveKnob{"workbench_wave_level_shift", &cybersand::WaveFlowConfig::level_shift},
                WaveKnob{"workbench_wave_sleep_after", &cybersand::WaveFlowConfig::sleep_after},
                WaveKnob{"workbench_wave_wake_peak", &cybersand::WaveFlowConfig::wake_peak},
                WaveKnob{"workbench_wave_rest_head", &cybersand::WaveFlowConfig::rest_head},
                WaveKnob{"workbench_wave_stick", &cybersand::WaveFlowConfig::stick},
                WaveKnob{"workbench_wave_calm", &cybersand::WaveFlowConfig::calm},
                WaveKnob{"workbench_wave_calm_damp_shift", &cybersand::WaveFlowConfig::calm_damp_shift},
                WaveKnob{"workbench_wave_maximum_mass", &cybersand::WaveFlowConfig::maximum_mass},
                WaveKnob{"workbench_wave_empty_pour_shift", &cybersand::WaveFlowConfig::empty_pour_shift},
                WaveKnob{"workbench_wave_flow_share_shift", &cybersand::WaveFlowConfig::flow_share_shift},
                WaveKnob{"workbench_wave_adhesion_shift", &cybersand::WaveFlowConfig::adhesion_shift},
                WaveKnob{"workbench_wave_body_push", &cybersand::WaveFlowConfig::body_push},
                WaveKnob{"workbench_wave_body_push_by_mass", &cybersand::WaveFlowConfig::body_push_by_mass}}) {
            if (!options.has(knob.key)) continue;
            if (!workbench || !config->wave_flow.enabled || options[knob.key].get_type() != Variant::INT)
                throw std::invalid_argument("Wave Flow tuning requires an enabled workbench Wave Flow and integer values");
            const auto value = static_cast<std::int64_t>(options[knob.key]);
            if (value < std::numeric_limits<std::int32_t>::min() ||
                value > std::numeric_limits<std::int32_t>::max())
                throw std::invalid_argument("Wave Flow tuning does not fit the native integer range");
            config->wave_flow.*(knob.member) = static_cast<std::int32_t>(value);
        }
        // WAVE-WATERWALL-001 exposed-face spill: Wave-only, explicit, never
        // inherited. Generic Ballistic Water (splashes, sprays, nozzles, body
        // launches) runs under Wave with or without spill. "parcels" asks for
        // spill's hybrid release, which throws exposed faces through the same
        // parcel pool, so it turns Ballistic Water on. Without it a spill World's
        // release budget is zero: parcels fly, but faces spill through the grid.
        for (const char* key : {"workbench_wave_spill", "workbench_wave_spill_parcels", "workbench_wave_spill_full_face"}) {
            if (!options.has(key)) continue;
            if (!workbench || !config->wave_flow.enabled || options[key].get_type() != Variant::BOOL)
                throw std::invalid_argument("Wave spill options require an enabled workbench Wave Flow and a boolean value");
        }
        config->wave_flow.spill.enabled = options.get("workbench_wave_spill", false);
        const bool full_face = options.get("workbench_wave_spill_full_face", false);
        if (full_face && !config->wave_flow.spill.enabled)
            throw std::invalid_argument("Full-face release requires Waterwall spill");
        config->wave_flow.spill.full_face = full_face ? 1 : 0;
        const bool spill_parcels = options.get("workbench_wave_spill_parcels", false);
        if (spill_parcels && !config->wave_flow.spill.enabled)
            throw std::invalid_argument("Wave spill ballistic release requires Waterwall spill");
        if (config->wave_flow.spill.enabled && config->ballistic_water.face_release)
            throw std::invalid_argument("Face release cannot run beside Waterwall spill; spill owns exposed Water faces");
        if (spill_parcels) config->ballistic_water.enabled = true;
        struct SpillKnob {
            const char* key;
            std::int32_t cybersand::WaveSpillConfig::*member;
        };
        for (const SpillKnob knob : {
                SpillKnob{"workbench_wave_spill_fall", &cybersand::WaveSpillConfig::fall},
                SpillKnob{"workbench_wave_spill_share_shift", &cybersand::WaveSpillConfig::share_shift},
                SpillKnob{"workbench_wave_spill_draw", &cybersand::WaveSpillConfig::draw},
                SpillKnob{"workbench_wave_spill_deep_draw", &cybersand::WaveSpillConfig::deep_draw},
                SpillKnob{"workbench_wave_spill_draw_head", &cybersand::WaveSpillConfig::draw_head},
                SpillKnob{"workbench_wave_spill_stream", &cybersand::WaveSpillConfig::stream},
                SpillKnob{"workbench_wave_spill_launch_min", &cybersand::WaveSpillConfig::launch_min},
                SpillKnob{"workbench_wave_spill_launch_budget", &cybersand::WaveSpillConfig::launch_budget},
                SpillKnob{"workbench_wave_spill_launch_speed", &cybersand::WaveSpillConfig::launch_speed},
                SpillKnob{"workbench_wave_spill_stream_share", &cybersand::WaveSpillConfig::stream_share},
                SpillKnob{"workbench_wave_spill_blobs", &cybersand::WaveSpillConfig::catch_falling},
                SpillKnob{"workbench_wave_spill_sheet_rate", &cybersand::WaveSpillConfig::sheet_rate},
                SpillKnob{"workbench_wave_spill_coyote_ticks", &cybersand::WaveSpillConfig::coyote_ticks},
                SpillKnob{"workbench_wave_spill_stream_draw", &cybersand::WaveSpillConfig::stream_draw}}) {
            if (!options.has(knob.key)) continue;
            if (!workbench || !config->wave_flow.spill.enabled || options[knob.key].get_type() != Variant::INT)
                throw std::invalid_argument("Wave spill tuning requires an enabled Waterwall spill and integer values");
            const auto value = static_cast<std::int64_t>(options[knob.key]);
            if (value < std::numeric_limits<std::int32_t>::min() ||
                value > std::numeric_limits<std::int32_t>::max())
                throw std::invalid_argument("Wave spill tuning does not fit the native integer range");
            config->wave_flow.spill.*(knob.member) = static_cast<std::int32_t>(value);
        }
        if (config->wave_flow.spill.enabled && !spill_parcels) config->wave_flow.spill.launch_budget = 0;
        apply_wave_hybrid_options(options, workbench, config);
        // Explicit high-rate spill only: independently reproduce the #922 bounded pool rule.
        if (config->wave_flow.spill.enabled && spill_parcels && config->wave_flow.spill.launch_budget > 256)
            config->ballistic_water.capacity = std::max<std::uint32_t>(config->ballistic_water.capacity, 32'768U);
        // WCX-FR workbench tuning: explicit integers inside the native admission
        // bounds; absent keys keep the ballistic_water_v1 defaults.
        struct FaceKnob { const char* key; std::int64_t low, high; };
        for (const FaceKnob knob : {FaceKnob{"workbench_face_budget", 1, 1024}, FaceKnob{"workbench_face_speed", 0, 512},
                                    FaceKnob{"workbench_face_period", 1, 64}, FaceKnob{"workbench_face_min_height", 2, 64}}) {
            if (!options.has(knob.key)) continue;
            if (!workbench || !config->ballistic_water.face_release || options[knob.key].get_type() != Variant::INT)
                throw std::invalid_argument("Face release tuning requires the workbench, face release and an integer value");
            const std::int64_t value = options[knob.key];
            if (value < knob.low || value > knob.high)
                throw std::invalid_argument("Face release tuning outside its native bounds");
            auto& c = config->ballistic_water;
            const std::string_view key = knob.key;
            if (key == "workbench_face_budget") c.face_budget = static_cast<std::uint32_t>(value);
            else if (key == "workbench_face_speed") c.face_speed = static_cast<std::int32_t>(value);
            else if (key == "workbench_face_period") c.face_period = static_cast<std::uint32_t>(value);
            else c.face_min_height = static_cast<std::int32_t>(value);
        }

        if (authoring_patch) {
            const auto retained_region = adapter->world_->simulation_region();
            if (adapter->world_->has_simulation_regions() || !retained_region || retained_region->x != region[0] || retained_region->y != region[1] ||
                retained_region->width != region[2] || retained_region->height != region[3])
                throw std::invalid_argument("Authoring patch may not change the retained simulation region");
        }
        if (authoring_patch &&
            (!prepared_liquid_detail::workbench_same_authoring_physics(adapter->world_->config(), *config) ||
             response != adapter->workbench_->response || window != adapter->simulation_window_enabled_ ||
             static_cast<bool>(options.get("cadence_lod_enabled", false)) != adapter->cadence_lod_enabled_ ||
             static_cast<bool>(options.get("liquid_surface_adhesion_enabled", true)) != adapter->liquid_surface_adhesion_enabled_))
            throw std::invalid_argument("Authoring patch may not change the retained physical configuration");

        clock.lap("validation_duration_usec");
        cybersand::normalization::FinalSetupInput input;
        struct Look { std::int32_t x, y; std::uint8_t look; };
        std::vector<Look> looks;
        if (checkpoint) {
            // A bounded empty bootstrap supplies the established setup/receipt
            // contract. Authoritative cells are decoded privately from CYPS;
            // avoid building and scanning a discarded dense authored map.
            input.mass_bits = config->water_experiment_policy.mass_bits();
            input.ambient_temperature = config->ambient_temperature;
            input.setup.kind = cybersand::setup::SetupKind::NativeCellFixture;
            input.setup.definition_schema = 1;
            input.setup.coverage = cybersand::setup::SetupCoverage::NativePayloadOnly;
            input.setup.gaps = cybersand::setup::kKnownSetupGaps;
            input.setup.seed = static_cast<std::uint64_t>(seed);
            input.setup.domain = {0,0,static_cast<std::uint32_t>(extent.x),static_cast<std::uint32_t>(extent.y)};
        } else if (default_demo) {
            // Resolve the same ordered native recipe before normalization. The
            // finite dense material map is construction-only; no tick allocates it.
            std::vector<cybersand::Material> materials(
                std::size_t{cybersand::demo::kWidth} * cybersand::demo::kHeight, cybersand::Material::Empty);
            cybersand::demo::visit_default_demo_recipe([&](std::int32_t x, std::int32_t y, cybersand::Material material) {
                materials[static_cast<std::size_t>(y) * cybersand::demo::kWidth + x] = material;
            });
            input.mass_bits = config->water_experiment_policy.mass_bits();
            input.ambient_temperature = config->ambient_temperature;
            input.setup.kind = cybersand::setup::SetupKind::NativeCellFixture;
            input.setup.definition_schema = 1;
            const auto recipe = cybersand::demo::kDefaultRecipeIdentity;
            input.setup.definition_digest = cybersand::Sha256::of({
                reinterpret_cast<const std::uint8_t*>(recipe.data()), recipe.size()});
            input.setup.seed = 0;
            input.setup.domain = {0, 0, cybersand::demo::kWidth, cybersand::demo::kHeight};
            input.setup.coverage = cybersand::setup::SetupCoverage::NativePayloadOnly;
            input.setup.gaps = cybersand::setup::kKnownSetupGaps;
            for (std::int32_t y = 0; y < cybersand::demo::kHeight; ++y) {
                for (std::int32_t x = 0; x < cybersand::demo::kWidth; ++x) {
                    const auto material = materials[static_cast<std::size_t>(y) * cybersand::demo::kWidth + x];
                    if (material == cybersand::Material::Empty) continue;
                    const auto& initial = cybersand::MaterialRules::descriptor(material);
                    const auto a = material == cybersand::Material::Water
                        ? config->water_experiment_policy.maximum() : initial.initial_state_a;
                    input.cells.push_back({x, y, material, a, initial.initial_state_b, config->ambient_temperature});
                }
            }
        } else if (level_payload != nullptr) {
            input = prepared_liquid_detail::level_setup(
                {level_payload->ptr(), static_cast<std::size_t>(level_payload->size())}, *config,
                static_cast<std::uint64_t>(seed));
        } else if (retain) {
            // A live edit reconstructs the actual paused cells. It does not
            // compile a dense starting recipe only to discard its contents.
            input.mass_bits=config->water_experiment_policy.mass_bits();
            input.ambient_temperature=config->ambient_temperature;
            input.setup.domain={0,0,static_cast<std::uint32_t>(extent.x),static_cast<std::uint32_t>(extent.y)};
            input.setup.seed=static_cast<std::uint64_t>(seed);
            prepared_liquid_detail::workbench_copy_retained_cells(*adapter->world_,input);
            std::vector<std::uint8_t> kept(static_cast<std::size_t>(extent.x) * extent.y);
            adapter->world_->copy_finishes({0, 0, extent.x, extent.y}, kept);
            for (std::int32_t y = 0; y < extent.y; ++y) for (std::int32_t x = 0; x < extent.x; ++x)
                if (const auto look = kept[static_cast<std::size_t>(y) * extent.x + x]; look != 0U)
                    looks.push_back({x, y, look});
            if (authoring_patch)
                authoring_patch_receipt = prepared_liquid_detail::workbench_stage_authoring_patch(
                    *adapter->world_, input, options["workbench_authoring_patch"], extent,
                    adapter->liquid_policy_session_generation_, adapter->revision_);
        } else {
            // Resolve rectangle and nonzero-fill overwrite order once, before the
            // native normalization law sees any tuple. The dense four-lane staging
            // map exists only during construction, never in tick execution.
            struct Tuple { cybersand::Material material = cybersand::Material::Empty;
                std::uint16_t a = 0; std::uint8_t b = 0; std::uint8_t look = 0; };
            std::vector<Tuple> map(static_cast<std::size_t>(extent.x) * extent.y);
            if (generated || material_baseline) {
                const auto baseline_bytes = std::span<const std::uint8_t>{baseline_cells.ptr(),
                    static_cast<std::size_t>(baseline_cells.size())};
                for (std::int32_t y = 0; y < extent.y; ++y) for (std::int32_t x = 0; x < extent.x; ++x) {
                    const auto index = static_cast<std::size_t>(y) * extent.x + x;
                    const auto id = material_baseline ? cybersand::material_baseline::decode(baseline_bytes, index)
                        : static_cast<std::uint16_t>(generated_cells[static_cast<std::int64_t>(index)]);
                    const auto material = static_cast<cybersand::Material>(id & 255U);
                    const auto& initial = cybersand::MaterialRules::descriptor(material);
                    map[static_cast<std::size_t>(y) * extent.x + x] = {
                        material, material == cybersand::Material::Water
                            ? config->water_experiment_policy.maximum() : initial.initial_state_a,
                        initial.initial_state_b, static_cast<std::uint8_t>(id >> 8U)};
                }
            }
            if ((!workbench && rectangles.is_empty()) || rectangles.size() % 5 ||
                rectangles.size() / 5 > (workbench ? std::int64_t{32768} :
                    static_cast<std::int64_t>(cybersand::demo::kMaximumRectangles)))
                throw std::invalid_argument("Invalid demo rectangle count");
            std::uint64_t area = 0;
            const auto check_rect = [&](std::int32_t x, std::int32_t y, std::int32_t w, std::int32_t h) {
                if (x < 0 || y < 0 || w < 1 || h < 1 || w > extent.x || h > extent.y ||
                    x > extent.x - w || y > extent.y - h)
                    throw std::invalid_argument("Invalid construction rectangle");
            };
            for (std::int64_t i = 0; i < rectangles.size(); i += 5) {
                const auto x = rectangles[i], y = rectangles[i+1], w = rectangles[i+2], h = rectangles[i+3], id = rectangles[i+4];
                check_rect(x, y, w, h);
                if (!cybersand::material_finish::valid_value(id)) throw std::invalid_argument("Invalid material ID or look");
                area += static_cast<std::uint64_t>(w) * h;
                if (area > 8ULL * extent.x * extent.y)
                    throw std::invalid_argument("Demo construction budget exceeded");
                const auto material = static_cast<cybersand::Material>(id & 255);
                const auto& initial = cybersand::MaterialRules::descriptor(material);
                const auto a = material == cybersand::Material::Water ? config->water_experiment_policy.maximum() : initial.initial_state_a;
                for (auto dy = y; dy < y+h; ++dy) for (auto dx = x; dx < x+w; ++dx)
                    map[static_cast<std::size_t>(dy) * extent.x + dx] = {material, a, initial.initial_state_b, static_cast<std::uint8_t>(id >> 8)};
            }
            if (water_fills.size() % 6 || water_fills.size() / 6 > static_cast<std::int64_t>(cybersand::demo::kMaximumRectangles))
                throw std::invalid_argument("Invalid Water fill count");
            area = 0;
            for (std::int64_t i = 0; i < water_fills.size(); i += 6) {
                const auto x = water_fills[i], y = water_fills[i+1], w = water_fills[i+2], h = water_fills[i+3];
                check_rect(x, y, w, h);
                if (water_fills[i+4] < 0 || water_fills[i+4] > 255 || water_fills[i+5] < 0 || water_fills[i+5] > 12)
                    throw std::invalid_argument("Invalid Water fill value");
                area += static_cast<std::uint64_t>(w) * h;
                if (area > static_cast<std::uint64_t>(extent.x) * extent.y)
                    throw std::invalid_argument("Water fill budget exceeded");
                const auto mass = static_cast<std::uint16_t>((2U * water_fills[i+4] * config->water_experiment_policy.maximum() + 255U) / 510U);
                const auto coherence = static_cast<std::uint8_t>((2U * water_fills[i+5] * config->water_experiment_policy.coherence_ticks() + 12U) / 24U);
                if (mass == 0) continue; // Registered zero source is a no-op.
                for (auto dy = y; dy < y+h; ++dy) for (auto dx = x; dx < x+w; ++dx)
                    map[static_cast<std::size_t>(dy) * extent.x + dx] = {cybersand::Material::Water, mass, coherence};
            }
            if (generated || material_baseline) {
                // Bound total generated-start replay work independently of
                // rectangle count and file size. These are construction writes,
                // not arbitrary tick-time native World ownership.
                const auto generated_limit = std::min<std::uint64_t>(
                    64ULL * static_cast<std::uint64_t>(extent.x) * extent.y, 32'000'000ULL);
                std::uint64_t generated_work = 0;
                const auto reserve_generated_work = [&](std::uint64_t cells) {
                    if (cells > generated_limit - generated_work)
                        throw std::invalid_argument("Generated-grid edit replay budget exceeded");
                    generated_work += cells;
                };
                // The same integer-disc geometry as starting paint, with
                // ordered overwrite and Erase (material zero) preserved.
                for (std::int64_t i = 0; i < generated_edits.size(); ++i) {
                    if (generated_edits[i].get_type() != Variant::ARRAY)
                        throw std::invalid_argument("Generated-grid edit must be an array");
                    const Array stamp = generated_edits[i];
                    if (stamp.size() != 4 && stamp.size() != 5)
                        throw std::invalid_argument("Generated-grid edit has invalid arity");
                    std::int64_t v[5]{};
                    for (std::int64_t j = 0; j < stamp.size(); ++j) {
                        if (stamp[j].get_type() != Variant::INT)
                            throw std::invalid_argument("Generated-grid edit requires integer values");
                        v[j] = static_cast<std::int64_t>(stamp[j]);
                    }
                    const auto paint_value = v[stamp.size()-1];
                    if (!cybersand::material_finish::valid_value(paint_value) ||
                        v[0] < 0 || v[1] < 0 || v[0] >= extent.x || v[1] >= extent.y)
                        throw std::invalid_argument("Invalid generated-grid edit coordinates/material");
                    const auto material = static_cast<cybersand::Material>(paint_value & 255);
                    const auto& initial = cybersand::MaterialRules::descriptor(material);
                    const Tuple cell{material, material == cybersand::Material::Water
                        ? config->water_experiment_policy.maximum() : initial.initial_state_a,
                        initial.initial_state_b, static_cast<std::uint8_t>(paint_value >> 8)};
                    if (stamp.size() == 5) {
                        if (v[2] < 1 || v[3] < 1 || v[2] > extent.x - v[0] ||
                            v[3] > extent.y - v[1])
                            throw std::invalid_argument("Generated-grid box edit outside extent");
                        reserve_generated_work(static_cast<std::uint64_t>(v[2]) * v[3]);
                        for (auto y = v[1]; y < v[1]+v[3]; ++y)
                            for (auto x = v[0]; x < v[0]+v[2]; ++x)
                                map[static_cast<std::size_t>(y)*extent.x + x] = cell;
                    } else {
                        const auto radius = v[2];
                        if (radius < 2 || radius > 24)
                            throw std::invalid_argument("Invalid generated-grid brush radius");
                        const auto left = std::max<std::int64_t>(0,v[0]-radius);
                        const auto top = std::max<std::int64_t>(0,v[1]-radius);
                        const auto right = std::min<std::int64_t>(extent.x,v[0]+radius+1);
                        const auto bottom = std::min<std::int64_t>(extent.y,v[1]+radius+1);
                        reserve_generated_work(static_cast<std::uint64_t>(right-left) * (bottom-top));
                        for (auto dy = std::max<std::int64_t>(-radius,-v[1]);
                             dy <= std::min<std::int64_t>(radius, extent.y-1-v[1]); ++dy) {
                            const auto half = static_cast<std::int64_t>(
                                std::floor(std::sqrt(static_cast<double>(radius*radius-dy*dy))));
                            for (auto x = std::max<std::int64_t>(0,v[0]-half);
                                 x < std::min<std::int64_t>(extent.x,v[0]+half+1); ++x)
                                map[static_cast<std::size_t>(v[1]+dy)*extent.x + x] = cell;
                        }
                    }
                }
                const std::size_t stride = material_baseline ? 2U : 1U;
                std::vector<std::uint8_t> expected(map.size() * stride, 0);
                for (std::size_t i = 0; i < map.size(); ++i)
                {
                    expected[i * stride] = static_cast<std::uint8_t>(map[i].material);
                    if (stride == 2U) expected[i * stride + 1U] = map[i].look;
                }
                generated_expected_material_sha = prepared_liquid_detail::digest(cybersand::Sha256::of(
                    {expected.data(), expected.size()}));
            }
            input.mass_bits = config->water_experiment_policy.mass_bits();
            input.ambient_temperature = config->ambient_temperature;
            input.setup.kind = cybersand::setup::SetupKind::MicroScenario;
            input.setup.definition_schema = 2;
            input.setup.definition_digest.emplace();
            // Retain the existing host-validated Workbench definition identity.
            // Generator recipe and exact copied play-plane identities remain
            // additional, independent receipt fields (not a false host digest).
            std::copy(definition_bytes.ptr(), definition_bytes.ptr()+32, input.setup.definition_digest->begin());
            input.setup.seed = static_cast<std::uint64_t>(seed);
            input.setup.domain = {0, 0, static_cast<std::uint32_t>(extent.x), static_cast<std::uint32_t>(extent.y)};
            // Binding a host digest does not establish a native definition compiler.
            input.setup.coverage = cybersand::setup::SetupCoverage::RegisteredDefinitionAndPayload;
            input.setup.gaps = cybersand::setup::kKnownSetupGaps;
            if (workbench) {
                // One construction-time count avoids geometric reallocation
                // of the large finite canvas's temporary prepared tuples.
                input.cells.reserve(static_cast<std::size_t>(std::count_if(map.begin(),map.end(),
                    [](const Tuple& cell) { return cell.material != cybersand::Material::Empty; })));
            }
            for (std::int32_t y = 0; y < extent.y; ++y) for (std::int32_t x = 0; x < extent.x; ++x) {
                const auto& cell = map[static_cast<std::size_t>(y) * extent.x+x];
                if (cell.material != cybersand::Material::Empty)
                    input.cells.push_back({x, y, cell.material, cell.a, cell.b, config->ambient_temperature});
                if (cell.look != 0U) looks.push_back({x, y, cell.look});
            }
        }
        clock.lap("input_duration_usec");
        cybersand::normalization::PreparationLimits limits;
        if (workbench) {
            limits.maximum_side = static_cast<std::uint32_t>(std::max(extent.x,extent.y));
            limits.maximum_cells = static_cast<std::size_t>(extent.x) * extent.y;
        }
        const auto water_assignment = config->liquid_solver_policy.assignment(static_cast<std::uint16_t>(cybersand::Material::Water));
        const bool whole_water = water_assignment &&
            (water_assignment->family == cybersand::LiquidSolverFamily::CellularYieldV1 ||
             water_assignment->family == cybersand::LiquidSolverFamily::InertialCellularV1);
        const bool normalize_water = !rule.is_empty() || (convert && whole_water);
        // Wave's conserved stored mass can legitimately exceed the nominal
        // 255-unit cell after real ticks. Retuning a Wave owner preserves that
        // uint16 payload exactly. Other laws have no corresponding carrier;
        // refuse a retained conversion before normalization could truncate it.
        if (retain && adapter->world_->wave_flow_enabled() && !config->wave_flow.enabled) {
            const auto nominal_mass = config->water_experiment_policy.maximum();
            for (const auto& cell : input.cells)
                if (cell.material == cybersand::Material::Water && cell.state_a > nominal_mass)
                    throw std::invalid_argument(
                        "Retained Wave Water overfill exceeds the target law's cell capacity; load a comparison scene with the requested solver");
        }
        cybersand::PreparationTiming builder_timing;
        auto result = std::make_unique<cybersand::PreparedWorldBuilder::Result>(cybersand::PreparedWorldBuilder::prepare(
            *config, input, normalize_water ? cybersand::normalization::NormalizationOptIn::WaterNormalizeV1 :
                cybersand::normalization::NormalizationOptIn::None, limits, &builder_timing));
        clock.lap("builder_duration_usec");
        clock.put("builder_setup_duration_usec", builder_timing.setup_us);
        clock.put("builder_install_duration_usec", builder_timing.install_us);
        clock.put("builder_capture_duration_usec", builder_timing.capture_us);
        clock.put("builder_ledger_duration_usec", builder_timing.ledger_us);
        clock.put("input_cell_count", static_cast<std::int64_t>(input.cells.size()));
        if (const auto* refused = std::get_if<cybersand::ConstructionRefusal>(result.get())) {
            record_refusal(*refused);
            return 0;
        }
        auto& prepared = std::get<cybersand::PreparedWorld>(*result);
        if (adapter->liquid_policy_session_generation_ == static_cast<std::uint64_t>(INT64_MAX))
            throw std::length_error("Construction generation space exhausted");
        auto pending = std::make_unique<CyberNativeCellWorld::PendingLiquidWorld>();
        pending->retains_cells = retain;
        pending->world = prepared.take_world();
        pending->reset_demo_coupling = default_demo;
        pending->extent = extent;
        if (!checkpoint) pending->world->configure_transient_obstacles({0, 0, extent.x, extent.y}, workbench);
        // Looks are placed after the World exists; each is refused unless its base is there.
        for (const auto& look : looks) (void)pending->world->set_finish(look.x, look.y, look.look);
        if (generated || material_baseline) {
            // Authoritative material-ID equality is not render-copy equality:
            // copy_material_cells() intentionally dithers fractional Water and
            // overlays in-flight ballistic parcels. Only stored_material()
            // reflects the constructed World that native physics will tick.
            // This is one bounded native construction-time scan, never a
            // per-cell GDScript call or a tick-path traversal.
            const std::size_t stride = material_baseline ? 2U : 1U;
            std::vector<std::uint8_t> readback(static_cast<std::size_t>(extent.x) * extent.y * stride);
            if (material_baseline) {
                cybersand::material_baseline::copy(*pending->world, readback, extent.x, extent.y);
            } else {
                for (std::int32_t y = 0; y < extent.y; ++y) {
                    for (std::int32_t x = 0; x < extent.x; ++x)
                        readback[static_cast<std::size_t>(y) * extent.x + x] =
                            static_cast<std::uint8_t>(pending->world->stored_material(x, y));
                }
            }
            const auto installed_digest = prepared_liquid_detail::digest(cybersand::Sha256::of(
                {readback.data(), readback.size()}));
            if (installed_digest != generated_expected_material_sha)
                throw std::invalid_argument("Generated-grid authoritative prepared-World material readback differs from accepted input");
        }
        if (workbench) {
            if (options.get("workbench_sample",Variant()).get_type() != Variant::DICTIONARY)
                throw std::invalid_argument("Missing workbench initial body sample");
            const Dictionary packet = options["workbench_sample"];
            if (packet.get("states",Variant()).get_type()!=Variant::PACKED_FLOAT64_ARRAY ||
                packet.get("geometry",Variant()).get_type()!=Variant::PACKED_FLOAT64_ARRAY ||
                packet.get("bodies",Variant()).get_type()!=Variant::ARRAY ||
                packet.get("session",Variant()).get_type()!=Variant::INT ||
                packet.get("epoch",Variant()).get_type()!=Variant::INT)
                throw std::invalid_argument("Workbench sample requires complete typed values");
            pending->workbench = std::make_unique<CyberNativeCellWorld::Workbench>();
            pending->workbench->response = response;
            pending->workbench->pressure_voyages = pressure_voyages;
            auto& initial = pending->workbench->pending;
            if (!CyberNativeCellWorld::parse_workbench_sample(initial, *pending->workbench,
                    packet.get("states",PackedFloat64Array()), packet.get("geometry",PackedFloat64Array()),
                    packet.get("bodies",Array()), packet.get("session",0), packet.get("epoch",0)))
                throw std::invalid_argument("Invalid workbench initial body sample or capacity");
            // Bind the actual tick-zero geometry, per-body context and routing,
            // independently of the legacy 11-field physical pose receipt.
            cybersand::setup::encoding::Writer identity;
            identity.text("cybersand-workbench-physical-input-v2");
            identity.integer(initial.session); identity.integer(initial.epoch);
            const PackedFloat64Array wire = packet["states"], geometry = packet["geometry"];
            for (const auto& array : {wire,geometry}) {
                identity.integer(static_cast<std::uint32_t>(array.size()));
                for (std::int64_t i=0; i<array.size(); ++i)
                    identity.integer(std::bit_cast<std::uint64_t>(array[i]));
            }
            for (std::size_t slot=1; slot<initial.owners.size(); ++slot) {
                const auto& owner=initial.owners[slot];
                if (!owner.instance) continue;
                identity.integer(static_cast<std::uint16_t>(slot));
                identity.integer(owner.instance); identity.integer(owner.generation);
                identity.integer(owner.first); identity.integer(owner.count);
                identity.integer(std::bit_cast<std::uint64_t>(owner.budget));
                identity.integer(std::bit_cast<std::uint64_t>(owner.gravity));
                identity.integer(static_cast<std::uint8_t>(owner.external_drive));
                identity.integer(std::bit_cast<std::uint64_t>(static_cast<double>(owner.local_com.x)));
                identity.integer(std::bit_cast<std::uint64_t>(static_cast<double>(owner.local_com.y)));
                // Retain all historical digests when no tracked component exists.
                if (owner.tracked_bucket || owner.tracked_foot)
                    identity.text(owner.tracked_bucket ? "tracked-bucket-v1" : "tracked-foot-v1");
            }
            pending->workbench_initial_digest=prepared_liquid_detail::digest(cybersand::Sha256::of(identity.bytes));
            pending->workbench->sample = initial;
            pending->world->enable_transient_granular_wrenches(true);
            pending->world->enable_granular_arrival_witness(response == "LA-SELECTIVE");
            // Unique endpoint/sweep cells are bounded by the finite canvas.
            adapter->raster_indices_.reserve(static_cast<std::size_t>(extent.x)*extent.y);
        }
        if (options.has("initial_bodies") && options["initial_bodies"].get_type() != Variant::PACKED_FLOAT32_ARRAY)
            throw std::invalid_argument("Initial body input must be a PackedFloat32Array");
        pending->initial_body_input = options.get("initial_bodies", PackedFloat32Array());
        CyberNativeCellWorld::parse_body_state_values(pending->initial_bodies, pending->initial_body_input, true);
        cybersand::setup::encoding::Writer body_identity;
        body_identity.text("cybersand-prepared-physical-input-v1");
        body_identity.integer(static_cast<std::uint32_t>(pending->initial_body_input.size()));
        for (std::int64_t index = 0; index < pending->initial_body_input.size(); ++index)
            body_identity.integer(std::bit_cast<std::uint32_t>(pending->initial_body_input[index]));
        pending->initial_body_digest = prepared_liquid_detail::digest(cybersand::Sha256::of(body_identity.bytes));
        if (workbench) {
            const auto& sample=pending->workbench->sample;
            for (std::size_t slot=1; slot<pending->initial_bodies.size(); ++slot) {
                const auto& physical=pending->initial_bodies[slot];
                const bool present=slot<sample.owners.size() && sample.owners[slot].instance!=0;
                if (physical.valid!=present)
                    throw std::invalid_argument("Workbench physical input and hull roster differ");
                if (!present) continue;
                const auto& owner=sample.owners[slot];
                const auto& b=sample.proxies[owner.first];
                // The legacy physical bridge samples the actual rigid origin,
                // which differs from a custom COM. Keep the origin agreement
                // check, using the explicitly admitted body-local COM offset.
                const auto origin=b.com-owner.local_com.rotated(static_cast<real_t>(b.rotation));
                const auto near=[](double left,double right) {
                    const auto scale=std::max({1.,std::abs(left),std::abs(right)});
                    return std::abs(left-right)<=4.*std::numeric_limits<float>::epsilon()*scale;
                };
                // A large authored offset can cancel back to a small origin.
                // Bound the float32 representation error by the sampled
                // operands, not just the small result of that subtraction.
                const double origin_scale=std::max({1.,std::abs(static_cast<double>(physical.center.x)),
                    std::abs(static_cast<double>(physical.center.y)),std::abs(static_cast<double>(b.com.x)),
                    std::abs(static_cast<double>(b.com.y)),std::abs(static_cast<double>(owner.local_com.x)),
                    std::abs(static_cast<double>(owner.local_com.y))});
                const double origin_tolerance=4.*std::numeric_limits<float>::epsilon()*origin_scale;
                if (std::abs(physical.center.x-origin.x)>origin_tolerance || std::abs(physical.center.y-origin.y)>origin_tolerance ||
                    !near(physical.rotation,b.rotation) || !near(physical.mass,b.mass) ||
                    !near(physical.angular_velocity,b.angular_velocity) ||
                    !near(physical.velocity.x,b.velocity.x) || !near(physical.velocity.y,b.velocity.y))
                    throw std::invalid_argument("Workbench physical pose and hull sample disagree");
            }
        }
        std::unique_ptr<cybersand::receipt::NativeFacts> checkpoint_bootstrap_facts;
        if (checkpoint) {
            // Retain the real private tick-zero construction facts before its
            // disposable bootstrap is replaced. The ordinary receipt contract
            // remains tick-zero; restored live facts are recorded separately.
            checkpoint_bootstrap_facts=std::make_unique<cybersand::receipt::NativeFacts>(
                cybersand::receipt::capture_native_facts(*pending->world,prepared.setup().setup_descriptor()));
            CyberNativeCellWorld::stage_pixelboats_checkpoint(*pending,options["workbench_checkpoint"]);
            // CYPS6 restored witness sidecars before adopting its saved clock.
        }
        const auto& initial_proxies = workbench ? pending->workbench->sample.proxies : pending->initial_bodies;
        for (const auto& body : initial_proxies) if (body.valid && !checkpoint)
            CyberNativeCellWorld::rasterize_transform_in(*pending->world, extent, nullptr,
                body.id, body.center, body.rotation, body.half_size);

        if (authoring_patch) {
            // Main may stage a fresh physical sample while native preparation
            // waits. The source-mask check alone cannot certify that new sample.
            const Dictionary patch = options["workbench_authoring_patch"];
            const PackedInt32Array cells = patch["cells"];
            for (std::int64_t i = 0; i < cells.size(); i += 3)
                if (pending->world->transient_obstacle_at(cells[i], cells[i + 1]) != 0)
                    throw std::invalid_argument("Authoring patch intersects the prepared physical owner");
        }

        Dictionary conversion_receipt;
        if (retain) {
            const auto transfer = pending->world->inherit_workbench_liquid_state(*adapter->world_,
                {0,0,extent.x,extent.y},convert,normalize_water);
            const auto before = adapter->world_->quantity_ledger();
            const auto after = pending->world->quantity_ledger();
            const auto& norm = prepared.setup().normalization_receipt();
            const auto produced = (norm ? norm->totals().positive_delta : 0U) + transfer.halo_normalization_produced;
            const auto consumed = (norm ? norm->totals().negative_delta : 0U) + transfer.halo_normalization_consumed;
            // In-flight parcel Water is part of both owners' inventory (BW-001).
            const auto water_before = before.water_visible + before.water_overfill + before.water_ballistic;
            const auto water_after = after.water_visible + after.water_overfill + after.water_ballistic;
            if (water_before + produced != water_after + consumed + transfer.discarded_overfill + transfer.clipped_visible_water +
                    transfer.discarded_in_flight_water)
                throw std::logic_error("Workbench conversion Water balance did not close");
            conversion_receipt["requested"] = convert;
            conversion_receipt["source_policy_sha256"] = prepared_liquid_detail::digest(adapter->world_->liquid_solver_policy().policy_hash());
            conversion_receipt["target_policy_sha256"] = prepared_liquid_detail::digest(pending->world->liquid_solver_policy().policy_hash());
            conversion_receipt["discarded_water_overfill"] = transfer.discarded_overfill;
            conversion_receipt["preserved_in_flight_water"] = static_cast<std::int64_t>(transfer.preserved_in_flight_water);
            conversion_receipt["discarded_in_flight_water"] = static_cast<std::int64_t>(transfer.discarded_in_flight_water);
            conversion_receipt["discarded_gas_amount"] = transfer.discarded_gas;
            conversion_receipt["preserved_water_overfill"] = transfer.preserved_overfill;
            conversion_receipt["preserved_gas_amount"] = transfer.preserved_gas;
            conversion_receipt["preserved_inertial_cells"] = transfer.preserved_inertial_cells;
            conversion_receipt["discarded_inertial_cells"] = transfer.discarded_inertial_cells;
            conversion_receipt["discarded_pressure_flow_cells"] = transfer.discarded_pressure_flow_cells;
            Dictionary kept_materials, clipped_materials;
            std::int64_t kept_cells=0,clipped_cells=0;
            for (std::size_t i=0;i<transfer.clipped_materials.size();++i) {
                if (transfer.preserved_halo_materials[i]) {
                    kept_materials[static_cast<std::int64_t>(i)]=transfer.preserved_halo_materials[i];
                    kept_cells+=static_cast<std::int64_t>(transfer.preserved_halo_materials[i]);
                }
                if (transfer.clipped_materials[i]) {
                    clipped_materials[static_cast<std::int64_t>(i)]=transfer.clipped_materials[i];
                    clipped_cells+=static_cast<std::int64_t>(transfer.clipped_materials[i]);
                }
            }
            conversion_receipt["preserved_halo_materials"]=kept_materials;
            conversion_receipt["clipped_materials"]=clipped_materials;
            conversion_receipt["preserved_halo_cells"]=kept_cells;
            conversion_receipt["clipped_material_cells"]=clipped_cells;
            conversion_receipt["preserved_halo_visible_water"]=transfer.preserved_halo_visible_water;
            conversion_receipt["clipped_visible_water"]=transfer.clipped_visible_water;
            conversion_receipt["clipped_water_overfill"]=transfer.clipped_water_overfill;
            conversion_receipt["clipped_gas_amount"]=transfer.clipped_gas_amount;
            conversion_receipt["clipped_gas_labels"]=transfer.clipped_gas_labels;
            conversion_receipt["clipped_thermal_cells"]=transfer.clipped_thermal_cells;
            conversion_receipt["clipped_pressure_flow_cells"]=transfer.clipped_pressure_flow_cells;
            conversion_receipt["clipped_inertial_cells"]=transfer.clipped_inertial_cells;
            conversion_receipt["halo_normalization_produced"]=transfer.halo_normalization_produced;
            conversion_receipt["halo_normalization_consumed"]=transfer.halo_normalization_consumed;
            conversion_receipt["water_before"] = water_before;
            conversion_receipt["water_after"] = water_after;
            conversion_receipt["normalization_produced"] = produced;
            conversion_receipt["normalization_consumed"] = consumed;
        }
        clock.lap("candidate_owner_duration_usec");
        // Census a fresh authored topology before replacement. A versioned
        // checkpoint instead restores its bounded, validated gas table and
        // exact masks; running the tick-zero census would reject any evolved
        // PF World (and would reconstruct the wrong gas history).
        if (default_demo || (workbench && !checkpoint)) {
            if (const auto refused = cybersand::PreparedWorldBuilder::validate_initial_pressure_capacity(
                    *pending->world, prepared.setup().domain(), limits.maximum_side, retain)) {
                record_refusal(*refused);
                return 0;
            }
        }
        pending->origin = Vector2i(region[0], region[1]); pending->size = Vector2i(region[2], region[3]);
        pending->window = window;
        pending->cadence = options.get("cadence_lod_enabled", false);
        pending->adhesion = options.get("liquid_surface_adhesion_enabled", true);
        if (checkpoint) {
            const Dictionary capsule = options["workbench_checkpoint"];
            if (pending->cadence || region[0] != 0 || region[1] != 0 || region[2] != extent.x || region[3] != extent.y ||
                capsule["simulation_window_enabled"] != Variant(pending->window) ||
                capsule["liquid_surface_adhesion_enabled"] != Variant(pending->adhesion))
                throw std::invalid_argument("Pixelboats checkpoint execution settings differ from its saved setup");
        } else {
            pending->world->set_simulation_region(cybersand::RectI64{region[0], region[1], region[2], region[3]});
            pending->world->set_liquid_surface_adhesion_enabled(pending->adhesion);
        }
        // Every reserved chunk may publish a dirty rectangle. Sixty-four slots
        // force whole-world fallback once a long coast has many active strips.
        // This bounded metadata capacity covers the finite canvas plus its halo.
        const auto chunk_side = static_cast<std::size_t>(pending->world->config().chunk_size);
        const auto patch_capacity = workbench ? std::max<std::size_t>(64,
            (static_cast<std::size_t>(extent.x)/chunk_side+2) *
            (static_cast<std::size_t>(extent.y)/chunk_side+2)) : std::size_t{64};
        pending->exchange = std::make_unique<cybersand::RenderSnapshotExchange>(3, patch_capacity,
            static_cast<std::size_t>(extent.x) * extent.y * 2);
        pending->setup = prepared.setup().setup_descriptor();
        clock.lap("pressure_capacity_and_exchange_duration_usec");
        const auto facts = std::make_unique<cybersand::receipt::NativeFacts>(
            cybersand::receipt::capture_native_facts(*pending->world, pending->setup));
        clock.lap("candidate_capture_duration_usec");
        cybersand::receipt::HostExecution execution;
        execution.simulation_window_enabled = pending->window; execution.cadence_lod_enabled = pending->cadence;
        execution.pacing = pacing == "host_paced" ? cybersand::receipt::Pacing::HostPaced : cybersand::receipt::Pacing::FixedSteps;
        const auto& construction_facts=checkpoint_bootstrap_facts ? *checkpoint_bootstrap_facts : *facts;
        const auto receipt = cybersand::receipt::build_applied_run_receipt(construction_facts, pending->setup, request,
            intent == "exploratory" ? cybersand::receipt::RunIntent::Exploratory : cybersand::receipt::RunIntent::Controlled,
            cybersand::receipt::PlaneActivity::Active, execution, {},
            adapter->liquid_policy_session_generation_+1, prepared.setup().normalization_receipt());
        pending->receipt = prepared_liquid_detail::encoding(receipt, "applied_run");
        pending->receipt["session_generation"] = static_cast<std::int64_t>(adapter->liquid_policy_session_generation_+1);
        if (workbench) {
            pending->receipt["workbench_response"] = response;
            if (generated) {
                pending->receipt["generated_grid_schema"] = 1;
                pending->receipt["generated_source_origin"] = generated_claim["origin"];
                pending->receipt["generated_source_sha256"] = generated_claim["sha256"];
                pending->receipt["generated_prepared_material_sha256"] = generated_expected_material_sha;
                pending->receipt["generated_recipe_sha256"] = generated_claim["recipe_sha256"];
                pending->receipt["generated_generator_fingerprint"] = generated_claim["generator_fingerprint"];
                pending->receipt["generated_plane_revision"] = generated_claim["plane_revision"];
                pending->receipt["generated_generator_revision"] = generated_claim["generator_revision"];
                pending->receipt["generated_generator_seed"] = generated_claim["generator_seed"];
                pending->receipt["generated_receipt_hashes"] = generated_claim["receipt_hashes"];
                pending->receipt["generated_edit_count"] = generated_edits.size();
            }
            if (material_baseline) {
                pending->receipt["material_baseline_schema"] = cybersand::material_baseline::kSchema;
                pending->receipt["material_baseline_source_sha256"] = baseline_claim["sha256"];
                pending->receipt["material_baseline_prepared_material_sha256"] = generated_expected_material_sha;
                pending->receipt["material_baseline_edit_count"] = generated_edits.size();
            }
            if (retain) pending->receipt["workbench_conversion"] = conversion_receipt;
            if (authoring_patch) pending->receipt["workbench_authoring_patch"] = authoring_patch_receipt;
            pending->receipt["workbench_extent"] = extent;
            pending->receipt["workbench_initial_sample_sha256"] = pending->workbench_initial_digest;
        }
        pending->receipt["prepared_setup_hash"] = prepared_liquid_detail::digest(prepared.setup().setup_hash());
        pending->receipt["prepared_payload_hash"] = prepared_liquid_detail::digest(prepared.setup().native_payload_hash());
        if (level_payload != nullptr) {
            pending->receipt["setup_kind"] = "native_cell_fixture";
            pending->receipt["source_payload_sha256"] = prepared_liquid_detail::digest(*prepared.setup().setup_descriptor().definition_digest);
        }
        if (default_demo) {
            pending->receipt["setup_kind"] = "native_cell_fixture";
            pending->receipt["native_recipe_id"] = String(cybersand::demo::kDefaultRecipeIdentity.data());
            pending->receipt["native_recipe_identity_sha256"] = prepared_liquid_detail::digest(*prepared.setup().setup_descriptor().definition_digest);
        }
        if (checkpoint) {
            pending->receipt["setup_kind"] = "pixelboats_runtime_checkpoint";
            pending->receipt["checkpoint_restored"] = true;
            pending->receipt["checkpoint_sha256"] = pending->source_checkpoint_sha256;
            pending->receipt["source_completed_tick"] = static_cast<std::int64_t>(pending->source_checkpoint_tick);
            pending->receipt["checkpoint_scope"] = "native_cells_wave_occupancy_compartments_and_driver_phase";
            pending->receipt["checkpoint_bootstrap_only"] = true;
        }
        pending->receipt["policy_hash"] = String(pending->world->liquid_solver_policy().policy_hash_hex().c_str());
        pending->receipt["physical_state_hash"] = String::num_uint64(facts->values().physical_hash, 16).lpad(16,"0");
        pending->candidate_physical_hash = facts->values().physical_hash;
        pending->receipt["physical_state_hash_version"] = static_cast<std::int64_t>(facts->values().physical_hash_version);
        Array extensions;
        for (const auto& extension : facts->values().solver_state_extensions) {
            Dictionary value;
            value["family"] = static_cast<std::int64_t>(extension.family);
            value["state_contract_version"] = static_cast<std::int64_t>(extension.state_contract_version);
            value["extension_identity_version"] = static_cast<std::int64_t>(extension.extension_identity_version);
            value["extension_digest"] = extension.extension_digest
                ? Variant(prepared_liquid_detail::digest(*extension.extension_digest)) : Variant();
            extensions.push_back(value);
        }
        pending->receipt["solver_state_extensions"] = extensions;
        pending->receipt["worker_threads"] = static_cast<std::int64_t>(config->worker_threads);
        Dictionary wave_flow;
        const auto& wave = pending->world->config().wave_flow;
        wave_flow["enabled"] = wave.enabled;
        wave_flow["substeps"] = wave.substeps;
        wave_flow["active_rows"] = wave.active_rows;
        wave_flow["gain"] = wave.gain;
        wave_flow["deep_gain"] = wave.deep_gain;
        wave_flow["floor_gain"] = wave.floor_gain;
        wave_flow["flux_smoothing"] = wave.flux_smoothing;
        wave_flow["gain_confined"] = wave.gain_confined;
        wave_flow["stiffness"] = wave.stiffness;
        wave_flow["damp_shift"] = wave.damp_shift;
        wave_flow["coast"] = wave.coast;
        wave_flow["level_shift"] = wave.level_shift;
        wave_flow["sleep_after"] = wave.sleep_after;
        wave_flow["wake_peak"] = wave.wake_peak;
        wave_flow["rest_head"] = wave.rest_head;
        wave_flow["stick"] = wave.stick;
        wave_flow["calm"] = wave.calm;
        wave_flow["calm_damp_shift"] = wave.calm_damp_shift;
        wave_flow["maximum_mass"] = wave.maximum_mass;
        wave_flow["empty_pour_shift"] = wave.empty_pour_shift;
        wave_flow["flow_share_shift"] = wave.flow_share_shift;
        wave_flow["adhesion_shift"] = wave.adhesion_shift;
        pending->receipt["wave_flow"] = wave_flow;
        if (wave.enabled) pending->receipt["wave_transport_admission"] = "workbench_baseline_to_native_defaults_v1";
        pending->receipt["maximum_rule_radius"] = static_cast<std::int64_t>(pending->world->config().maximum_rule_radius);
        pending->receipt["completed_tick"] = static_cast<std::int64_t>(facts->values().completed_tick);
        pending->receipt["region"] = region;
        pending->receipt["run_intent"] = intent; pending->receipt["pacing"] = pacing;
        pending->receipt["simulation_window_enabled"] = pending->window;
        pending->receipt["cadence_lod_enabled"] = pending->cadence;
        pending->receipt["liquid_surface_adhesion_enabled"] = pending->adhesion;
        pending->receipt["initial_body_count"] = pending->initial_body_input.size() / CyberNativeCellWorld::kInputStride;
        pending->receipt["initial_body_state_sha256"] = pending->initial_body_digest;
        pending->receipt["normalization"] = Dictionary();
        if (const auto& norm = prepared.setup().normalization_receipt()) {
            Dictionary normalized;
            normalized["rule"] = "water-normalize-v1";
            normalized["receipt_hash"] = prepared_liquid_detail::digest(norm->receipt_hash());
            normalized["payload_before_hash"] = prepared_liquid_detail::digest(norm->payload_before_hash());
            normalized["payload_after_hash"] = prepared_liquid_detail::digest(norm->payload_after_hash());
            normalized["setup_before_hash"] = prepared_liquid_detail::digest(norm->setup_before_hash());
            normalized["setup_after_hash"] = prepared_liquid_detail::digest(norm->setup_after_hash());
            const auto& totals = norm->totals();
            normalized["water_before"] = totals.water_before; normalized["water_after"] = totals.water_after;
            normalized["positive_delta"] = totals.positive_delta; normalized["negative_delta"] = totals.negative_delta;
            normalized["net_delta"] = totals.net_delta;
            normalized["cells_up"] = totals.cells_up; normalized["cells_down"] = totals.cells_down;
            normalized["cells_unchanged"] = totals.cells_unchanged;
            pending->receipt["normalization"] = normalized;
        }
        if (adapter->next_liquid_preparation_token_ == static_cast<std::uint64_t>(INT64_MAX))
            throw std::length_error("Preparation token space exhausted");
        pending->token = ++adapter->next_liquid_preparation_token_;
        pending->retained_generation = adapter->liquid_policy_session_generation_;
        pending->retained_revision = adapter->revision_;
        clock.lap("receipt_duration_usec");
        pending->retained_hash = adapter->world_->physical_state_hash();
        clock.lap("retained_hash_duration_usec");
        pending->retained_cadence = adapter->cadence_lod_enabled_;
        pending->retained_window = adapter->simulation_window_enabled_;
        const auto token = pending->token;
        adapter->pending_liquid_world_ = std::move(pending);
        ++adapter->resident_source_constructions_;
        return static_cast<std::int64_t>(token);
    } catch (const cybersand::LiquidPolicyRefused& error) {
        refuse_liquid_policy(error.refusal());
        return 0;
    } catch (const std::invalid_argument& error) {
        refuse_liquid_policy({cybersand::LiquidPolicyRefusalCode::MalformedPolicy, std::nullopt, error.what()});
        return 0;
    } catch (const std::length_error& error) {
        refuse_liquid_policy({cybersand::LiquidPolicyRefusalCode::CapacityRefused, std::nullopt, error.what()});
        return 0;
    } catch (const std::bad_alloc&) {
        refuse_liquid_policy({cybersand::LiquidPolicyRefusalCode::CapacityRefused, std::nullopt,
                             "Workbench preparation allocation refused"});
        return 0;
    } catch (const std::exception& error) {
        error_ = String(error.what());
        return 0;
    }
}

inline bool CyberDemoBridge::commit_liquid_world(const Ref<CyberNativeCellWorld>& adapter, std::int64_t token) {
    error_ = String();
    // Diagnostic-only: times the unchanged commit guards, staging and swap.
    prepared_liquid_detail::PhaseClock clock(last_liquid_commit_timing_, false);
    if (adapter.is_null() || !adapter->pending_liquid_world_ || token <= 0 ||
        adapter->pending_liquid_world_->token != static_cast<std::uint64_t>(token)) {
        error_ = "Preparation token is absent or retired";
        return false;
    }
    // Refuse before consuming the prepared token or retiring the current
    // Registry. Non-retaining candidates must also preserve completed compact
    // resources and ordinary coherent bodies until their owner acknowledges
    // retirement. A later explicit retry may consume this same private token.
    if (const auto* refusal = adapter->mechanical_world_replacement_refusal()) {
        error_ = refusal;
        return false;
    }
    // A diagnostic owner can collect after preparation. Preserve the source
    // and its token if that happened before the commit fence.
    if (adapter->mechanical_terrain_ && !adapter->mechanical_terrain_->empty()) {
        error_ = "Deposit equipment cargo before committing the prepared World";
        return false;
    }
    // Native reservoir adjuncts are not part of the World physical hash.
    // Recheck them at commit: a direct caller may restore compartments after
    // preparing a retained-cell candidate. Preserve both ownership and token.
    if (adapter->pending_liquid_world_->retains_cells && adapter->workbench_) {
        for (const auto& flood : adapter->workbench_->floods) {
            if (flood.water.quantity() == 0) continue;
            error_ = "Bilge all vessel compartments before preserving World through a configuration replacement";
            return false;
        }
    }
    if (adapter->pending_liquid_world_->continuation) {
        // Body masks are intentionally absent from physical_state_hash(). A
        // new host dependency can therefore appear without a physical-hash
        // change; refuse it before any swap even for a direct native caller.
        try { validate_continuation_dependencies(*adapter.ptr()); }
        catch (const std::exception& error) {
            adapter->pending_liquid_world_.reset();
            error_ = String(error.what());
            return false;
        }
    }
    if (adapter->pending_liquid_world_->continuation_dirty) {
        try { refresh_continuation_receipt(*adapter.ptr()); }
        catch (const std::exception& error) {
            adapter->pending_liquid_world_.reset();
            error_ = String(error.what());
            return false;
        }
    }
    auto pending = std::move(adapter->pending_liquid_world_); // One use, also on refusal.
    if (pending->retains_cells && adapter->shard_retains_inventory()) {
        error_ = "Physical material inventory changed after retained-cell preparation";
        return false;
    }
    clock.lap("preconditions_duration_usec");
    if (pending->receipt.has("workbench_authoring_patch")) {
        // The physical hash binds scheduling-core coverage, which can remain
        // unchanged when the exact simulation rectangle moves within a core.
        // An authoring patch was admitted against this exact retained region.
        const auto region = adapter->world_->simulation_region();
        if (adapter->world_->has_simulation_regions() || !region || region->x != pending->origin.x || region->y != pending->origin.y ||
            region->width != pending->size.x || region->height != pending->size.y) {
            error_ = "Retained authoring simulation region changed after preparation";
            return false;
        }
    }
    if (adapter->world_->has_failed() || pending->world->has_failed() || pending->retained_generation != adapter->liquid_policy_session_generation_ ||
        pending->retained_revision != adapter->revision_ || pending->retained_hash != adapter->world_->physical_state_hash() ||
        pending->retained_cadence != adapter->cadence_lod_enabled_ || pending->retained_window != adapter->simulation_window_enabled_) {
        error_ = "Retained World changed after preparation";
        return false;
    }
    // Dominated by the retained-World physical_state_hash() comparison above.
    clock.lap("retained_guard_duration_usec");
    std::unique_ptr<CyberNativeCellWorld::PendingLiquidWorld> resident_departure;
    try {
        if (adapter->active_resident_handle_!=0) {
            if (!pending->workbench || pending->extent!=Vector2i(512,512) || pending->cadence)
                throw std::invalid_argument("Resident replacement must remain an admitted actor-free persistent area");
            for (const auto& owner:pending->workbench->sample.owners)
                if (owner.instance!=0) throw std::invalid_argument("Resident replacement is pinned by target actors");
            cybersand::persistent_areas::validate_domain(*pending->world);
        }
        resident_departure=resident_stage_departure(*adapter.ptr());
    }
    catch (const std::exception& error) { error_=String(error.what()); return false; }
    clock.lap("resident_staging_duration_usec");
    // No allocations, capture, configuration changes or host callbacks after
    // this fence. All final native facts and copied receipts were prepared.
    // Retire the exclusive attached material owner while its source World is
    // still alive. Refused preparation/commit above leaves it untouched.
    adapter->retire_shard_for_world_replacement();
    resident_take_active(*adapter.ptr(),std::move(resident_departure));
    adapter->retire_tracked_terrain();
    adapter->terramechanics_.reset(); // Retire the borrowed terrain World before replacement.
    adapter->world_.swap(pending->world);
    adapter->worker_threads_ = adapter->world_->config().worker_threads;
    adapter->workbench_.swap(pending->workbench);
    if (adapter->workbench_) adapter->workbench_->owner_thread = std::this_thread::get_id();
    adapter->extent_ = pending->extent;
    adapter->default_demo_recipe_active_ = pending->reset_demo_coupling;
    // A surviving store here is diagnostic, since retire_tracked_terrain()
    // already retired any ordinary tracked owner. Retire its tool capability,
    // request sequence and diagnostic coupling before exposing the new World.
    if (pending->reset_demo_coupling || adapter->mechanical_terrain_)
        adapter->reset_demo_coupling_parameters();
    adapter->render_exchange_.swap(pending->exchange);
    adapter->applied_liquid_setup_ = pending->setup;
    std::swap(adapter->applied_liquid_construction_receipt_, pending->receipt);
    adapter->liquid_construction_attempt_.clear();
    ++adapter->liquid_policy_session_generation_;
    adapter->water_driver_ = pending->pixelboats_checkpoint
        ? pending->checkpoint_driver : CyberNativeCellWorld::WaterDriverState{};
    if (pending->pixelboats_checkpoint && pending->checkpoint_driver_configured)
        adapter->water_driver_.generation = adapter->liquid_policy_session_generation_;
    // WCX/BW-001: counters describe one World; requested settings persist and are
    // ignored by a World without ballistic Water.
    adapter->spray_tick_ = {};
    adapter->spray_total_ = {};
    adapter->spray_budget_used_.fill(0);
    adapter->spray_jet_phase_ = 0;
    adapter->simulation_window_enabled_ = pending->window;
    adapter->last_view_origin_ = pending->origin; adapter->last_view_size_ = pending->size;
    adapter->last_horizontal_buffer_ = adapter->last_vertical_buffer_ = 0;
    adapter->cadence_lod_enabled_ = pending->cadence;
    adapter->liquid_surface_adhesion_enabled_ = pending->adhesion;
    adapter->replace_body_states(adapter->workbench_ ? adapter->workbench_->sample.proxies : pending->initial_bodies);
    adapter->retain_previous_body_states(); adapter->clear_observations();
    adapter->raster_indices_.clear(); adapter->last_stats_ = {};
    adapter->simulation_time_ms_ = 0; adapter->tick_failure_count_ = 0; adapter->last_tick_error_ = String();
    adapter->render_cells_revision_ = adapter->hard_surface_rectangles_revision_ = adapter->hard_surface_chunk_rectangles_revision_ = UINT64_MAX;
    adapter->render_snapshot_full_refresh_required_ = true;
    ++adapter->revision_; ++adapter->hard_surface_revision_;
    clock.lap("swap_duration_usec");
    // The retired World is released here, exactly where scope exit released it,
    // synchronously on this thread and in the member order the implicit
    // destructor used (reverse declaration): candidate storage (receipt,
    // setup, continuation values, bodies), then render exchange, World (with
    // its worker pool), Workbench sample. The three owners are moved to locals
    // only so each release can be timed; diagnostic sub-laps are nested inside
    // retired_release_duration_usec.
    {
        using ReleaseClock = std::chrono::steady_clock;
        const auto micros = [](ReleaseClock::time_point a, ReleaseClock::time_point b) {
            return static_cast<std::int64_t>(std::chrono::duration_cast<std::chrono::microseconds>(b - a).count());
        };
        auto retired_exchange = std::move(pending->exchange);
        auto retired_world = std::move(pending->world);
        auto retired_workbench = std::move(pending->workbench);
        const auto t0 = ReleaseClock::now();
        pending.reset();
        const auto t1 = ReleaseClock::now();
        retired_exchange.reset();
        const auto t2 = ReleaseClock::now();
        retired_world.reset();
        const auto t3 = ReleaseClock::now();
        retired_workbench.reset();
        const auto t4 = ReleaseClock::now();
        clock.put("retired_release_candidate_storage_duration_usec", micros(t0, t1));
        clock.put("retired_release_render_exchange_duration_usec", micros(t1, t2));
        clock.put("retired_release_world_duration_usec", micros(t2, t3));
        clock.put("retired_release_workbench_duration_usec", micros(t3, t4));
    }
    clock.lap("retired_release_duration_usec");
    return true;
}
} // namespace godot
