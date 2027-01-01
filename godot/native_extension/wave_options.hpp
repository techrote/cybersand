// The Wave law as Workbench options, and back. One reader serves every way a law can
// arrive: a prepared World, the mechanical World, and a change to a running one. The
// writer uses the same tables, so what it writes reads back as the same law.
#pragma once
#include <algorithm>
#include <cstdint>
#include <limits>
#include <stdexcept>
#include <string_view>
#include "wave_hybrid_options.hpp"

struct WaveOption { const char* key; std::int32_t cybersand::WaveFlowConfig::*member; };
inline constexpr WaveOption kWaveOptions[] = {
    {"workbench_wave_active_rows", &cybersand::WaveFlowConfig::active_rows},
    {"workbench_wave_gain", &cybersand::WaveFlowConfig::gain},
    {"workbench_wave_deep_gain", &cybersand::WaveFlowConfig::deep_gain},
    {"workbench_wave_floor_gain", &cybersand::WaveFlowConfig::floor_gain},
    {"workbench_wave_flux_smoothing", &cybersand::WaveFlowConfig::flux_smoothing},
    {"workbench_wave_gain_confined", &cybersand::WaveFlowConfig::gain_confined},
    {"workbench_wave_stiffness", &cybersand::WaveFlowConfig::stiffness},
    {"workbench_wave_damp_shift", &cybersand::WaveFlowConfig::damp_shift},
    {"workbench_wave_coast", &cybersand::WaveFlowConfig::coast},
    {"workbench_wave_level_shift", &cybersand::WaveFlowConfig::level_shift},
    {"workbench_wave_sleep_after", &cybersand::WaveFlowConfig::sleep_after},
    {"workbench_wave_wake_peak", &cybersand::WaveFlowConfig::wake_peak},
    {"workbench_wave_rest_head", &cybersand::WaveFlowConfig::rest_head},
    {"workbench_wave_stick", &cybersand::WaveFlowConfig::stick},
    {"workbench_wave_calm", &cybersand::WaveFlowConfig::calm},
    {"workbench_wave_calm_damp_shift", &cybersand::WaveFlowConfig::calm_damp_shift},
    {"workbench_wave_maximum_mass", &cybersand::WaveFlowConfig::maximum_mass},
    {"workbench_wave_empty_pour_shift", &cybersand::WaveFlowConfig::empty_pour_shift},
    {"workbench_wave_flow_share_shift", &cybersand::WaveFlowConfig::flow_share_shift},
    {"workbench_wave_adhesion_shift", &cybersand::WaveFlowConfig::adhesion_shift},
    {"workbench_wave_body_push", &cybersand::WaveFlowConfig::body_push},
    {"workbench_wave_body_push_by_mass", &cybersand::WaveFlowConfig::body_push_by_mass},
    {"workbench_wave_rest_ripple", &cybersand::WaveFlowConfig::rest_ripple},
    {"workbench_wave_rest_ripple_ticks", &cybersand::WaveFlowConfig::rest_ripple_ticks},
    {"workbench_wave_lod", &cybersand::WaveFlowConfig::lod},
    {"workbench_wave_lod_near", &cybersand::WaveFlowConfig::lod_near},
    {"workbench_wave_lod_far", &cybersand::WaveFlowConfig::lod_far},
    {"workbench_wave_lod_band", &cybersand::WaveFlowConfig::lod_band},
    {"workbench_wave_lod_hold", &cybersand::WaveFlowConfig::lod_hold},
    {"workbench_wave_lod_lively", &cybersand::WaveFlowConfig::lod_lively},
    {"workbench_wave_lod_far_period", &cybersand::WaveFlowConfig::lod_far_period},
    {"workbench_wave_lod_crumb", &cybersand::WaveFlowConfig::lod_crumb},
    {"workbench_wave_lod_crumb_limit", &cybersand::WaveFlowConfig::lod_crumb_limit},
};
// From here on, for all Hybrid tuning and three spill values, a law that leaves a field at its default does
// not mention it, so a law from before the field existed is written as it always was.
inline constexpr const char* kFirstUnspokenWaveOption = "workbench_wave_rest_ripple";
struct WaveSpillOption { const char* key; std::int32_t cybersand::WaveSpillConfig::*member; };
inline constexpr WaveSpillOption kWaveSpillOptions[] = {
    {"workbench_wave_spill_fall", &cybersand::WaveSpillConfig::fall},
    {"workbench_wave_spill_share_shift", &cybersand::WaveSpillConfig::share_shift},
    {"workbench_wave_spill_draw", &cybersand::WaveSpillConfig::draw},
    {"workbench_wave_spill_deep_draw", &cybersand::WaveSpillConfig::deep_draw},
    {"workbench_wave_spill_draw_head", &cybersand::WaveSpillConfig::draw_head},
    {"workbench_wave_spill_stream", &cybersand::WaveSpillConfig::stream},
    {"workbench_wave_spill_launch_min", &cybersand::WaveSpillConfig::launch_min},
    {"workbench_wave_spill_launch_budget", &cybersand::WaveSpillConfig::launch_budget},
    {"workbench_wave_spill_launch_speed", &cybersand::WaveSpillConfig::launch_speed},
    {"workbench_wave_spill_stream_share", &cybersand::WaveSpillConfig::stream_share},
    {"workbench_wave_spill_blobs", &cybersand::WaveSpillConfig::catch_falling},
    {"workbench_wave_spill_sheet_rate", &cybersand::WaveSpillConfig::sheet_rate},
    {"workbench_wave_spill_coyote_ticks", &cybersand::WaveSpillConfig::coyote_ticks},
    {"workbench_wave_spill_stream_draw", &cybersand::WaveSpillConfig::stream_draw},
};

