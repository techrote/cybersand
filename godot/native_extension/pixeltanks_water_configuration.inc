// Construction-option parity with cyber_prepared_liquid_world.hpp on cumulative 009.
// This adapter only configures a fresh MechanicalTerrain World; it never edits a
// live solver, converts inventory, or changes native Water transport.
// Called before World construction/retirement so every refusal is transactional.
namespace {
void configure_pixeltanks_water(cybersand::WorldConfig& configuration,
        const Dictionary& options, bool workbench, Vector2i extent) {
    auto* config = &configuration;
        if (options.has("pressure_gas_compartment_capacity") &&
            options["pressure_gas_compartment_capacity"].get_type() != Variant::INT)
            throw std::invalid_argument("Pressure gas capacity must be a signed integer");
        const auto gas_capacity = static_cast<std::int64_t>(
            options.get("pressure_gas_compartment_capacity", std::int64_t{1024}));
        if (gas_capacity != 1024 && gas_capacity != 2048)
            throw std::invalid_argument("Unsupported pressure gas capacity (1024 or 2048)");
        const auto destination_water = config->liquid_solver_policy.assignment(static_cast<std::uint16_t>(cybersand::Material::Water));
        const bool destination_pressure = destination_water &&
            destination_water->family == cybersand::LiquidSolverFamily::PressureFlowV1;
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
        config->pressure_bulk_transport = destination_pressure &&
            static_cast<bool>(options.get("pressure_bulk_transport", false));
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
                const auto per_chunk = static_cast<std::size_t>(config->chunk_size / kFineCore);
                config->active_core_capacity = std::max(config->active_core_capacity,
                    static_cast<std::size_t>(halo_columns) * per_chunk * static_cast<std::size_t>(halo_rows) * per_chunk);
            } else {
                // Never inherit a previous build's fine geometry.
                config->scheduling_core_size = cybersand::WorldConfig{}.scheduling_core_size;
            }
        }
        config->ballistic_water = {};
        config->inertial_signed_vertical = false;
        for (const char* key : {"workbench_ballistic", "workbench_inertial_signed", "workbench_face_release",
                                "workbench_wave_flow"}) {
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
        if (options.has("workbench_wave_flow")) {
            const bool requested = options["workbench_wave_flow"];
            if (options.has("wave_flow") && static_cast<bool>(options["wave_flow"]) != requested)
                throw std::invalid_argument("Conflicting diagnostic and Workbench Wave selection");
            config->wave_flow.enabled = requested;
        }
        // This fresh mechanical constructor has no authored transport table.
        // Preserve World's existing refusal of custom transport under Wave.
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

}
} // namespace
