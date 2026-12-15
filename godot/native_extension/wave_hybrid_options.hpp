// WAVEFLOW-HYBRID-HYDRODYNAMICS-004 (#1015): shared Workbench parsing of the
// opt-in hybrid Wave transport. Included by both Workbench option parsers.
#pragma once
#include <cstdint>
#include <limits>
#include <stdexcept>
#include "cybersand/world.hpp"
#include <godot_cpp/variant/dictionary.hpp>

// Config is a WorldConfig pointer or an owning smart pointer to one.
template <class ConfigPointer>
void apply_wave_hybrid_options(const godot::Dictionary& options, bool workbench, ConfigPointer& config) {
    using godot::Variant;
    // WAVEFLOW-HYBRID-HYDRODYNAMICS-004 (#1015): explicit opt-in hybrid
    // transport. Requires Waterwall spill (its falling-Water classification);
    // native admission validates every bound. Never inherited by default.
    if (options.has("workbench_wave_hybrid")) {
        if (!workbench || options["workbench_wave_hybrid"].get_type() != Variant::BOOL)
            throw std::invalid_argument("Wave hybrid requires the workbench and a boolean value");
        // false is the preceding law and may accompany any Water selection.
        if (bool(options["workbench_wave_hybrid"])) {
            if (!config->wave_flow.enabled || !config->wave_flow.spill.enabled)
                throw std::invalid_argument("Wave hybrid transport requires Wave Flow with Waterwall spill");
            config->wave_flow.hybrid.enabled = 1;
        }
    }
    struct HybridKnob {
        const char* key;
        std::int32_t cybersand::WaveHybridConfig::*member;
    };
    for (const HybridKnob knob : {
            HybridKnob{"workbench_wave_hybrid_coast", &cybersand::WaveHybridConfig::coast},
            HybridKnob{"workbench_wave_hybrid_face_shift", &cybersand::WaveHybridConfig::face_shift},
            HybridKnob{"workbench_wave_hybrid_gravity", &cybersand::WaveHybridConfig::gravity},
            HybridKnob{"workbench_wave_hybrid_launch", &cybersand::WaveHybridConfig::launch},
            HybridKnob{"workbench_wave_hybrid_vmax", &cybersand::WaveHybridConfig::vmax},
            HybridKnob{"workbench_wave_hybrid_carry", &cybersand::WaveHybridConfig::carry},
            HybridKnob{"workbench_wave_hybrid_drag", &cybersand::WaveHybridConfig::drag},
            HybridKnob{"workbench_wave_hybrid_receive_shift", &cybersand::WaveHybridConfig::receive_shift},
            HybridKnob{"workbench_wave_hybrid_compress", &cybersand::WaveHybridConfig::compress},
            HybridKnob{"workbench_wave_hybrid_compress_deep", &cybersand::WaveHybridConfig::compress_deep},
            HybridKnob{"workbench_wave_hybrid_share_shift", &cybersand::WaveHybridConfig::share_shift},
            HybridKnob{"workbench_wave_hybrid_deep_flow", &cybersand::WaveHybridConfig::deep_flow},
            HybridKnob{"workbench_wave_hybrid_carry_depth", &cybersand::WaveHybridConfig::carry_depth},
            // DISCHARGE-005 drain slot (0: the #1015 law exactly).
            HybridKnob{"workbench_wave_hybrid_slot", &cybersand::WaveHybridConfig::slot}}) {
        if (!options.has(knob.key)) continue;
        if (!workbench || config->wave_flow.hybrid.enabled == 0 || options[knob.key].get_type() != Variant::INT)
            throw std::invalid_argument("Wave hybrid tuning requires the enabled hybrid and integer values");
        const auto value = static_cast<std::int64_t>(options[knob.key]);
        if (value < std::numeric_limits<std::int32_t>::min() || value > std::numeric_limits<std::int32_t>::max())
            throw std::invalid_argument("Wave hybrid tuning does not fit the native integer range");
        config->wave_flow.hybrid.*(knob.member) = static_cast<std::int32_t>(value);
    }
}
