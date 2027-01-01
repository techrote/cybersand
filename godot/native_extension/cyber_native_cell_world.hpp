#pragma once

#include "cybersand/layer_wear.hpp"
#include "cybersand/layer_ownership.hpp"
#include "cybersand/render_snapshot.hpp"
#include "cyber_object_shard_lab.hpp"
#include "cybersand/world.hpp"
#include "cybersand/mechanical_terrain.hpp"
#include "../../native/experiments/terramechanics/lab.hpp"
#include "cybersand/hydromechanics.hpp"
#include "cybersand/prepared_world.hpp"
#include "cybersand/granular_contact_response.hpp"
#include "cybersand/pixelboat_compartments.hpp"
#include <limits>
#include <godot_cpp/variant/packed_float64_array.hpp>

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/classes/ref.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <godot_cpp/variant/packed_float32_array.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>
#include <godot_cpp/variant/packed_int64_array.hpp>
#include <godot_cpp/variant/string.hpp>
#include <godot_cpp/variant/vector2.hpp>
#include <godot_cpp/variant/vector2i.hpp>
#include <godot_cpp/variant/rect2i.hpp>

#include <algorithm>
#include <array>
#include <optional>
#include <span>
#include <cstdint>
#include <memory>
#include <thread>
#include <vector>

namespace m5_debris::world_v2 {
struct OwnerContactRequest;
struct OwnerContactDecision;
struct SleepLoadReceipt;
}

namespace godot {
struct ObjectShardM5State;

class CyberNativeCellWorld final : public RefCounted {
    GDCLASS(CyberNativeCellWorld, RefCounted)

public:
    static constexpr std::int32_t kWorldWidth = 1024;
    static constexpr std::int32_t kWorldHeight = 1024;
    static constexpr std::int32_t kProtectedCurrentRuleRadius = 2;
    static constexpr std::int32_t kInputStride = 11;
    static constexpr std::int32_t kResultStride = 9;
    explicit CyberNativeCellWorld(bool gameplay_water = false);
    [[nodiscard]] static Ref<CyberNativeCellWorld> create_gameplay_world();
    [[nodiscard]] static Ref<CyberNativeCellWorld> create_material_primitives_world(
        bool gameplay_water, bool wetting, int mechanisms, bool profiles);
    ~CyberNativeCellWorld() override;

    [[nodiscard]] static std::int64_t auto_worker_threads(std::int64_t logical_threads, std::int64_t physical_cores = 0);
    // 0 where the platform does not report its cores.
    [[nodiscard]] static std::int64_t physical_core_count();
    [[nodiscard]] static std::int64_t logical_processor_count();
    // Short owner-thread polls; does not advance or access any World.
    static void precise_delay_usec(std::int64_t usec);

    // Value-only classification of detached published pixels, with no World
    // access or simulation work. Empty result means no usable certificate.
    [[nodiscard]] static PackedInt32Array presentation_particle_bounds(
        const PackedByteArray& cells, Vector2i extent, std::int64_t channels);
    // Every material that can be part of a loose piece, in order of its number.
    [[nodiscard]] static PackedInt32Array structural_materials();
    [[nodiscard]] static PackedByteArray presentation_material_domain(
        const PackedByteArray& cells, Vector2i extent, std::int64_t channels);

