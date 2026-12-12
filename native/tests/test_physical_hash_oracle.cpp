// WB800-06A: exact zero-run physical fingerprint regressions.
//
// 1. ZeroRunFnv1a against an independent serial per-byte FNV-1a written here,
//    over zero-run boundaries, very long runs and every integer width/sign.
// 2. World::physical_state_hash() and both liquid_comparison_hash() projections
//    against World::physical_state_hash_oracle(), the same canonical stream
//    evaluated by the original per-byte helpers, across sparse, dense,
//    negative-coordinate, signed-temperature, pressure, inertial and Wave
//    Worlds before and after ticks (including non-zero Wave sidecars).
// Test builds also define CYBERSAND_PHYSICAL_HASH_ORACLE, so every production
// hash evaluated anywhere in the suite is compared with the oracle.
#include "cybersand/fnv_zero_run.hpp"
#include "cybersand/world.hpp"

#include <array>
#include <cstdint>
#include <iostream>
#include <limits>
#include <memory>
#include <optional>
#include <random>
#include <span>
#include <stdexcept>
#include <string>
#include <vector>

namespace cybersand {
class PhysicalStateHashOracle {
public:
    static std::uint64_t oracle(const World& world, std::optional<LiquidStateProjection> projection) {
        return world.physical_state_hash_oracle(projection);
    }
};
} // namespace cybersand