// `config` holds the Wave selection and Ballistic Water as requested, and otherwise the
// native defaults: a key that is absent keeps its default, never an earlier value.
inline void apply_wave_options(const godot::Dictionary& options, bool workbench, cybersand::WorldConfig& config) {
    using godot::Variant;
    auto& wave = config.wave_flow;
    if (options.has("workbench_wave_substeps")) {
        if (!workbench || !wave.enabled ||
            options["workbench_wave_substeps"].get_type() != Variant::INT)
            throw std::invalid_argument("Wave Flow substeps require an enabled workbench Wave Flow and an integer");
        const auto value = static_cast<std::int64_t>(options["workbench_wave_substeps"]);
        if (value < 1 || value > cybersand::WaveFlowParameters::kMaximumSubsteps)
            throw std::invalid_argument("Wave Flow substeps outside 1..8");
        wave.substeps = static_cast<std::uint8_t>(value);
    }
    for (const auto& knob : kWaveOptions) {
        if (!options.has(knob.key)) continue;
        if (!workbench || !wave.enabled || options[knob.key].get_type() != Variant::INT)
            throw std::invalid_argument("Wave Flow tuning requires an enabled workbench Wave Flow and integer values");
        const auto value = static_cast<std::int64_t>(options[knob.key]);
        if (value < std::numeric_limits<std::int32_t>::min() ||
            value > std::numeric_limits<std::int32_t>::max())
            throw std::invalid_argument("Wave Flow tuning does not fit the native integer range");
        wave.*(knob.member) = static_cast<std::int32_t>(value);
    }
    // WAVE-WATERWALL-001 exposed-face spill: Wave-only, explicit, never
    // inherited. Generic Ballistic Water (splashes, sprays, nozzles, body
    // launches) runs under Wave with or without spill. "parcels" asks for
    // spill's hybrid release, which throws exposed faces through the same
    // parcel pool, so it turns Ballistic Water on. Without it a spill World's
    // release budget is zero: parcels fly, but faces spill through the grid.
    for (const char* key : {"workbench_wave_spill", "workbench_wave_spill_parcels", "workbench_wave_spill_full_face"}) {
        if (!options.has(key)) continue;
        if (!workbench || !wave.enabled || options[key].get_type() != Variant::BOOL)
            throw std::invalid_argument("Wave spill options require an enabled workbench Wave Flow and a boolean value");
    }
    wave.spill.enabled = options.get("workbench_wave_spill", false);
    const bool full_face = options.get("workbench_wave_spill_full_face", false);
    if (full_face && !wave.spill.enabled)
        throw std::invalid_argument("Full-face release requires Waterwall spill");
    wave.spill.full_face = full_face ? 1 : 0;
    const bool spill_parcels = options.get("workbench_wave_spill_parcels", false);
    if (spill_parcels && !wave.spill.enabled)
        throw std::invalid_argument("Wave spill ballistic release requires Waterwall spill");
    if (wave.spill.enabled && config.ballistic_water.face_release)
        throw std::invalid_argument("Face release cannot run beside Waterwall spill; spill owns exposed Water faces");
    if (spill_parcels) config.ballistic_water.enabled = true;
    for (const auto& knob : kWaveSpillOptions) {
        if (!options.has(knob.key)) continue;
        if (!workbench || !wave.spill.enabled || options[knob.key].get_type() != Variant::INT)
            throw std::invalid_argument("Wave spill tuning requires an enabled Waterwall spill and integer values");
        const auto value = static_cast<std::int64_t>(options[knob.key]);
        if (value < std::numeric_limits<std::int32_t>::min() ||
            value > std::numeric_limits<std::int32_t>::max())
            throw std::invalid_argument("Wave spill tuning does not fit the native integer range");
        wave.spill.*(knob.member) = static_cast<std::int32_t>(value);
    }
    if (wave.spill.enabled && !spill_parcels) wave.spill.launch_budget = 0;
    auto* const target = &config;
    apply_wave_hybrid_options(options, workbench, target);
    // Explicit high-rate spill only: independently reproduce the #922 bounded pool rule.
    if (wave.spill.enabled && spill_parcels && wave.spill.launch_budget > 256)
        config.ballistic_water.capacity = std::max<std::uint32_t>(config.ballistic_water.capacity, 32'768U);
}

// Every option of a law. Spill and Hybrid tuning is written only where the reader admits
// it, beside an enabled switch; elsewhere it has no effect and reads back as the default.
inline godot::Dictionary wave_options_of(const cybersand::WaveFlowConfig& wave) {
    godot::Dictionary options;
    options["workbench_wave_flow"] = wave.enabled;
    options["workbench_wave_substeps"] = static_cast<std::int64_t>(wave.substeps);
    const cybersand::WaveFlowConfig defaults{};
    bool unspoken = false;
    for (const auto& knob : kWaveOptions) {
        unspoken = unspoken || std::string_view(knob.key) == kFirstUnspokenWaveOption;
        if (unspoken && wave.*(knob.member) == defaults.*(knob.member)) continue;
        options[knob.key] = static_cast<std::int64_t>(wave.*(knob.member));
    }
    const auto& spill = wave.spill;
    options["workbench_wave_spill"] = spill.enabled;
    options["workbench_wave_spill_parcels"] = spill.enabled && spill.launch_budget > 0;
    options["workbench_wave_spill_full_face"] = spill.enabled && spill.full_face != 0;
    if (spill.enabled) for (const auto& knob : kWaveSpillOptions) {
        const std::string_view key = knob.key;
        if ((key.ends_with("_launch_min") || key.ends_with("_stream") || key.ends_with("_share_shift")) &&
            spill.*(knob.member) == defaults.spill.*(knob.member)) continue;
        options[knob.key] = static_cast<std::int64_t>(spill.*(knob.member));
    }
    options["workbench_wave_hybrid"] = wave.hybrid.enabled != 0;
    if (wave.hybrid.enabled != 0) {
#define CYBERSAND_HYBRID_OPTION(F) if (wave.hybrid.F != defaults.hybrid.F) options["workbench_wave_hybrid_" #F] = static_cast<std::int64_t>(wave.hybrid.F);
        WAVE_HYBRID_FIELDS(CYBERSAND_HYBRID_OPTION)
        CYBERSAND_HYBRID_OPTION(slot)
#undef CYBERSAND_HYBRID_OPTION
    }
    return options;
}