    [[nodiscard]] static Dictionary gameplay_water_options();
    bool reset_demo_world(bool gameplay_water = false);
    [[nodiscard]] Dictionary get_default_demo_identity() const;
    [[nodiscard]] bool simulation_tick();
    // One native-issued bounded interval; the caller remains the exclusive
    // native owner. Every returned value is detached from native authority.
    [[nodiscard]] Dictionary mechanical_owner_bind(const Dictionary& request);
    [[nodiscard]] Dictionary mechanical_owner_retire(const Dictionary& request);
    [[nodiscard]] Dictionary mechanical_interval_begin(const Dictionary& request);
    [[nodiscard]] Dictionary mechanical_segment_prepare(const Dictionary& request, int mode = 0);
    [[nodiscard]] Dictionary mechanical_segment_constrain(const Dictionary& identity, const Array& poses, const Array& compact=Array());
    [[nodiscard]] Dictionary mechanical_segment_commit(const Dictionary& identity,
        const Array& poses, const Dictionary& workbench_sample = Dictionary());
    [[nodiscard]] bool mechanical_async_submit(const Dictionary& request);
    [[nodiscard]] bool mechanical_async_ready() const;
    [[nodiscard]] Dictionary mechanical_interval_complete(const Dictionary& request);
    [[nodiscard]] Dictionary mechanical_interval_cancel(const Dictionary& request);
    [[nodiscard]] Dictionary mechanical_interval_status(bool include_readback = true) const;
    // Optional same-World native operations, worker exclusive and value-only.
    [[nodiscard]] Dictionary object_shard_attach(Rect2i bounds, std::int64_t compact_slots=4, std::int64_t body_slots=16);
    [[nodiscard]] Dictionary object_shard_attach_original_fixture(Rect2i bounds, Vector2i origin,
        const Array& cells, std::int64_t material, double angle, double vx, double vy, double omega);
    [[nodiscard]] Dictionary object_shard_status() const;
    [[nodiscard]] Dictionary object_shard_metrics() const;
    void set_wave_task_timings(bool enabled);
    [[nodiscard]] Dictionary object_shard_sync_snapshot();
    [[nodiscard]] Dictionary object_shard_pending_snapshot();
    [[nodiscard]] Dictionary object_shard_presentation_snapshot();
    // Cells of each named material in the World now, from its own ledger.
    [[nodiscard]] PackedInt64Array get_material_counts(const PackedInt32Array& materials) const;
    [[nodiscard]] Array object_shard_loose_specks(int limit) const;
    [[nodiscard]] int object_shard_blast_pieces(const Vector2& at, float radius);
    // Main-thread reads of the physics server itself, shape by shape.
    [[nodiscard]] static bool body_shapes_match(const RID& body, const PackedInt32Array& rectangles);
    [[nodiscard]] static std::int64_t bodies_shapes_mismatch(const Array& bodies, const Array& covers);
    [[nodiscard]] static PackedByteArray material_patch_pixels(
        const PackedByteArray& before, const PackedByteArray& payload,
        const PackedInt32Array& rectangles, std::int32_t width);
    [[nodiscard]] static PackedByteArray material_span_pack(
        const PackedByteArray& pixels, const PackedByteArray& retained,
        const PackedInt32Array& rectangles, std::int32_t width, std::int32_t channels);
    [[nodiscard]] static Array body_configuration(const RID& body, Object* node);
    [[nodiscard]] static Dictionary terrain_changes(const Array& chunks, const Array& standing, int maximum);
    [[nodiscard]] static Dictionary roster_read(const Array& members, const RID& space, const Dictionary& known, std::int64_t maximum_shapes);
    [[nodiscard]] static PackedInt32Array pile_contacts(const PackedFloat32Array& boxes, const PackedFloat32Array& fixed, double reach);
    [[nodiscard]] Dictionary object_shard_snapshot(bool include_world = true, bool full_evidence = true);
    [[nodiscard]] Dictionary object_shard_workbench_action(const Dictionary& request);
    // Worker-only native edits and exact payload inspections in this SAME World.
    [[nodiscard]] Dictionary object_shard_remove_supports(const Dictionary& request);
    [[nodiscard]] Dictionary object_shard_edit_cell(Vector2i cell, std::int64_t material,
        std::int64_t state_a, std::int64_t state_b, std::int64_t temperature);
    [[nodiscard]] Dictionary object_shard_inspect_cell(Vector2i cell) const;
    [[nodiscard]] Dictionary object_shard_prepare_foreground(Vector2i origin, Vector2i extent, std::int64_t material);
    [[nodiscard]] Dictionary object_shard_prepare_next();
    [[nodiscard]] Dictionary object_shard_cancel_precommit(const Dictionary& request);
    [[nodiscard]] Dictionary object_shard_acknowledge(const Dictionary& receipt);
    [[nodiscard]] Dictionary object_shard_accept_motion(const Array& poses);
    [[nodiscard]] Dictionary object_shard_constrain_motion(const Array& poses, const String& policy,
        const Array& owner_ids = Array());
    [[nodiscard]] Dictionary object_shard_accept_workbench_motion(const Array& poses,
        const PackedFloat64Array& states, const PackedFloat64Array& geometry, const Array& bodies,
        std::int64_t session, std::int64_t epoch);
    [[nodiscard]] Dictionary object_shard_erase_shard(const Dictionary& receipt);
    [[nodiscard]] Dictionary object_shard_ignite_shard(std::int64_t id,
        std::int64_t generation, std::int64_t cell);
    [[nodiscard]] bool object_shard_retire();
    // Experimental Main-only physical observation. No caller-made receipt.
    [[nodiscard]] Dictionary object_shard_m5_action(const String& operation,
        const Dictionary& identity, Object* source_body, const Array& terrain_nodes,
        bool full_evidence = true);
    [[nodiscard]] Dictionary object_shard_m5_status() const;
    // M5-TOWER-CONTINUATION-006: opt-in jam arrest (default off).
    [[nodiscard]] Dictionary object_shard_set_debris_sleep(bool enabled);
    // OBJECTSHARD-M5-SLEEP-LOAD-TRANSMISSION-001: what sleeping rubble does with
    // the gravity it skips. 0 off (legacy #1051), 1 wake support, 2 rest-aware.
    [[nodiscard]] Dictionary object_shard_set_debris_sleep_load(int mode);
    [[nodiscard]] Dictionary object_shard_debris_sleep_load_status(bool full = false) const;
    [[nodiscard]] Dictionary object_shard_set_contact_arrest(bool enabled, double restitution);
    [[nodiscard]] bool object_shard_set_geometry_pace(int ticks, bool together = false);
    [[nodiscard]] bool object_shard_keep_sides(bool enabled);
    [[nodiscard]] bool object_shard_set_vent(bool enabled);
    [[nodiscard]] PackedInt64Array object_shard_answers() const;
    [[nodiscard]] bool object_shard_set_motion_share(int steps);
    [[nodiscard]] bool object_shard_set_speck_pace(int ticks);
    bool object_shard_set_strength(bool on);
    bool object_shard_set_structure(const Dictionary& doc);
    bool object_shard_cut_join(const String& id);
    bool object_shard_impact(int x,int y,double speed,double mass);
    [[nodiscard]] Dictionary object_shard_structure_at(int x,int y) const;
    // For the next attachment: whatever is drawn stands until it is touched.
    void object_shard_drawing_stands(bool on) {drawing_stands_=on;}
    bool drawing_stands_=false;
    PackedInt32Array object_shard_fractures(int most);
    [[nodiscard]] Array object_shard_fixed_cells(const Array& cells) const;
    [[nodiscard]] bool object_shard_set_survey_share(std::int64_t cells);
    [[nodiscard]] PackedInt32Array object_shard_terrain_since(std::int64_t version) const;
    [[nodiscard]] static PackedInt32Array cover_lost(const PackedInt32Array& before, const PackedInt32Array& after, const Transform2D& pose, const PackedFloat32Array& boxes);
    [[nodiscard]] static bool outline_match(const RID& body, const PackedFloat32Array& placed);
    static PackedFloat32Array outline_install(const RID& body, const PackedFloat32Array& placed, const PackedInt32Array& rectangles);
    static PackedInt32Array cover_install(const RID& body, const PackedInt32Array& placed, const PackedInt32Array& rectangles);
    static void cover_drop(const RID& body);
    void object_shard_strike(Vector2 at, double weight);
    [[nodiscard]] bool object_shard_set_burst(double heat);
    [[nodiscard]] PackedInt32Array object_shard_bursts(int most);
    // Back walls: how the drawn layers behind Play wear as Play breaks. A slot a layer.
    [[nodiscard]] bool layer_ownership_begin(const Vector2i& extent, const PackedInt32Array& keep, const PackedInt32Array& rooms);
    [[nodiscard]] Dictionary layer_ownership_map(const Array& rows);
    void layer_ownership_end();
    [[nodiscard]] bool layer_wear_begin(int slot, const Vector2i& extent, const PackedByteArray& layer, const PackedInt32Array& keep, const Array& behind);
    void layer_wear_hit(const Vector2& at, double radius);
    [[nodiscard]] Array layer_wear_step(int slot, int most);
    void layer_wear_end();
    Dictionary object_shard_strain() const;
    double object_shard_strain_at(Vector2i at) const;
    [[nodiscard]] bool set_swift_fall(int material, int fall, int level);
    [[nodiscard]] bool set_head_flow(int material, int readiness);
    [[nodiscard]] bool set_growth_fall(int every_ticks);
    [[nodiscard]] bool set_wave_settling(int after_ticks);
    [[nodiscard]] bool set_growth_anchor(const Vector2i& extent, const PackedByteArray& cells);
    [[nodiscard]] bool object_shard_set_rubble_keep(int crushed, int shed, int cut);
    [[nodiscard]] bool object_shard_set_shed_limit(int cells);
    [[nodiscard]] bool object_shard_set_crumble_limit(int cells);
    // OBJECTSHARD-RECIPROCAL-SUPPORT-001: 0 off, 1 shadow, 2 deliver (default 0).
    [[nodiscard]] Dictionary object_shard_set_support_reaction(int mode);
    [[nodiscard]] Dictionary object_shard_support_reaction_status(bool full = false) const;
    // OBJECTSHARD-SHARED-WEDGE-001: 0 off (default), 1 on.
    [[nodiscard]] Dictionary object_shard_set_shared_wedge(int mode);
    // OBJECTSHARD-SUPPORTED-REST-001: 0 off (default), 1 rest certificates.
    [[nodiscard]] Dictionary object_shard_set_supported_rest(int mode);
    [[nodiscard]] Dictionary object_shard_supported_rest_status(bool full = false) const;
    [[nodiscard]] Dictionary object_shard_sealed_weight_shadow_pair(const Dictionary& identity, std::int64_t cargo, std::int64_t receiver) const;
    [[nodiscard]] Dictionary object_shard_shared_wedge_status() const;
    // OBJECTSHARD-P1-RUBBLE-COUPLING-001: 0 off (default), 1 rubble pair exchange.
    [[nodiscard]] Dictionary object_shard_set_rubble_coupling(int mode);
    [[nodiscard]] Dictionary object_shard_rubble_coupling_status(bool full = false) const;
    [[nodiscard]] Dictionary object_shard_set_rubble_transit(int mode, double segment_seconds);
    [[nodiscard]] Dictionary object_shard_rubble_transit_status(bool full = false) const;
    // Exact compact frontier for an opt-in contact arrest: the resource's actual
    // transform and the native observation serial it belongs to.
    void object_shard_m5_seed_compact_frontier(std::size_t slot, bool previous_only = false);
    [[nodiscard]] Dictionary object_shard_m5_presentation_status(bool include_motion = false) const;
    [[nodiscard]] bool has_failed() const;
    [[nodiscard]] bool published_failure() const;
    [[nodiscard]] std::int64_t get_attempted_tick_index() const;
    void emit_disc(std::int64_t centre_x, std::int64_t centre_y,
                   std::int64_t radius, std::int64_t material_id,
                   std::int64_t emission_flags = 0);
    void paint_disc(std::int64_t centre_x, std::int64_t centre_y,
                    std::int64_t radius, std::int64_t material_id,
                    std::int64_t emission_flags = 0);
    // Synchronous player playground only; the exclusive owner fences lifecycle
    // and input leases before invoking this bounded native material operation.
    [[nodiscard]] Dictionary apply_player_material_field(Vector2i center, Vector2 direction,
        std::int64_t material_id, std::int64_t mode, std::int64_t phase);

    void prepare_rigid_body_coupling(const PackedFloat32Array& states,
                                     bool resolve_overlaps = true);
    [[nodiscard]] PackedFloat32Array rigid_body_results() const;

