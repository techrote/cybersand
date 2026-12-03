#pragma once
// Exclusive native owner/preparation boundary only. No Godot calls or file I/O.
#include "cybersand/liquid_run_receipt.hpp"

namespace cybersand::receipt {
// The exact canonical final-cell payload digest of a healthy completed
// boundary, with the same preconditions as a full facts capture. Callers that
// need only the payload binding avoid the whole-World physical hash.
inline Digest capture_native_payload(const World& world, const SetupDescriptor& setup) {
    validate_setup_descriptor(setup);
    if (world.has_failed() || world.tick_index() != world.completed_tick_index())
        throw std::invalid_argument("native receipt capture requires a healthy completed boundary");
    const auto& config = world.config();
    // Two bounded passes over exact stored rows (one chunk lookup per run):
    // count the canonical non-ambient cells for the payload header, then
    // stream the identical row-major cell bytes. No whole-World tuple list.
    const auto& d = setup.domain;
    std::vector<World::StoredCellValue> row(d.width);
    const auto canonical = [&](const World::StoredCellValue& value) noexcept {
        return value.material != Material::Empty || value.temperature != config.ambient_temperature;
    };
    std::uint64_t count = 0;
    for (std::uint32_t dy = 0; dy < d.height; ++dy) {
        world.copy_stored_cells({d.x, d.y + dy, static_cast<std::int64_t>(d.width), 1}, row);
        for (const auto& value : row) count += canonical(value) ? 1U : 0U;
    }
    normalization::detail::PayloadHashWriter out(config.water_experiment_policy.mass_bits(),
        config.ambient_temperature, d, count);
    for (std::uint32_t dy = 0; dy < d.height; ++dy) {
        const auto y = d.y + dy;
        world.copy_stored_cells({d.x, y, static_cast<std::int64_t>(d.width), 1}, row);
        for (std::uint32_t dx = 0; dx < d.width; ++dx) {
            const auto& value = row[dx];
            if (canonical(value))
                out.cell(d.x + dx, y, value.material, value.state_a, value.state_b, value.temperature);
        }
    }
    return out.finish();
}

// The fresh builder already owns the immutable canonical tuple count. Use it
// only for the byte-stream header: every actual stored domain cell is still
// inspected, and the independently observed count must agree. The builder
// additionally compares this actual digest with the immutable payload digest.
// No caller-supplied count or sparse expected-coordinate readback is admitted.
inline Digest capture_prepared_native_payload(const World& world,
                                              const normalization::PreparedSetup& prepared) {
    const auto& setup = prepared.setup_descriptor();
    validate_setup_descriptor(setup);
    if (world.has_failed() || world.tick_index() != world.completed_tick_index())
        throw std::invalid_argument("native receipt capture requires a healthy completed boundary");
    const auto& config = world.config();
    const auto& d = setup.domain;
    std::vector<World::StoredCellValue> row(d.width);
    const auto expected_count = static_cast<std::uint64_t>(prepared.final_cells().size());
    normalization::detail::PayloadHashWriter out(config.water_experiment_policy.mass_bits(),
        config.ambient_temperature, d, expected_count);
    std::uint64_t actual_count = 0;
    for (std::uint32_t dy = 0; dy < d.height; ++dy) {
        const auto y = d.y + dy;
        world.copy_stored_cells({d.x, y, static_cast<std::int64_t>(d.width), 1}, row);
        for (std::uint32_t dx = 0; dx < d.width; ++dx) {
            const auto& value = row[dx];
            if (value.material != Material::Empty || value.temperature != config.ambient_temperature) {
                ++actual_count;
                out.cell(d.x + dx, y, value.material, value.state_a, value.state_b, value.temperature);
            }
        }
    }
    if (actual_count != expected_count)
        throw std::logic_error("prepared World canonical cell count differs from immutable setup");
    return out.finish();
}

inline NativeFacts capture_native_facts(const World& world, const SetupDescriptor& setup) {
    NativeFactValues value;
    value.prepared_native_payload = capture_native_payload(world, setup);
    value.config = world.config(); value.setup = setup;
    value.selected_region = world.simulation_region(); value.adhesion = world.liquid_surface_adhesion_enabled();
    value.selected_cores = world.selected_simulation_cores();
    value.applied_cores = world.applied_simulation_cores();
    value.attempted_tick = world.tick_index(); value.completed_tick = world.completed_tick_index();
    value.quantity = world.quantity_ledger();
    value.physical_hash = world.physical_state_hash(); value.physical_hash_version = world.physical_state_hash_version();
    if (world.pressure_flow_enabled()) {
        const auto optimization_identity=world.pressure_optimization_identity();
        value.solver_state_extensions.push_back({3, PressureFlowParameters::kVersion,
            static_cast<std::uint16_t>(optimization_identity ? 1 : 0), optimization_identity});
        value.effective_pressure=world.pressure_flow_parameters();
    }
    if (world.inertial_enabled())
        value.solver_state_extensions.push_back({4,InertialParameters::kVersion,1,inertial_extension_identity(world.inertial_parameters())});
    return NativeFacts(std::move(value));
}
} // namespace cybersand::receipt