namespace {
using namespace cybersand;

void require(bool condition, const std::string& message) {
    if (!condition) throw std::runtime_error("physical hash oracle: " + message);
}

constexpr std::uint64_t kInitial = 1469598103934665603ULL;
constexpr std::uint64_t kPrime = 1099511628211ULL;

// Independent reference: one xor and one multiply per byte.
struct SerialFnv {
    std::uint64_t hash = kInitial;
    void byte(std::uint8_t value) {
        hash ^= value;
        hash *= kPrime;
    }
    template <typename Integer> void integer(Integer value) {
        using Unsigned = std::make_unsigned_t<Integer>;
        auto bits = static_cast<std::uint64_t>(static_cast<Unsigned>(value));
        for (std::size_t i = 0; i < sizeof(Integer); ++i) {
            byte(static_cast<std::uint8_t>(bits & 0xffU));
            bits >>= 8U;
        }
    }
};

std::size_t g_world_checks = 0;

#ifdef CYBERSAND_PHYSICAL_HASH_ORACLE
// Reports the suite-wide total once the test binary exits normally.
struct OracleTotal {
    ~OracleTotal() {
        std::cout << "physical hash oracle: " << physical_state_hash_oracle_checks()
                  << " production hashes compared with the per-byte oracle in this run, 0 differences\n";
    }
} g_oracle_total;
#endif

void test_prime_powers() {
    std::uint64_t power = 1U;
    for (std::uint64_t n = 0; n <= 4096U; ++n) {
        require(ZeroRunFnv1a::prime_power(n) == power, "prime power " + std::to_string(n));
        power *= kPrime;
    }
    // Long runs use binary powering: check against the serial chain.
    for (const std::uint64_t n : {65'536ULL, 1'000'003ULL, 42'000'000ULL}) {
        std::uint64_t serial = 1U;
        for (std::uint64_t i = 0; i < n; ++i) serial *= kPrime;
        require(ZeroRunFnv1a::prime_power(n) == serial, "long prime power " + std::to_string(n));
    }
    // 2^64 - 1 and 2^63 exercise every squaring entry without overflowing the count.
    const auto all = ZeroRunFnv1a::prime_power(std::numeric_limits<std::uint64_t>::max());
    const auto half = ZeroRunFnv1a::prime_power(1ULL << 63U);
    require(all == half * ZeroRunFnv1a::prime_power((1ULL << 63U) - 1U), "maximum prime power");
}

void test_zero_run_boundaries() {
    // Every run length around the 64-entry table edge and its doubles, framed
    // by non-zero bytes, by stream start and by the final value() flush.
    for (std::size_t run = 0; run <= 300U; ++run) {
        for (int frame = 0; frame < 4; ++frame) {
            SerialFnv serial;
            ZeroRunFnv1a fast{kInitial};
            if ((frame & 1) != 0) { serial.byte(0x5aU); fast.byte(0x5aU); }
            for (std::size_t i = 0; i < run; ++i) { serial.byte(0U); fast.byte(0U); }
            if ((frame & 2) != 0) { serial.byte(0xffU); fast.byte(0xffU); }
            require(fast.value() == serial.hash, "zero run " + std::to_string(run) + " frame " + std::to_string(frame));
        }
        SerialFnv serial;
        ZeroRunFnv1a fast{kInitial};
        for (std::size_t i = 0; i < run; ++i) serial.byte(0U);
        fast.zeros(run);
        serial.byte(1U); fast.byte(1U);
        require(fast.value() == serial.hash, "explicit zeros " + std::to_string(run));
    }
    // One very long run, as an idle Wave domain produces.
    SerialFnv serial;
    ZeroRunFnv1a fast{kInitial};
    serial.byte(7U); fast.byte(7U);
    for (std::size_t i = 0; i < 10'000'019U; ++i) serial.byte(0U);
    fast.zeros(10'000'000U);
    for (std::size_t i = 0; i < 19U; ++i) fast.byte(0U);
    serial.byte(9U); fast.byte(9U);
    require(fast.value() == serial.hash, "ten-million zero run");
    // value() flushes without ending the stream; later bytes continue exactly.
    serial = SerialFnv{};
    ZeroRunFnv1a resumed{kInitial};
    resumed.integer(std::uint32_t{0}); serial.integer(std::uint32_t{0});
    require(resumed.value() == serial.hash && resumed.value() == serial.hash, "repeated value()");
    resumed.integer(std::int16_t{-2}); serial.integer(std::int16_t{-2});
    resumed.zeros(3U); for (int i = 0; i < 3; ++i) serial.byte(0U);
    require(resumed.value() == serial.hash, "value() then continuation");
}

template <typename Integer> void integer_cases(std::vector<Integer>& values) {
    using Limits = std::numeric_limits<Integer>;
    values.insert(values.end(), {Integer{0}, Integer{1}, Limits::max(), Limits::min()});
    if constexpr (std::is_signed_v<Integer>) values.insert(values.end(), {Integer{-1}, Integer{-2}, Integer(Limits::min() + 1)});
    for (std::size_t byte = 0; byte < sizeof(Integer); ++byte) {
        using Unsigned = std::make_unsigned_t<Integer>;
        // A single non-zero byte at each position, and its complement.
        const auto single = static_cast<Unsigned>(static_cast<Unsigned>(0x80U) << (8U * byte));
        values.push_back(static_cast<Integer>(single));
        values.push_back(static_cast<Integer>(static_cast<Unsigned>(~single)));
        values.push_back(static_cast<Integer>(static_cast<Unsigned>(static_cast<Unsigned>(1U) << (8U * byte))));
    }
}

template <typename Integer> void check_integer_width(std::mt19937_64& random) {
    std::vector<Integer> values;
    integer_cases(values);
    for (int i = 0; i < 2000; ++i) {
        auto bits = random();
        // Bias towards sparse values with internal zero bytes.
        if ((i & 1) != 0) bits &= random() & random();
        values.push_back(static_cast<Integer>(bits));
    }
    SerialFnv serial;
    ZeroRunFnv1a fast{kInitial};
    for (const auto value : values) {
        serial.integer(value); fast.integer(value);
        // Interleave byte-level zero runs and mid-stream flushes.
        if ((static_cast<std::uint64_t>(value) & 3U) == 0U) { serial.byte(0U); fast.byte(0U); }
        if ((static_cast<std::uint64_t>(value) & 0x3fU) == 0x15U) require(fast.value() == serial.hash, "mid flush");
    }
    require(fast.value() == serial.hash, "integer width " + std::to_string(sizeof(Integer)) +
                                             (std::is_signed_v<Integer> ? " signed" : " unsigned"));
}

void test_integer_widths_and_signs() {
    std::mt19937_64 random(0x5eedf00dULL);
    check_integer_width<std::uint8_t>(random);
    check_integer_width<std::int8_t>(random);
    check_integer_width<std::uint16_t>(random);
    check_integer_width<std::int16_t>(random);
    check_integer_width<std::uint32_t>(random);
    check_integer_width<std::int32_t>(random);
    check_integer_width<std::uint64_t>(random);
    check_integer_width<std::int64_t>(random);
    // Mixed widths with random zero-run lengths, as the World stream interleaves.
    SerialFnv serial;
    ZeroRunFnv1a fast{kInitial};
    for (int i = 0; i < 50'000; ++i) {
        const auto r = random();
        switch (r % 6U) {
        case 0: serial.integer(static_cast<std::int64_t>(r >> 8U) - (1LL << 40)); fast.integer(static_cast<std::int64_t>(r >> 8U) - (1LL << 40)); break;
        case 1: serial.integer(static_cast<std::uint16_t>(r >> 33U)); fast.integer(static_cast<std::uint16_t>(r >> 33U)); break;
        case 2: serial.integer(static_cast<std::int16_t>(r >> 17U)); fast.integer(static_cast<std::int16_t>(r >> 17U)); break;
        case 3: serial.integer(std::int32_t{0}); fast.integer(std::int32_t{0}); break;
        case 4: { const auto n = (r >> 8U) % 200U; for (std::uint64_t k = 0; k < n; ++k) serial.byte(0U); fast.zeros(n); break; }
        default: serial.byte(static_cast<std::uint8_t>(r >> 50U)); fast.byte(static_cast<std::uint8_t>(r >> 50U)); break;
        }
    }
    require(fast.value() == serial.hash, "mixed width stream");
}

void compare(const World& world, const std::string& label) {
    require(world.physical_state_hash() == PhysicalStateHashOracle::oracle(world, std::nullopt), label + " physical");
    for (const auto projection : {LiquidStateProjection::PressureVariantEquivalenceV1,
                                  LiquidStateProjection::QuiescentPhysicalContentV1})
        require(world.liquid_comparison_hash(projection) == PhysicalStateHashOracle::oracle(world, projection),
                label + " projection " + std::to_string(static_cast<int>(projection)));
    g_world_checks += 3U;
}

void rect(World& world, std::int64_t x, std::int64_t y, std::int64_t w, std::int64_t h, Material m) {
    for (auto yy = y; yy < y + h; ++yy)
        for (auto xx = x; xx < x + w; ++xx) world.set(xx, yy, m);
}

void tick(World& world, int count) {
    for (int i = 0; i < count; ++i) (void)world.tick();
    require(!world.has_failed(), "fixture World failed");
}

LiquidSolverPolicy policy(bool water_pressure, bool brine_inertial) {
    auto words = LiquidSolverPolicy::default_request();
    if (water_pressure) words[21] = 3;
    if (brine_inertial) words[20U + 6U * 3U + 1U] = 4;
    auto result = LiquidSolverPolicy::decode(std::span<const std::int32_t>(words));
    require(result.accepted(), "policy refused: " + result.refusal.message());
    return *result.policy;
}

WorldConfig small_config(std::uint32_t workers) {
    WorldConfig cfg;
    cfg.chunk_size = 64;
    cfg.activity_block_size = 16;
    cfg.scheduling_core_size = 32;
    cfg.maximum_chunk_count = 512;
    cfg.active_chunk_capacity = 512;
    cfg.active_core_capacity = 4096;
    cfg.worker_threads = workers;
    cfg.parallel_job_threshold = 1;
    return cfg;
}

void test_sparse_negative_and_signed() {
    for (const std::uint32_t workers : {1U, 4U}) {
        World empty(small_config(workers));
        compare(empty, "empty");
        World world(small_config(workers));
        // Negative coordinates across chunk seams; signed temperatures.
        world.set(-1, -1, Material::Sand);
        world.set(-64, -65, Material::Water);
        world.set(-4097, 130, Material::Stone);
        world.set(63, -64, Material::Oil);
        world.set_temperature(-1, -1, std::int16_t{-273});
        world.set_temperature(-4097, 130, std::numeric_limits<std::int16_t>::min());
        world.set_temperature(63, -64, std::numeric_limits<std::int16_t>::max());
        compare(world, "sparse t0");
        tick(world, 7);
        compare(world, "sparse t7");
        // An Empty cell with non-ambient temperature still contributes.
        world.set(-1, -1, Material::Empty);
        world.set_temperature(-1, -1, std::int16_t{-1});
        compare(world, "empty cell with temperature");
    }
}

void test_dense() {
    for (const std::uint32_t workers : {1U, 4U}) {
        World world(small_config(workers));
        const Material materials[] = {Material::Sand, Material::Water, Material::Stone, Material::Oil, Material::Wall};
        for (std::int64_t y = -96; y < 160; ++y)
            for (std::int64_t x = -128; x < 128; ++x)
                if (((x * 7 + y * 13) & 3) != 0) world.set(x, y, materials[static_cast<std::size_t>((x / 9 + y / 7 + 64) % 5)]);
        compare(world, "dense t0");
        tick(world, 12);
        compare(world, "dense t12");
    }
}

void test_pressure_and_inertial() {
    auto cfg = small_config(2);
    cfg.liquid_solver_policy = policy(true, true);
    cfg.maximum_rule_radius = InertialParameters::kExecutionRadius;
    cfg.inertial_signed_vertical = true;
    World world(cfg);
    rect(world, -40, 40, 80, 1, Material::Wall);
    rect(world, -40, -20, 1, 60, Material::Wall);
    rect(world, 39, -20, 1, 60, Material::Wall);
    rect(world, -39, 0, 30, 40, Material::Water);
    rect(world, 0, 20, 30, 20, Material::Brine);
    compare(world, "pressure/inertial t0");
    tick(world, 3);
    // Signed velocity and subcell accumulators on an actual Brine cell.
    bool seeded = false;
    for (std::int64_t y = 39; y >= 20 && !seeded; --y)
        for (std::int64_t x = 0; x < 30 && !seeded; ++x)
            if (world.stored_material(x, y) == Material::Brine)
                seeded = world.diagnostic_set_inertial_cell(x, y, -7, -12, -3, 2);
    require(seeded, "signed inertial seed refused");
    compare(world, "pressure/inertial signed motion");
    tick(world, 20);
    compare(world, "pressure/inertial t23");
}

WorldConfig wave_config(unsigned workers, bool hybrid) {
    WorldConfig cfg = small_config(workers);
    cfg.scheduling_core_size = 16;
    cfg.parallel_job_threshold = 2;
    cfg.wave_flow.enabled = true;
    cfg.wave_flow.sleep_after = 90;
    cfg.wave_flow.substeps = hybrid ? 3 : 1;
    cfg.wave_flow.flux_smoothing = hybrid ? 16 : 0;
    cfg.wave_flow.spill.enabled = hybrid;
    cfg.wave_flow.spill.full_face = hybrid ? 1 : 0;
    cfg.wave_flow.spill.fall = hybrid ? 3 : 1;
    cfg.ballistic_water.enabled = hybrid;
    return cfg;
}

void test_wave() {
    for (const bool hybrid : {false, true}) {
        for (const unsigned workers : {1U, 4U}) {
            const RectI64 bounds{-128, -192, 256, 384};
            World world(wave_config(workers, hybrid));
            world.reserve_region(bounds);
            rect(world, -128, -192, 256, 1, Material::Wall);
            rect(world, -128, 191, 256, 1, Material::Wall);
            rect(world, -128, -192, 1, 384, Material::Wall);
            rect(world, 127, -192, 1, 384, Material::Wall);
            rect(world, -127, 96, 64, 95, Material::Water);
            rect(world, -63, 176, 190, 15, Material::Water);
            const std::string label = std::string(hybrid ? "wave hybrid" : "wave") + " w" + std::to_string(workers);
            compare(world, label + " t0");
            bool nonzero_flux = false;
            for (int step = 1; step <= 6; ++step) {
                tick(world, step * 5);
                for (std::int64_t y = -191; y < 191 && !nonzero_flux; ++y)
                    for (std::int64_t x = -127; x < 127 && !nonzero_flux; ++x)
                        nonzero_flux = world.wave_flow_flux(x, y) != 0;
                compare(world, label + " step " + std::to_string(step));
            }
            require(nonzero_flux, label + " never produced a non-zero Wave flux sidecar");
        }
    }
}

// The admission reader and the fingerprint evaluator must remain exact after
// the resident-view, epoch and Wave-certificate shortcuts have run. Use scalar
// stored readers as an independent oracle, including absent chunks on each side
// of the requested rectangle. Readback must not acknowledge dirtiness or wake
// sleeping cells merely to obtain a capture.
void compare_stored_capture(const World& world, RectI64 region, const std::string& label) {
    const auto physical = world.physical_state_hash();
    const auto state = world.state_hash();
    const auto dirty = world.dirty_chunk_count();
    const auto active = world.active_chunk_count();
    const auto surface = world.hard_surface_revision();
    const auto completed = world.completed_tick_index();
    std::vector<World::StoredCellValue> copied(
        static_cast<std::size_t>(region.width * region.height));
    world.copy_stored_cells(region, copied);
    std::size_t index = 0;
    for (auto y = region.y; y < region.y + region.height; ++y) {
        for (auto x = region.x; x < region.x + region.width; ++x, ++index) {
            const auto& value = copied[index];
            require(value.material == world.stored_material(x, y) &&
                    value.state_a == world.stored_state_a(x, y) &&
                    value.state_b == world.stored_state_b(x, y) &&
                    value.temperature == world.stored_temperature(x, y),
                    label + " stored capture lane at " + std::to_string(x) + "," + std::to_string(y));
        }
    }
    require(world.physical_state_hash() == physical && world.state_hash() == state &&
            world.dirty_chunk_count() == dirty && world.active_chunk_count() == active &&
            world.hard_surface_revision() == surface && world.completed_tick_index() == completed,
            label + " stored capture changed World state");
    compare(world, label);
}

void test_converged_deadline_epoch_capture() {
    for (const unsigned workers : {1U, 4U, 12U}) {
        auto cfg = small_config(workers);
        cfg.sleep_after_quiet_ticks = 1;
        World reference(cfg);
        // Exactly 64 directory slots enter EP1v2's parallel-clear path where
        // workers are available; the negative chunk remains an owner outlier.
        const RectI64 reserved{0, 0, 512, 512};
        reference.reserve_region(reserved);
        reference.set_simulation_region(reserved);
        rect(reference, 7, 7, 4, 3, Material::Wall);
        reference.set(8, 8, Material::Ice);
        reference.set(9, 8, Material::Water);
        reference.set(-1, -1, Material::Stone);
        reference.set_temperature(-1, -1, std::int16_t{-17});
        tick(reference, 1);
        require(reference.stored_material(9, 8) == Material::Water,
                "converged pending contact reacted before capture");
        const auto saved = reference.save_physical_state();
        auto restored = World::restore_physical_state(cfg, saved);
        require(restored->physical_state_hash() == reference.physical_state_hash(),
                "converged restore changed captured physical state");
        (void)reference.take_dirty_chunks();
        (void)restored->take_dirty_chunks();
        // Re-reservation without insertion must invalidate any cached map order.
        reference.reserve_region(reserved);
        restored->reserve_region(reserved);
        const auto label = "converged deadline/epoch w" + std::to_string(workers);
        const RectI64 observed{-65, -65, 132, 132};
        compare_stored_capture(reference, observed, label + " source capture");
        compare_stored_capture(*restored, observed, label + " restored capture");
        for (unsigned step = 1; step <= 512U; ++step) {
            if (step == 1U || step == 65U) {
                const auto selected = step == 1U ? RectI64{512, 512, 64, 64} : reserved;
                reference.set_simulation_region(selected);
                restored->set_simulation_region(selected);
            }
            const auto left = reference.tick();
            const auto right = restored->tick();
            require(!reference.has_failed() && !restored->has_failed(), label + " tick failed");
            require(reference.physical_state_hash() == restored->physical_state_hash(),
                    label + " physical divergence at tick " + std::to_string(step + 1U));
            require(left.active_chunks_before == right.active_chunks_before &&
                    left.active_chunks_after == right.active_chunks_after &&
                    left.active_blocks_after == right.active_blocks_after &&
                    left.scheduled_cores == right.scheduled_cores &&
                    left.dirty_chunks == right.dirty_chunks,
                    label + " activity/dirtiness divergence");
            if (step <= 64U)
                require(reference.stored_material(9, 8) == Material::Water,
                        label + " excluded pending contact advanced");
            if (step == 64U || step == 253U || step == 254U || step == 255U ||
                step == 256U || step == 509U || step == 510U || step == 511U || step == 512U) {
                compare_stored_capture(reference, observed, label + " source t" + std::to_string(step + 1U));
                compare_stored_capture(*restored, observed, label + " restored t" + std::to_string(step + 1U));
                require(reference.save_physical_state() == restored->save_physical_state(),
                        label + " serialized continuation differs");
            }
        }
        require(reference.stored_material(9, 8) == Material::Ice,
                label + " pending contact did not resume after re-entry");
    }
}

void test_converged_wave_capture() {
    for (const unsigned workers : {1U, 4U, 12U}) {
        World world(wave_config(workers, true));
        const RectI64 bounds{-128, -128, 256, 256};
        const RectI64 observed{-129, -129, 258, 258};
        world.reserve_region(bounds);
        world.configure_transient_obstacles(bounds, true);
        require(world.set_transient_obstacle(0, 0, 1), "converged Wave initial mask refused");
        const auto label = "converged Wave capture w" + std::to_string(workers);
        compare_stored_capture(world, observed, label + " cold");
        tick(world, 3);
        compare_stored_capture(world, observed, label + " empty-derived warm");
        rect(world, -128, 127, 256, 1, Material::Wall);
        rect(world, -128, -128, 1, 256, Material::Wall);
        rect(world, 127, -128, 1, 256, Material::Wall);
        // Owner edits invalidate the warmed certificates, including a seam and
        // non-ambient Empty cell. Keep actual stored Water independent of masks.
        require(world.set_cell_state(-65, -65, Material::Water, 65535U, 0U),
                "converged Wave overfill write refused");
        world.set(-64, -64, Material::Oil);
        world.set_temperature(-63, -63, std::int16_t{-19});
        compare_stored_capture(world, observed, label + " owner edit");
        for (unsigned step = 4; step <= 520U; ++step) {
            if (step == 7U || step == 128U || step == 254U) {
                world.clear_transient_obstacles();
                if (step != 128U)
                    require(world.set_transient_obstacle(step == 7U ? -64 : 63, 64, 1),
                            "converged Wave relocated mask refused");
            }
            tick(world, 1);
            if (step == 7U || step == 128U || step == 254U || step == 255U ||
                step == 256U || step == 510U || step == 511U || step == 520U)
                compare_stored_capture(world, observed, label + " t" + std::to_string(step));
        }
        // A cleared World keeps reserved directory capacity but no old cells or
        // certificate authority. Re-admission exercises resident cache rebuilding.
        world.clear();
        world.reserve_region(bounds);
        compare_stored_capture(world, observed, label + " clear/re-reserve");
        world.set(-64, -64, Material::Water);
        tick(world, 3);
        compare_stored_capture(world, observed, label + " reused");
        // CYPS6 now admits exact Wave continuation. Keep all original stored
        // and per-byte hash controls above, then require the advertised format
        // to preserve this cleared/reused owner across a real worker transition.
        require(world.physical_state_format_version() == 6U,
                label + " Wave continuation must advertise CYPS6");
        const auto physical = world.physical_state_hash();
        const auto state = world.state_hash();
        const auto quantity = world.quantity_ledger();
        const auto completed = world.completed_tick_index();
        const auto saved = world.save_physical_state();
        require(world.physical_state_hash() == physical && world.state_hash() == state &&
                world.quantity_ledger() == quantity && world.completed_tick_index() == completed,
                label + " Wave capture mutated its source owner");
        auto execution = std::make_unique<WorldConfig>(world.config());
        execution->worker_threads = workers == 1U ? 4U : 1U;
        auto restored = World::restore_physical_state(*execution, saved);
        require(restored->physical_state_format_version() == 6U &&
                restored->physical_state_hash() == physical && restored->state_hash() == state &&
                restored->quantity_ledger() == quantity && restored->completed_tick_index() == completed &&
                restored->save_physical_state() == saved,
                label + " Wave exact roundtrip differs");
        compare_stored_capture(*restored, observed, label + " restored reused owner");
        for (unsigned resumed = 1; resumed <= 16U; ++resumed) {
            tick(world, 1);
            tick(*restored, 1);
            require(world.physical_state_hash() == restored->physical_state_hash() &&
                    world.state_hash() == restored->state_hash() &&
                    world.quantity_ledger() == restored->quantity_ledger() &&
                    world.completed_tick_index() == restored->completed_tick_index() &&
                    world.save_physical_state() == restored->save_physical_state(),
                    label + " Wave continuation diverged at resumed tick " + std::to_string(resumed));
            compare(world, label + " resumed source " + std::to_string(resumed));
            compare(*restored, label + " resumed restore " + std::to_string(resumed));
        }
    }
}

} // namespace

void test_physical_hash_oracle() {
    test_prime_powers();
    test_zero_run_boundaries();
    test_integer_widths_and_signs();
    test_sparse_negative_and_signed();
    test_dense();
    test_pressure_and_inertial();
    test_wave();
    test_converged_deadline_epoch_capture();
    test_converged_wave_capture();
    std::cout << "physical hash oracle: " << g_world_checks << " direct World comparisons";
#ifdef CYBERSAND_PHYSICAL_HASH_ORACLE
    std::cout << ", " << physical_state_hash_oracle_checks() << " oracle-checked production hashes so far";
#endif
    std::cout << '\n';
}

#ifdef CYBERSAND_PHYSICAL_HASH_ORACLE_STANDALONE
int main() {
    std::cout << std::unitbuf;
    try {
        test_physical_hash_oracle();
        std::cout << "[pass] exact fingerprint and cumulative capture witnesses\n";
        return 0;
    } catch (const std::exception& error) {
        std::cerr << "[fail] " << error.what() << '\n';
        return 1;
    }
}
#endif