    [[nodiscard]] std::int64_t material_at(std::int64_t x, std::int64_t y) const;
    // Authoritative stored identity, without the transient rigid-body overlay.
    // Editing callers must still check rigid_body_id_at before mutating a cell.
    [[nodiscard]] std::int64_t stored_material_at(std::int64_t x, std::int64_t y) const;
    // Material ID with the authored look in the next byte; equal to the ID for a plain cell.
    [[nodiscard]] std::int64_t stored_paint_value_at(std::int64_t x, std::int64_t y) const;
    [[nodiscard]] std::int64_t get_finish_revision() const;
    [[nodiscard]] PackedByteArray copy_finish_plane() const;
    PackedByteArray refresh_finish_plane();
    void count_physics(bool on);
    // Exclusive owner only. Copies at most 4096 stored IDs after the same
    // ordered protection checks as PAINT; no native storage escapes.
    [[nodiscard]] Dictionary capture_stored_material_slice(Rect2i region,
        std::int64_t first, std::int64_t maximum_cells, const Array& protected_regions,
        const PackedInt32Array& source_allowed) const;
    [[nodiscard]] std::int64_t rigid_body_id_at(std::int64_t x, std::int64_t y) const;
    // Exclusive Workbench owner only. A bounded, versioned value-in/value-out slice.
    [[nodiscard]] Dictionary paint_authoring_slice_v1(const Dictionary& request);
    [[nodiscard]] bool box_collides(Vector2 origin, Vector2 size) const;
    [[nodiscard]] bool character_box_collides(Vector2 origin, Vector2 size, std::int64_t mode) const;
    [[nodiscard]] std::int64_t character_disturb_granular(
        Vector2 origin, Vector2 size, double impact_speed);
    [[nodiscard]] PackedByteArray get_cells() const;
    [[nodiscard]] PackedInt32Array get_cells16() const;
    [[nodiscard]] Dictionary take_render_snapshot(bool force_full = false, bool wide = false);
    [[nodiscard]] PackedInt32Array get_hard_surface_rectangles() const;
    [[nodiscard]] PackedInt32Array get_hard_surface_chunk_rectangles() const;

    void set_interest_center(Vector2i world_cell);
    std::int64_t set_workbench_regions(const Array& regions);
    [[nodiscard]] std::int64_t applied_workbench_cells() const;
    [[nodiscard]] bool applied_workbench_cell(Vector2i point) const;
    void set_simulation_window(Vector2i view_origin, Vector2i view_size,
                               std::int64_t horizontal_buffer,
                               std::int64_t vertical_buffer);
    void set_simulation_window_enabled(bool enabled);
    [[nodiscard]] bool get_simulation_window_enabled() const;
    void set_cadence_lod_enabled(bool enabled);
    [[nodiscard]] bool get_cadence_lod_enabled() const;
    void set_liquid_surface_adhesion_enabled(bool enabled);
    // Native-owned opt-in settings; WorldConfig preserves replacement custody.
    bool set_sand_wetting_enabled(bool enabled);
    [[nodiscard]] bool get_sand_wetting_enabled() const;
    // Optional absorption mechanisms; invalid masks refuse without changing state.
    bool set_absorption_mechanisms(int mechanisms);
    [[nodiscard]] int get_absorption_mechanisms() const;
    bool set_behaviour_primitives_enabled(bool enabled);
    [[nodiscard]] bool get_behaviour_primitives_enabled() const;
    [[nodiscard]] Dictionary get_material_primitives_configuration() const;
    [[nodiscard]] bool get_liquid_surface_adhesion_enabled() const;

    [[nodiscard]] std::int64_t get_revision() const;
    [[nodiscard]] std::int64_t get_hard_surface_revision() const;
    [[nodiscard]] std::int64_t get_tick_index() const;
    [[nodiscard]] std::int64_t get_moves_last_tick() const;
    [[nodiscard]] std::int64_t get_scanned_last_tick() const;
    [[nodiscard]] std::int64_t get_dormant_cells_skipped_last_tick() const;
    [[nodiscard]] std::int64_t get_active_blocks_last_tick() const;
    [[nodiscard]] std::int64_t get_eligible_blocks_last_tick() const;
    [[nodiscard]] std::int64_t get_adaptive_block_stride_last_tick() const;
    [[nodiscard]] std::int64_t get_deferred_blocks_last_tick() const;
    [[nodiscard]] std::int64_t get_frozen_blocks_last_tick() const;
    [[nodiscard]] std::int64_t get_scheduler_jobs_last_tick() const;
    [[nodiscard]] std::int64_t get_scheduler_parallel_phases_last_tick() const;
    [[nodiscard]] std::int64_t get_sparse_flight_moves_last_tick() const;
    [[nodiscard]] std::int64_t get_rigid_body_contacts_last_tick() const;
    [[nodiscard]] std::int64_t get_rigid_body_displaced_last_tick() const;
    [[nodiscard]] std::int64_t get_rigid_body_unresolved_last_tick() const;
    [[nodiscard]] double get_simulation_time_ms() const;
    [[nodiscard]] std::int64_t get_worker_threads() const;
    [[nodiscard]] String get_backend_name() const;
    bool prepare_workbench_coupling(const PackedFloat64Array& states, const PackedFloat64Array& geometry,
        const Array& bodies, std::int64_t session, std::int64_t epoch, bool resolve_overlaps);
    [[nodiscard]] Dictionary workbench_coupling_results() const;
    [[nodiscard]] String get_last_tick_error() const;
    [[nodiscard]] Dictionary get_pixelboat_flooding_state() const;
    [[nodiscard]] Dictionary restore_pixelboat_flooding_state(const Dictionary& saved);
    [[nodiscard]] Dictionary get_water_experiment_policy() const;
    // Copied experimental construction, quantity and worker diagnostics. The
    // caller is the exclusive World owner, between ticks.
    [[nodiscard]] Dictionary get_wave_flow_status() const;
    [[nodiscard]] Dictionary inspect_wave_flow_cell(Vector2i point) const;
    // PIXELBOATS-001 generic bounded Water actuator. Exclusive owner commands
    // and semantic-tick application; configuration never crosses a World reset.
    [[nodiscard]] Dictionary set_water_driver(const Dictionary& settings);
    [[nodiscard]] Dictionary get_water_driver() const;
    void water_driver_before_tick();
    // The Wave law of the running World, changed between ticks by its owner. Water,
    // motion and parcels stay. `options` name a whole law, read exactly as a prepared
    // World reads them. "" when done, else why not, with nothing changed.
    String retune_wave(const Dictionary& options);
    // The same, reached over `ticks` ticks of the World: one step before each tick, so a
    // paused World waits and a single step moves one. A later change replaces a ramp.
    String ramp_wave(const Dictionary& options, std::int64_t ticks);
    // What distance detail measures from: x, y, width, height of up to 32 rectangles.
    bool set_wave_view(const PackedInt64Array& rects);
    [[nodiscard]] bool wave_detail() const;
    // x, y, tier of every chunk of awake Water: 0 near, 1 coarse, 2 far.
    [[nodiscard]] PackedInt32Array get_wave_tiers() const;
    // Pure functions over the same options. What they do not name they leave alone.
    [[nodiscard]] static Dictionary shape_wave_options(const Dictionary& base, const Dictionary& character);
    [[nodiscard]] static Dictionary blend_wave_options(const Dictionary& from, const Dictionary& to, std::int64_t thousandths);
    [[nodiscard]] Dictionary capture_pixelboats_checkpoint() const;
    // Applied LCB-001 liquid solver policy receipt of the live World. The
    // generation counts committed World replacements; refusals never advance it.
    [[nodiscard]] Dictionary get_liquid_solver_policy() const;
    [[nodiscard]] std::int64_t get_liquid_policy_session_generation() const;
    // MAT-AUDITION-LIVE-001. Exclusive native owner only, between ticks; all
    // dictionaries are copied values and never expose mutable World storage.
    [[nodiscard]] Dictionary get_material_audition_state() const;
    [[nodiscard]] Dictionary apply_material_audition(const Dictionary& request);
    [[nodiscard]] static Dictionary liquid_policy_receipt(
        const cybersand::LiquidSolverPolicy& policy, std::int64_t session_generation,
        const cybersand::World* actual = nullptr);
    bool water_experiment_fill_rect(Vector2i origin, Vector2i size,
                                    std::int64_t normalized_mass,
                                    std::int64_t coherence);
    bool water_experiment_erase_rect(Vector2i origin, Vector2i size);
    [[nodiscard]] Dictionary water_experiment_observation(
        Vector2i origin, Vector2i size) const;
    [[nodiscard]] Dictionary inspect_material_census(std::int64_t maximum_cells) const;
    // LCB-001 pressure_flow_v1 (#200) inspection. Serialized owner-only reads of
    // immutable values; nothing exposes live World storage.
    [[nodiscard]] String get_physical_state_hash() const;
    [[nodiscard]] std::int64_t get_physical_state_hash_version() const;
    [[nodiscard]] std::int64_t get_physical_state_format_version() const;
    [[nodiscard]] Dictionary inspect_inertial_cell(Vector2i point) const;
    [[nodiscard]] Dictionary inspect_gas_compartments() const;
    [[nodiscard]] Dictionary inspect_pressure_cell(Vector2i point) const;
    [[nodiscard]] Dictionary get_pressure_flow_ledger() const;
    // Exclusive-owner diagnostic observations. Unknown projection IDs return
    // no hash; optimization counters/budgets use exact unsigned decimal strings.
    [[nodiscard]] String get_liquid_comparison_hash(std::int64_t projection_id) const;
    [[nodiscard]] Dictionary inspect_pressure_optimization() const;
    // Run receipt: binds the applied policy and every World execution input with
    // the caller's setup identity into one SHA-256 receipt hash.
    [[nodiscard]] Dictionary get_liquid_run_receipt(const Dictionary& setup) const;
    // Typed native v1 construction values, copied at the exclusive owner boundary.
    [[nodiscard]] Dictionary get_applied_liquid_construction_receipt() const;
    [[nodiscard]] Dictionary get_liquid_construction_attempt() const;
    // Isolated fresh-world experiment API. Called only by the exclusive owner.
    bool diagnostic_reset(const Dictionary& options);
    // Ordinary Workbench, at a completed boundary on its exclusive owner.
    // Uses the existing cell authority; no diagnostic reset or second World.
    [[nodiscard]] bool prepare_workbench_tracked_terrain();
    [[nodiscard]] PackedByteArray workbench_track_surface_crop(Vector2i origin, Vector2i size) const;
    [[nodiscard]] PackedInt32Array workbench_track_surface_crop16(Vector2i origin, Vector2i size) const;
    [[nodiscard]] Dictionary mechanical_terrain_command(const Dictionary& request);
    [[nodiscard]] bool mechanical_terramechanics_configure(Vector2i origin, Vector2i size);
    [[nodiscard]] bool mechanical_terramechanics_configure_profile(Vector2i origin, Vector2i size, bool consolidated_shear);
    [[nodiscard]] bool mechanical_terramechanics_configure_experiment(Vector2i origin, Vector2i size, bool consolidated_shear, bool pressure_consolidation);
    [[nodiscard]] bool mechanical_terramechanics_configure_pressure_profiles(Vector2i origin, Vector2i size, bool consolidated_shear, bool pressure_consolidation, bool distributed_pressure, bool gravity_bounded_berms);
    [[nodiscard]] bool mechanical_terramechanics_configure_bearing_profile(Vector2i origin, Vector2i size, bool consolidated_shear, bool pressure_consolidation, bool distributed_pressure, bool gravity_bounded_berms, bool bearing_redistribution);
    [[nodiscard]] Dictionary mechanical_terramechanics_step(const PackedFloat64Array& rows,
                                                          std::int64_t expected_tick, bool unloaded);
    [[nodiscard]] Dictionary mechanical_terramechanics_fleet_step(const PackedFloat64Array& rows,
        std::int64_t expected_tick, bool tools_idle);
    [[nodiscard]] PackedByteArray mechanical_terramechanics_save() const;
    [[nodiscard]] bool mechanical_terramechanics_restore(const PackedByteArray& bytes);
    [[nodiscard]] Dictionary mechanical_terrain_snapshot(Vector2i origin, Vector2i size) const;
    [[nodiscard]] Dictionary mechanical_terrain_probe(Vector2 from, Vector2 to) const;
    [[nodiscard]] Dictionary mechanical_cargo_state() const;
    [[nodiscard]] bool mechanical_restore_cargo(const Dictionary& state);
    [[nodiscard]] bool mechanical_refresh_coupling();
    [[nodiscard]] bool mechanical_prepare_occupancy(const PackedFloat64Array& states,
        const PackedFloat64Array& geometry, const Array& owners, std::int64_t session,
        std::int64_t epoch);
    bool diagnostic_fill_rect(Vector2i origin, Vector2i size, std::int64_t material,
                              std::int64_t state_b = 0);
    // Serialized diagnostic-only relocation through World::relocate_stored_cell.
    // Hard-surface sources are rejected so this helper cannot bypass collider ownership.
    bool diagnostic_relocate_cell(Vector2i from, Vector2i to);
    [[nodiscard]] Dictionary diagnostic_snapshot(Vector2i origin, Vector2i size,
                                                  bool include_histogram = false) const;
    [[nodiscard]] Array diagnostic_body_metrics() const;
    [[nodiscard]] std::int64_t get_tick_failure_count() const;
    // WCX/BW-001 experimental Water spray (adapter launch law over the native
    // ballistic_water_v1 owner). Exclusive owner only, between ticks.
    [[nodiscard]] Dictionary set_water_spray(const Dictionary& settings);
    [[nodiscard]] Dictionary get_water_spray() const;
    void water_spray_before_tick();
    [[nodiscard]] String inject_water_parcel(Vector2 position, Vector2 velocity_cells_per_tick, std::int64_t quantity);
    [[nodiscard]] PackedFloat64Array inspect_ballistic_parcels(std::int64_t maximum) const;

protected:
    static void _bind_methods();

private:
    [[nodiscard]] Dictionary object_shard_attach_impl(Rect2i bounds,
        std::optional<cybersand::object_shard::OriginalInitialFixture> original, std::int64_t compact_slots=4,
        std::int64_t body_slots=16);
    CyberNativeCellWorld(bool gameplay_water, bool wetting, std::uint8_t mechanisms, bool profiles);
    // The demo adapter exchanges owned byte arrays, never native pointers.
    // Both adapters must be called by the same exclusive tick-boundary owner.
    friend class CyberDemoBridge;

    enum class MechanicalPhase : std::uint8_t {
        Idle, Ready, Prepared, Constraint, AwaitingNativeTick, Complete, Cancelled, Partial, Held, Retired
    };
    struct MechanicalMaterialOwner {
        std::uint64_t session{}, id{}, generation{}, material_revision{}, geometry_revision{};
    };
    struct SegmentFrontier {
        std::array<cybersand::object_shard::PoseSample, cybersand::object_shard::OwnerReadback::kBodySlots> poses{};
        std::size_t count{};
        std::uint64_t revision{};
        bool operator==(const SegmentFrontier&) const = default;
    };
    [[nodiscard]] bool segment_frontier(SegmentFrontier&) const;
    struct MechanicalInterval {
        MechanicalPhase phase{MechanicalPhase::Idle};
        std::thread::id owner{};
        std::uint64_t lease_sequence{}, native_lease{}, interval_id{}, generation{};
        std::uint64_t native_generation{}, shard_session{}, world_incarnation{}, native_tick{};
        std::uint64_t initial_physics_step{}, physics_step{}, prepared_revision{}, prepared_material_revision{};
        std::uint64_t initial_revision{}, initial_material_revision{};
        std::array<MechanicalMaterialOwner, cybersand::object_shard::kMaximumShards> initial_material_owners{};
        std::size_t initial_material_owner_count{};
        std::uint32_t segment_count{}, completed_segments{}, committed_native_operations{};
        double interval_delta{}, consumed_delta{}, prepared_delta{};
        bool bound{}, material_effects_committed{}, occupancy_committed{}, internal_operation{}, committing_tick{};
        bool material_frontier_recorded{};
        Array prepared_cohort;
        SegmentFrontier frontier;
        bool parallel_segment{}, dispatch_motion{};
        String fault;
    };
    MechanicalInterval mechanical_{};
    [[nodiscard]] bool mechanical_mutation_fenced() const noexcept;
    [[nodiscard]] bool mechanical_owner() const noexcept;
    [[nodiscard]] bool mechanical_world_matches() const;
    [[nodiscard]] bool mechanical_capture_material_frontier();
    [[nodiscard]] bool mechanical_material_changed() const;
    [[nodiscard]] bool mechanical_base_matches(const Dictionary& request) const;
    [[nodiscard]] Dictionary mechanical_identity(bool prepared) const;
    [[nodiscard]] Dictionary mechanical_readback() const;
    [[nodiscard]] Dictionary mechanical_result(bool accepted, const char* reason, bool full = true) const;
    [[nodiscard]] Dictionary mechanical_hold(const char* reason);
    [[nodiscard]] Dictionary object_shard_m5_readback(bool full, bool include_motion) const;

    struct BodyState {
        std::uint16_t id = 0;
        Vector2 center{};
        double rotation = 0.0;
        Vector2 half_size{0.5, 0.5};
        Vector2 velocity{};
        double angular_velocity = 0.0;
        double mass = 1.0;
        std::int32_t sample_serial = 0;
        double inertia = 1, friction = 0, dt = 0;
        Vector2 com{};
        bool valid = false;
    };

    using BodyStates = std::array<BodyState, cybersand::World::kMaximumTransientBodies + 1U>;

    struct BodyObservation {
        Vector2 impulse{};
        // Angular impulse about this occupancy proxy's sampled world centre,
        // in linear-impulse units times one native cell. Workbench combines
        // it with the proxy-to-coherent-COM moment exactly once.
        double impulse_moment = 0.0;
        Vector2 water_overlap_excluded{};
        Vector2 bearing{};
        Vector2 correction{};
        std::uint64_t contacts = 0;
        std::uint64_t displaced = 0;
        std::uint64_t unresolved = 0;
    };
    struct BodyDiagnostic {
        Vector2 displacement{};
        Vector2 boundary{};
        Vector2 bearing{};
        std::uint64_t support_samples = 0;
        std::uint64_t intermediate_caps = 0;
        std::array<std::uint64_t, 4 * cybersand::kMaterialDefinitions.size()> faces{};
    };
    using BodyDiagnostics =
        std::array<BodyDiagnostic, cybersand::World::kMaximumTransientBodies + 1U>;
    std::unique_ptr<BodyDiagnostics> body_diagnostics_;
    bool diagnostic_fixture_ = false;
    bool default_demo_recipe_active_ = false;
    double displacement_gain_ = 0.18;
    double boundary_gain_ = 0.19;
    double contact_gain_ = 0.025;
    double impulse_cap_ = 3.0;
    double density_limit_ = 1.6;
    [[nodiscard]] double density_scale(cybersand::Material material, double minimum = 0.05) const;
    // Wave Body push / Push by amount applied to a Water cell's push on a body;
    // 1 for every other material and for non-Wave Worlds.
    [[nodiscard]] double water_push_scale(cybersand::Material material, std::int32_t x, std::int32_t y) const;

    struct StructuresWorker;
    std::unique_ptr<StructuresWorker> structures_worker_;
    bool structures_in_flight_{};
    bool collect_structures();
    bool mechanical_interval_due(const Dictionary& request) const;
    std::unique_ptr<cybersand::World> world_;
    std::unique_ptr<cybersand::MechanicalTerrain> mechanical_terrain_;
    [[nodiscard]] bool tracked_terrain_access(bool write) const noexcept;
    [[nodiscard]] bool tracked_cargo_loaded() const noexcept;
    void retire_tracked_terrain() noexcept;
    std::unique_ptr<cybersand::terramechanics::TerrainLab> terramechanics_;
    std::uint64_t terramechanics_world_id_ = 0;
    std::int64_t terramechanics_last_tick_ = -1;
    [[nodiscard]] bool terramechanics_ready() const noexcept;
    std::int64_t mechanical_last_request_ = 0;
    bool mechanical_cargo_import_allowed_ = false;
    // Destroy before any World replacement. Never owns or ticks another World.
    bool debris_sleep_requested_{};
    // Optional sleeping-load delivery (default off; see object_shard_m5_sleep_load.inc).
    enum class SleepLoadMode : int { Off = 0, Wake = 1, Rest = 2 };
    SleepLoadMode sleep_load_mode_{SleepLoadMode::Off};
    struct SleepLoadApplied {
        RID resource;
        std::uint64_t object{};
        std::uint32_t compact_slot{UINT32_MAX};
        std::uint16_t mask{};
        // Inputs of the delivered contribution; re-set only when these change.
        std::uint32_t count{};
        std::int64_t sum_x2{};
        double com_x{}, interval_delta{};
        double force{}, torque{};
        // Backend constant load before this contribution and the exact value
        // written with it. Single precision would otherwise leave a residue
        // after add/subtract cycles; another writer is detected and composed.
        Vector2 base_force, written_force;
        real_t base_torque{}, written_torque{};
    };
    struct SleepLoadStats {
        std::uint64_t receipts{}, stale_receipts{}, delivered_rows{}, delivered_carriers{}, unattributed_carriers{};
        std::uint64_t static_carriers{}, wake_impulses{}, force_updates{}, force_releases{}, dropped_records{};
        std::uint64_t last_tick{}, last_skipped{}, last_unresolved{}, last_refused_rows{}, last_ns{}, total_ns{};
        std::uint64_t displacement_wakes{}, tolerated_motion{};
        std::uint64_t fast_first_wakes{}, anchor_prunes{}, anchor_overflows{}, anchor_peak{}, failure_releases{};
        std::uint64_t foreign_rebases{}, fall_wakes{};
        double last_impulse{}, last_moment{};
    } sleep_load_stats_{};
    // Covers NativeBoundary::maximum_owners (static_assert in object_shard_m5_sleep_load.inc).
    std::array<SleepLoadApplied, cybersand::object_shard::OwnerReadback::kBodySlots+cybersand::object_shard::kMicrofragmentSlots> sleep_load_applied_{};
    std::size_t sleep_load_applied_count_{};
    struct SleepLoadAnchor { RID resource; std::uint16_t mask{}; Transform2D transform; };
    std::array<SleepLoadAnchor, cybersand::object_shard::OwnerReadback::kBodySlots+cybersand::object_shard::kMicrofragmentSlots> sleep_load_anchors_{};
    std::size_t sleep_load_anchor_count_{};
    [[nodiscard]] bool object_shard_m5_debris_edit_boundary();
    void object_shard_m5_stage_sleep_load_impulses();
    void object_shard_m5_sleep_load_prune_anchors();
    [[nodiscard]] bool object_shard_m5_sleep_load_support_moving(std::uint16_t mask, const RID& resource,
        const Transform2D& transform, double vx, double vy, double angular, double reach, bool legacy_moving);
    void object_shard_m5_apply_sleep_load();
    void object_shard_m5_release_sleep_load() noexcept;
    bool object_shard_m5_release_sleep_load_record(const SleepLoadApplied& record) noexcept;
    [[nodiscard]] bool object_shard_m5_sleep_load_receipt_current(
        const m5_debris::world_v2::SleepLoadReceipt& receipt) const;
    Ref<CyberObjectShardLab> shard_lab_;
    cybersand::LayerOwnership layer_ownership_;
    std::array<cybersand::LayerWear, 3> layer_wear_;
    std::unique_ptr<ObjectShardM5State> object_shard_m5_;
    // Internal actual selected-owner readback; never bound as a caller receipt API.
    [[nodiscard]] Dictionary object_shard_m5_accept_motion(const Array& poses);
    [[nodiscard]] bool object_shard_m5_contact_readback(const Array& rows,
        std::span<cybersand::object_shard::MicrofragmentObservation> output,std::size_t& count);
    [[nodiscard]] bool object_shard_m5_publish_motion_claims();
    [[nodiscard]] bool object_shard_m5_bind_native_contacts(const Dictionary& identity);
    [[nodiscard]] bool object_shard_m5_prepare_native_contacts();
    [[nodiscard]] bool object_shard_m5_apply_native_contacts();
    [[nodiscard]] m5_debris::world_v2::OwnerContactDecision object_shard_m5_resolve_native_contact(
        const m5_debris::world_v2::OwnerContactRequest& request) noexcept;
    [[nodiscard]] bool object_shard_m5_commit_native_contact(
        const m5_debris::world_v2::OwnerContactRequest& request,
        const m5_debris::world_v2::OwnerContactDecision& decision) noexcept;
    [[nodiscard]] Dictionary object_shard_m5_native_contact_status(bool full) const;
    std::thread::id shard_owner_thread_{};
    bool shard_quarantined_{};
    std::vector<std::uint16_t> shard_gcr_mask_;
    std::vector<cybersand::World::TransientCompositionCell> shard_gcr_cells_;
    [[nodiscard]] bool shard_owner() const noexcept {
        return world_ && shard_lab_.is_valid() && shard_lab_->coordinator_ &&
            shard_lab_->coordinator_->same_world_attached(*world_) &&
            std::this_thread::get_id() == shard_owner_thread_;
    }
    [[nodiscard]] bool shard_retains_inventory() const noexcept {
        return shard_lab_.is_valid() && shard_lab_->coordinator_ &&
            !shard_lab_->coordinator_->can_detach();
    }
    [[nodiscard]] const char* mechanical_world_replacement_refusal() const noexcept;
    void retire_shard_for_world_replacement() noexcept;
    [[nodiscard]] bool compose_shard_with_workbench_occupancy();
    std::unique_ptr<cybersand::RenderSnapshotExchange> render_exchange_;
    // Captured once by the external owner during adapter construction. Native
    // pool tasks never access ProjectSettings or any Godot object.
    bool pubpres_wave_column_probe_ = false;
    bool pubpres_task_completion_barrier_ = false;
    cybersand::TickStats last_stats_{};
    BodyStates current_bodies_{};
    BodyStates previous_bodies_{};
    // Inclusive highest valid ID, not population count: sparse authored IDs
    // remain valid. Every replacement/reset updates these together with storage.
    std::size_t current_body_high_water_ = 0;
    std::size_t previous_body_high_water_ = 0;
    std::size_t observation_high_water_ = 0;
    std::array<BodyObservation, cybersand::World::kMaximumTransientBodies + 1U> observations_{};
    std::vector<std::int32_t> raster_indices_;
    mutable PackedByteArray render_cells_;
    PackedByteArray finish_plane_; // As refresh_finish_plane last gave it out.
    mutable PackedInt32Array hard_surface_rectangles_;
    mutable PackedInt32Array hard_surface_chunk_rectangles_;
    // Incremental chunk packet: the hard-surface mask behind the last packet
    // and each 64x64 collision chunk's rectangles, a pure function of its mask
    // block. A chunk whose block is unchanged reuses its rectangles.
    struct HardSurfaceRectangle { std::int32_t x = 0, y = 0, width = 0, height = 0; };
    mutable std::vector<std::uint64_t> hard_surface_bits_;
    mutable std::vector<std::vector<HardSurfaceRectangle>> hard_surface_chunk_cache_;
    // The invalidation stream is consumed before packet assembly. A partial
    // rebuild must not allow the next query to trust residual tile bits.
    mutable bool hard_surface_cache_valid_ = false;
    mutable const cybersand::World* hard_surface_cache_world_ = nullptr;
    mutable Vector2i hard_surface_cache_extent_{};
    mutable std::uint64_t hard_surface_chunks_rebuilt_ = 0, hard_surface_chunks_reused_ = 0;
    mutable std::uint64_t hard_surface_full_mask_copies_ = 0;
    mutable std::uint64_t hard_surface_tile_mask_copies_ = 0;
    mutable std::uint64_t hard_surface_recovery_full_refreshes_ = 0;
    mutable std::uint64_t hard_surface_last_invalidated_tiles_ = 0;
    mutable std::uint64_t hard_surface_last_changed_tiles_ = 0;
    mutable std::uint64_t render_cells_revision_ = UINT64_MAX;
    mutable std::uint64_t hard_surface_rectangles_revision_ = UINT64_MAX;
    mutable std::uint64_t hard_surface_chunk_rectangles_revision_ = UINT64_MAX;
    Vector2i interest_center_{kWorldWidth / 2, kWorldHeight / 2};
    Vector2i last_view_origin_{};
    Vector2i last_view_size_{320, 180};
    std::int64_t last_horizontal_buffer_ = 32;
    std::int64_t last_vertical_buffer_ = 36;
    std::uint32_t worker_threads_ = 1;
    std::uint64_t revision_ = 0;
    std::uint64_t hard_surface_revision_ = 0;
    // Failure reporting is owner-only diagnostic state, including when an
    // observational binding discovers an invalid World. Keep the first cause.
    mutable std::uint64_t tick_failure_count_ = 0;
    std::uint64_t liquid_policy_session_generation_ = 0;
    struct WaterDriverSettings {
        bool enabled = false;
        Rect2i region{};
        std::uint32_t period_ticks = 180;
        std::int32_t amplitude_q = 0, current_q = 0;
    };
    struct WaterDriverState {
        WaterDriverSettings settings{};
        std::uint64_t generation = UINT64_MAX, origin_tick = 0, last_tick = UINT64_MAX;
        std::uint64_t ticks = 0, changed_faces = 0, skipped_faces = 0, saturated_faces = 0;
        std::int64_t applied_flux = 0;
        cybersand::WaveFlowImpulseResult last{};
        std::int32_t last_delta_flux = 0;
    };
    WaterDriverState water_driver_{};
    struct WaveRamp {
        cybersand::WaveFlowConfig from{}, to{};
        std::uint64_t generation = UINT64_MAX;
        std::int32_t left = 0, total = 0;
        std::uint64_t changes = 0; // accepted changes of the running law
        std::string refusal;       // why the last step of a ramp was refused
    };
    WaveRamp wave_ramp_{};
    void wave_law_before_tick();
    void wave_law_status(Dictionary& out) const;
    struct WaterWakeState {
        std::uint64_t generation = UINT64_MAX, samples = 0, changed_faces = 0, skipped_faces = 0;
        std::uint64_t last_changed_faces = 0, last_sample_points = 0, capacity_hits = 0;
        std::int64_t applied_flux = 0;
    };
    WaterWakeState water_wake_{};
    void impart_workbench_water_wake();
    [[nodiscard]] static Dictionary water_driver_settings_dictionary(const WaterDriverSettings& settings);
    Vector2i extent_{kWorldWidth, kWorldHeight};
    // Configured authored actors can own multiple real parts, including released
    // equipment. Each physical body retains its own response and mask budget.
    static constexpr std::size_t kWorkbenchBodies = cybersand::World::kMaximumTransientBodies;
    static constexpr std::size_t kWorkbenchMaterialRectangles = 128;
    static constexpr double kWorkbenchMaterialSweepExtent = 128.0;
    static constexpr double kWorkbenchMaterialSweepSpacing = 0.5;
    struct PixelboatFloodConfig {
        bool enabled = false, bilge = false;
        std::int32_t valve_mask = 0;
        double ingress_per_second = 8, bilge_per_second = 12;
        bool marine = false, emergency_blow = false, damage_enabled = false;
        std::array<double,2> breaches{};
        std::array<Vector2,2> breach_points{};
        double tank_fill = -1, tank_trim = 0, tank_rate = 24;
    };
    enum PixelboatTransfer : std::size_t {
        kLegacyIngress,kLegacyDischarge,kValveIngress,kBallastIngress,kBallastDischarge,
        kBilgeDischarge,kEmergencyDischarge,kBreachIngress,kBreachDischarge,
        kTrimTransfer,kManifoldTransfer,kPixelboatTransferCount
    };
    struct PixelboatFloodState {
        cybersand::pixelboat::Compartments water{};
        std::int64_t instance = 0;
        std::uint64_t revision = 0, last_tick = UINT64_MAX;
        std::uint64_t cumulative_ingress = 0, cumulative_discharge = 0;
        std::uint32_t last_ingress = 0, last_discharge = 0;
        std::array<double,2> ingress_credit{}, bilge_credit{};
        std::array<double,2> breach_credit{};
        std::array<std::uint64_t,kPixelboatTransferCount> transfer_ledger{};
        double tank_credit=0;
        Vector2 incoming_momentum{};
        double last_dt = 1./60.;
        std::uint16_t quantum = 255;
        std::uint64_t dry_intakes = 0, blocked_outlets = 0;
    };
    struct WorkbenchBody {
        std::int64_t instance = 0, generation = 0;
        std::int32_t first = 0, count = 0;
        double budget = 20, gravity = 0;
        bool external_drive = false;
        Vector2 local_com{};
        cybersand::hydro::Config hydro{};
        Vector2 hydro_probe{}, hydro_com_offset{};
        bool dynamic_mass = false;
        PixelboatFloodConfig flood{};
        // Aircraft cargo/COM changes are separate from boat-owned flooding.
        bool material_geometry = false;
        // Workbench tools borrow neither the boat nor the aircraft mass law.
        bool tracked_bucket = false, tracked_foot = false;
    };
    struct WorkbenchSample {
        BodyStates proxies{};
        std::array<std::array<double,4>, cybersand::World::kMaximumTransientBodies + 1> geometry{};
        std::array<WorkbenchBody,kWorkbenchBodies + 1> owners{};
        std::array<std::uint16_t,cybersand::World::kMaximumTransientBodies + 1> owner_of{};
        std::int64_t session = 0, epoch = 0;
        // Bounds include every slot touched during a partial parse. Failed
        // admission must be cleared before retry just like a successful roster.
        std::size_t proxy_high_water = 0, owner_high_water = 0;
        void clear_active() noexcept {
            std::fill_n(proxies.begin(), proxy_high_water + 1, BodyState{});
            std::fill_n(geometry.begin(), proxy_high_water + 1, std::array<double,4>{});
            std::fill_n(owner_of.begin(), proxy_high_water + 1, std::uint16_t{});
            std::fill_n(owners.begin(), owner_high_water + 1, WorkbenchBody{});
            proxy_high_water = owner_high_water = 0;
            session = epoch = 0;
        }
        void assign_active(const WorkbenchSample& other) noexcept {
            const auto proxy_count = std::max(proxy_high_water, other.proxy_high_water) + 1;
            const auto owner_count = std::max(owner_high_water, other.owner_high_water) + 1;
            std::copy_n(other.proxies.begin(), proxy_count, proxies.begin());
            std::copy_n(other.geometry.begin(), proxy_count, geometry.begin());
            std::copy_n(other.owner_of.begin(), proxy_count, owner_of.begin());
            std::copy_n(other.owners.begin(), owner_count, owners.begin());
            proxy_high_water = other.proxy_high_water;
            owner_high_water = other.owner_high_water;
            session = other.session; epoch = other.epoch;
        }
    };
    struct Workbench {
        // The commit caller publishes the native owner. A shared Structures
        // lease can later borrow the read-only support crop on its own thread.
        std::thread::id owner_thread{};
        bool tracked_terrain = false;
        String response;
        bool pressure_voyages = false;
        WorkbenchSample sample;
        // Reused heap-owned parse destination: no population-sized stack frame
        // or allocation during an ordinary physical publication.
        WorkbenchSample pending;
        bool valid = false, sampled = false;
        std::uint64_t prepared_tick = 0;
        std::array<std::array<cybersand::gcr::Bin,8>,cybersand::World::kMaximumTransientBodies + 1> bins{};
        cybersand::gcr::CompoundWorkspace workspace{};
        std::array<PixelboatFloodState,kWorkbenchBodies + 1> floods{};
    };
    std::unique_ptr<Workbench> workbench_;
    struct WaterSpraySettings {
        bool enabled = false;          // impact spray from body overlap
        double launch_scale = 1.6;     // parcel speed per unit of body push speed
        double threshold = 0.3;        // push (cells/tick) needed to launch
        double upward_bias = 0.72;     // 0: along the push normal; 1: straight up
        double spread = 0.55;          // lateral outward component when biased up
        double jitter = 0.35;          // deterministic angle/speed variation
        std::int64_t budget = 64;      // launches per body per coupling cycle
        double reaction_gain = 0.0;    // extra stylized body reaction (0 keeps accepted feel)
        double droplet_gain = 2e-7;    // droplet->body impulse per quantity*q256 momentum
        bool submerged_lift = true;    // lift otherwise-unresolved submerged Water to the surface
        std::int64_t lift_reach = 48;  // rows searched upward
        bool jet_enabled = false;
        Vector2i jet_origin{256, 320};
        double jet_angle = -75.0;      // degrees; -90 is straight up
        double jet_speed = 3.2;        // cells per tick
        std::int64_t jet_rate = 3;     // parcels per tick
        std::int64_t jet_quantity = 128;
        double jet_spread = 5.0;       // degrees
        double nozzle_speed = 2.5;     // flyer Water nozzle parcel speed, cells per tick
    };
    struct WaterSprayCounters {
        std::int64_t launched = 0, lifted = 0, budget_hits = 0, refused = 0, jet = 0, jet_refused = 0;
    };
    WaterSpraySettings spray_{};
    WaterSprayCounters spray_tick_{}, spray_total_{};
    std::array<std::int64_t, cybersand::World::kMaximumTransientBodies + 1U> spray_budget_used_{};
    std::uint64_t spray_jet_phase_ = 0;
    [[nodiscard]] static Dictionary water_spray_settings_dictionary(const WaterSpraySettings& settings);
    [[nodiscard]] Vector2i find_spray_lift_spawn(std::int32_t x, std::int32_t y, std::uint16_t body_id,
                                                 std::int32_t lateral) const;
    [[nodiscard]] bool try_water_spray(const BodyState& body, std::uint16_t body_id, std::int32_t x, std::int32_t y,
                                       Vector2 outward, Vector2i target);
    [[nodiscard]] Vector2 spray_droplet_impulse(std::uint16_t body_id) const;
    static bool parse_workbench_sample(WorkbenchSample& out, const Workbench& retained,
        const PackedFloat64Array& states, const PackedFloat64Array& geometry, const Array& owners,
        std::int64_t session, std::int64_t epoch, bool mechanical_mass_updates = false);
    static bool parse_pixelboat_flood(WorkbenchBody& next,const WorkbenchBody& previous,
        const Dictionary& row,bool live);
    void pixelboat_flooding_before_tick();
    [[nodiscard]] Dictionary pixelboat_flood_result(std::size_t id) const;
    static bool restore_pixelboat_flooding_value(Workbench& target,const Dictionary& saved,std::uint16_t quantum);
    void prepare_body_coupling(bool resolve_overlaps);
    void accumulate_workbench_contacts();
    bool authored_entry_normal(std::uint16_t proxy, std::int32_t x, std::int32_t y,
        Vector2& outward, double& penetration) const;
    struct HullResult {
        cybersand::hydro::Result result{};
        double low_forward{}, high_forward{}, low_down{}, high_down{}, propulsor{};
        cybersand::hydro::Vec propulsor_flow{};
        int row_count{};
        unsigned unknown_gauges{}, one_sided_rows{}, narrow_cavity_gauges{};
        bool submerged_support_enclosure{};
    };
    // Large rosters retain the ordinary owner calculation. No truncation.
    struct HullJob {
        std::array<WorkbenchBody, 33> owners{};
        std::array<BodyState, 129> proxies{};
        std::array<std::uint16_t, 129> owner_of{};
        std::array<HullResult, 33> output{};
        std::size_t owners_end{}, proxies_end{};
        int width{}, height{};
        std::int64_t count{}, usec{};
    };
    static HullResult sample_hull(const cybersand::World& world, int width, int height,
        std::size_t id, const WorkbenchBody& owner, std::span<const BodyState> bodies,
        std::span<const std::uint16_t> owner_of);
    Dictionary coupling_results(const HullJob* job) const;
    Dictionary workbench_body_result(std::size_t id, const HullJob* job) const;
    Dictionary workbench_hydromechanics(std::size_t id, const HullJob* job) const;
    struct PendingLiquidWorld {
        std::unique_ptr<Workbench> workbench;
        Vector2i extent{kWorldWidth,kWorldHeight};
        std::unique_ptr<cybersand::World> world;
        std::unique_ptr<cybersand::RenderSnapshotExchange> exchange;
        cybersand::setup::SetupDescriptor setup;
        Dictionary receipt;
        // GEN-006 continuation has distinct authority from the tick-zero
        // authored-source construction receipt. Both are copied values.
        Dictionary continuation_identity, continuation_capsule, source_construction_receipt;
        String source_checkpoint_sha256;
        std::uint64_t source_checkpoint_tick = 0;
        bool continuation = false, continuation_dirty = false;
        // physical_state_hash() of the private candidate, captured once in
        // its facts after the last construction write. Pending Worlds are only
        // read (const) until commit or discard. Unset for continuations.
        std::optional<std::uint64_t> candidate_physical_hash;
        bool pixelboats_checkpoint = false;
        bool checkpoint_driver_configured = false;
        WaterDriverState checkpoint_driver{};
        BodyStates initial_bodies{};
        PackedFloat32Array initial_body_input;
        String initial_body_digest, workbench_initial_digest;
        std::uint64_t token = 0, retained_generation = 0, retained_revision = 0, retained_hash = 0;
        bool retains_cells = false;
        Vector2i origin{}, size{};
        bool cadence = false, adhesion = true, window = true;
        bool reset_demo_coupling = false;
        bool retained_cadence = false, retained_window = true;
    };
    static void stage_pixelboats_checkpoint(PendingLiquidWorld& pending,const Dictionary& saved);
    std::unique_ptr<PendingLiquidWorld> pending_liquid_world_;
    // The same exclusive desktop owner owns every inactive native allocation.
    // An active record has no payload; exactly one bundle is installed in this
    // adapter. Handles are never reused, including after eviction.
    struct ResidentArea {
        Dictionary identity;
        String physics_profile;
        std::unique_ptr<PendingLiquidWorld> payload;
        std::uint64_t handle = 0, generation = 1, mutation = 0;
        std::uint64_t active_construction_generation = 0;
    };
    std::vector<std::unique_ptr<ResidentArea>> resident_areas_;
    std::uint64_t active_resident_handle_ = 0, next_resident_handle_ = 0;
    std::uint64_t resident_hot_activations_ = 0, resident_captures_ = 0, resident_steps_ = 0;
    std::uint64_t resident_admissions_ = 0, resident_releases_ = 0, resident_imports_ = 0;
    std::uint64_t resident_source_constructions_ = 0, resident_native_restorations_ = 0;
    String resident_last_operation_;
    std::uint64_t next_liquid_preparation_token_ = 0;
    cybersand::setup::SetupDescriptor applied_liquid_setup_ = [] {
        cybersand::setup::SetupDescriptor value;
        value.domain = {0, 0, kWorldWidth, kWorldHeight};
        return value;
    }();
    Dictionary applied_liquid_construction_receipt_;
    Dictionary liquid_construction_attempt_;
    mutable String last_tick_error_{};
    struct CouplingFailureContext {
        const char* stage = nullptr;
        std::uint16_t body = 0;
        std::int32_t source_x = -1, source_y = -1;
        std::int32_t target_x = -1, target_y = -1;
    };
    mutable CouplingFailureContext coupling_failure_context_{};
    // These boundaries do not recover partially mutated native state. They
    // quarantine it, retain one cause, and let the worker publish its last
    // valid snapshot. Native pool workers never call these Godot methods.
    void record_native_failure(const char* operation, const char* detail) const noexcept;
    [[nodiscard]] Dictionary native_failure_status() const;
    double simulation_time_ms_ = 0.0;
    bool simulation_window_enabled_ = true;
    bool cadence_lod_enabled_ = true;
    bool liquid_surface_adhesion_enabled_ = true;
    bool render_snapshot_full_refresh_required_ = true;

    [[nodiscard]] static bool character_box_collides_in(const cybersand::World* world, Vector2i extent, Vector2 origin, Vector2 size, std::int64_t mode);
    static void select_gameplay_water(cybersand::WorldConfig& config, bool enabled);
    static void discard_incompatible_pressure_options(cybersand::WorldConfig& config);
    void create_world();
    void retire_liquid_construction_identity();
    void reset_demo_coupling_parameters() noexcept;
    void refresh_simulation_region();
    void refresh_render_cells() const;
    void clear_observations();
    void reset_body_states() noexcept;
    void replace_body_states(const BodyStates& states,
        std::size_t high_water_bound = cybersand::World::kMaximumTransientBodies) noexcept;
    void retain_previous_body_states() noexcept;
    static std::size_t parse_body_state_values(BodyStates& out, const PackedFloat32Array& states,
        bool strict, std::size_t clear_high_water = cybersand::World::kMaximumTransientBodies);
    [[nodiscard]] static PackedInt32Array hard_surface_chunks_from_cells(const cybersand::World& world, Vector2i extent);
    // The same packed tiles from World::copy_hard_surface_bits rows.
    [[nodiscard]] static PackedInt32Array hard_surface_chunks_from_rows(std::span<const std::uint64_t> rows, Vector2i extent);
    // Diagnostic: the chunk packet rebuilt in full from the display projection.
    [[nodiscard]] PackedInt32Array diagnostic_full_hard_surface_chunk_rectangles() const;
    [[nodiscard]] Dictionary diagnostic_hard_surface_packet_stats() const;
    static void rasterize_transform_in(cybersand::World& world, Vector2i extent, std::vector<std::int32_t>* indices,
        std::uint16_t body_id, Vector2 center, double rotation, Vector2 half_size,
        std::vector<std::uint16_t>* staging_mask = nullptr, bool read_only = false);
    void parse_body_states(const PackedFloat32Array& states);
    void rasterize_body(const BodyState& body);
    void rasterize_body_sweep(const BodyState& body, const BodyState& previous);
    void rasterize_transform(std::uint16_t body_id, Vector2 center,
                             double rotation, Vector2 half_size);
    void reconcile_swept_overlaps();
    void reconcile_overlap(std::int32_t cell_index, std::uint16_t body_id);
    void accumulate_boundary_pressure();
    void accumulate_granular_bearing();
    [[nodiscard]] bool cell_inside_body(const BodyState& body,
                                        std::int32_t x, std::int32_t y) const;
    [[nodiscard]] Vector2 overlap_normal(const BodyState& body,
                                         std::int32_t x, std::int32_t y,
                                         double& penetration) const;
    [[nodiscard]] Vector2i find_ejection_target(std::int32_t source_x,
                                                std::int32_t source_y,
                                                std::uint16_t source_body_id,
                                                Vector2 outward_normal,
                                                double penetration) const;
    [[nodiscard]] bool ejection_path_reachable(std::int32_t source_x,
                                                std::int32_t source_y,
                                                std::int32_t target_x,
                                                std::int32_t target_y,
                                                std::uint16_t source_body_id) const;
    void record_impulse_at(std::uint16_t body_id, Vector2 impulse, Vector2 world_point);
    [[nodiscard]] static std::int32_t symmetric_probe_offset(std::int32_t index);
    [[nodiscard]] bool in_bounds(std::int64_t x, std::int64_t y) const;
};

}  // namespace godot
