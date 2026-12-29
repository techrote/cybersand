#include "cybersand/world.hpp"
#include "cybersand/material_rules.hpp"
#ifndef OBJECTSHARD_BASELINE_ORACLE
#include "cybersand/material_lifecycle.hpp"
#endif

#include <array>
#include <algorithm>
#include <cstdint>
#include <cstdlib>
#include <iostream>
#include <stdexcept>
#include <string_view>
#include <type_traits>

namespace cybersand {
class PrecisionProbe {
public:
    static void chemical_clock(World& world, std::uint64_t tick, std::uint8_t epoch) {
        world.tick_index_ = tick;
        world.completed_tick_index_ = tick;
        world.update_epoch_ = epoch;
    }
#ifndef OBJECTSHARD_BASELINE_ORACLE
    static std::uint64_t literal_physical_hash(const World& world) {
        return world.physical_state_hash_oracle(std::nullopt);
    }
#endif
};
}

#include "district_successor.inc"
namespace {
using namespace cybersand;
constexpr std::uint64_t kFnv = 14695981039346656037ULL;
std::uint64_t checks = 0;
void require(bool condition, const char* message) {
    ++checks;
    if (!condition) throw std::runtime_error(message);
}
template<class T> void append(std::uint64_t& digest, T value) {
    using U = std::make_unsigned_t<T>;
    auto bits = static_cast<U>(value);
    for (std::size_t byte = 0; byte < sizeof(T); ++byte) {
        digest ^= static_cast<std::uint8_t>(bits & 255U);
        digest *= 1099511628211ULL;
        bits = static_cast<U>(bits >> 8U);
    }
}

// These are independently frozen construction identities, not values copied
// from the running binary. The original eleven assignments are unchanged;
// Material Renaissance adds precisely five native liquids. No chemistry,
// activity, cell state or traversal field is normalized by this reconciliation.
void assert_policy_domain(const LiquidSolverPolicy& policy) {
    constexpr std::array<std::uint16_t, 16> materials{
        3, 8, 12, 16, 20, 21, 24, 30, 32, 33, 36, 135, 142, 144, 149, 161};
#ifdef OBJECTSHARD_BASELINE_ORACLE
    constexpr std::size_t count = 11;
    constexpr std::string_view catalogue = "82b5ab9a6e87ae817072390105052f8a5ac6d0ee22b3301cd973efdfc7fdbad3";
    constexpr std::string_view capability = "33c608f875e3d8b5730f1d3b81a54dbeff9579b433e061535610a8bfa276e237";
    constexpr std::string_view identity = "4b7922ad7badb443556d82ea0c624c259da7b75e85f92f87cdab216f95cab53a";
#else
    // Successor of cumulative donor 7794b15d44966b255e98065a5b36f49c29bd1f88 (ad715dd4, a278664c):
    // the same sixteen liquids with 120 appended non-liquid descriptors.
    constexpr std::size_t count = 16;
    constexpr std::string_view catalogue = district_successor::kCatalogue;
    constexpr std::string_view capability = district_successor::kCapability;
    constexpr std::string_view identity = district_successor::kPolicyHash;
    require(liquid_policy_catalogue::kMaterialDescriptorCount == 329,
            "cumulative material catalogue descriptor identity changed");
#endif
    require(policy.policy_version() == 1 && policy.assignments().size() == count,
            "chemistry fixture liquid policy assignment domain changed");
    for (std::size_t i = 0; i < count; ++i) {
        const auto& assignment = policy.assignments()[i];
        require(assignment.material == materials[i] &&
                static_cast<unsigned>(assignment.family) == (i == 0 ? 1U : 2U) &&
                static_cast<unsigned>(assignment.variant) == 0,
                "original or added liquid default definition changed");
    }
    require(policy.family_blocks().empty() && policy.material_blocks().empty(),
            "chemistry fixture acquired liquid policy parameters");
    if (std::getenv("CYBERSAND_PRINT_SUCCESSOR") == nullptr)
    require(Sha256::hex(policy.catalogue_digest()) == catalogue &&
            Sha256::hex(policy.capability_matrix_digest()) == capability &&
            policy.policy_hash_hex() == identity &&
            Sha256::of(policy.canonical_bytes()) == policy.policy_hash(),
            "chemistry fixture liquid catalogue/capability/hash identity changed");
}

WorldConfig config(SimulationBackend backend) {
    WorldConfig c;
    c.chunk_size = 16;
    c.backend = backend;
    c.activity_block_size = 8;
    c.scheduling_core_size = 8;
    c.initial_chunk_reserve = 16;
    c.active_core_capacity = 64;
    c.active_chunk_capacity = 16;
    c.maximum_chunk_count = 64;
    c.deferred_event_capacity = 16;
    c.worker_threads = 1;
    return c;
}

struct Fixture {
    std::string_view name;
    int recipe;
    int ticks;
    int offset;
    std::uint64_t clock;
    std::uint8_t epoch;
};
constexpr std::array<Fixture, 8> kFixtures{{
    {"sealed_wood_countdown", 0, 90, 0, 0, 0},
    {"wood_emission_and_products", 1, 192, 0, 0, 0},
    {"water_extinguishes_wood", 2, 32, 0, 0, 0},
    {"fire_expiry", 3, 160, 0, 0, 0},
    {"crowded_smoke", 4, 192, 0, 0, 0},
    {"pair_precedence", 5, 96, 0, 0, 0},
    {"negative_logical_coordinates", 1, 192, -32, 0, 0},
    {"burn_across_epoch_wrap", 6, 520, 0, 250, 250},
}};

void populate(World& world, const Fixture& f) {
    const int ox = f.offset, oy = f.offset;
    world.reserve_region({ox - 16, oy - 16, 64, 64});
    world.reserve_temperature_region({ox, oy, 32, 32});
    world.set_simulation_region(RectI64{ox, oy, 32, 32});
    for (int y = 0; y < 32; ++y) for (int x = 0; x < 32; ++x) {
        if (x == 0 || y == 0 || x == 31 || y == 31)
            world.set(ox + x, oy + y, Material::Wall);
    }
    const auto cell = [&](int x, int y, Material m, std::uint16_t a, std::uint8_t b,
                          std::int16_t temperature = 200) {
        (void)world.set_cell_state(ox + x, oy + y, m, a, b);
        world.set_temperature(ox + x, oy + y, temperature);
    };
    const auto seal = [&](int x, int y) {
        for (int dy = -1; dy <= 1; ++dy) for (int dx = -1; dx <= 1; ++dx)
            if (dx || dy) world.set(ox + x + dx, oy + y + dy, Material::Wall);
    };
    switch (f.recipe) {
        case 0:
            seal(11, 11);
            cell(11, 11, Material::Wood, 213, 35, 417);
            break;
        case 1:
            for (int y = 10; y <= 20; y += 5) for (int x = 8; x <= 23; x += 5)
                cell(x, y, Material::Wood, static_cast<std::uint16_t>(100 + x), 64,
                     static_cast<std::int16_t>(300 + y));
            break;
        case 2:
            seal(11, 11);
            cell(11, 11, Material::Wood, 225, 8, 617);
            cell(10, 11, Material::Water, 255, 9);
            world.set(ox + 9, oy + 10, Material::Wall);
            world.set(ox + 9, oy + 11, Material::Wall);
            world.set(ox + 9, oy + 12, Material::Wall);
            break;
        case 3:
            seal(11, 11);
            cell(11, 11, Material::Fire, 1, 23, 91);
            break;
        case 4:
            for (int y = 8; y <= 12; ++y) for (int x = 8; x <= 12; ++x)
                cell(x, y, Material::Smoke, static_cast<std::uint16_t>((x + y) % 3 == 0 ? 0 : 13), 4);
            break;
        case 5:
            cell(10, 10, Material::Fire, 8, 99, 501);
            cell(11, 10, Material::Water, 255, 0);
            cell(10, 11, Material::Wood, 211, 24, 401);
            cell(11, 11, Material::Wood, 17, 0, 411);
            cell(12, 10, Material::Wood, 25, 16, 421);
            break;
        case 6:
            seal(11, 11);
            seal(21, 11);
            cell(11, 11, Material::Wood, 255, 255, -120);
            cell(21, 11, Material::Fire, 255, 255, 1800);
            break;
        default: throw std::runtime_error("unknown fixture");
    }
    PrecisionProbe::chemical_clock(world, f.clock, f.epoch);
}

struct Record {
    std::uint64_t tuples = kFnv, accounting = kFnv, physical = kFnv;
    std::uint64_t physical_continuation = kFnv, continuation_frames = 0;
    std::uint64_t fire_samples = 0, smoke_samples = 0, wood_samples = 0;
    std::uint64_t water_pair_events = 0;
};

struct Continuation {
    std::uint64_t bytes = 0;
    Sha256::Digest digest{};
};

std::uint32_t read_u32(std::span<const std::uint8_t> bytes, std::size_t offset) {
    if (offset > bytes.size() || bytes.size() - offset < 4)
        throw std::invalid_argument("truncated chemistry continuation word");
    std::uint32_t value = 0;
    for (std::size_t i = 0; i < 4; ++i)
        value |= static_cast<std::uint32_t>(bytes[offset + i]) << (8U * i);
    return value;
}

Continuation continuation(std::span<const std::uint8_t> bytes,
                          const LiquidSolverPolicy& policy) {
    // CYPS2 with this fixture's unconfigured transport: offset 47 is its zero
    // transport-word count; offset 51 is the liquid-envelope word count.
    // Refuse another layout instead of accidentally normalizing state bytes.
    constexpr std::size_t policy_count_offset = 51, policy_start = 55, footer = 32;
    if (bytes.size() < policy_start + footer || read_u32(bytes, 0) != 0x53505943U ||
        read_u32(bytes, 4) != 2 || read_u32(bytes, 47) != 0)
        throw std::invalid_argument("chemistry continuation requires exact CYPS2 fixture layout");
    const auto envelope = policy.envelope();
    const auto words = read_u32(bytes, policy_count_offset);
    if (words != envelope.size() || words > (bytes.size() - footer - policy_start) / 4)
        throw std::invalid_argument("chemistry continuation policy extent changed");
    for (std::size_t i = 0; i < envelope.size(); ++i)
        if (read_u32(bytes, policy_start + i * 4) != static_cast<std::uint32_t>(envelope[i]))
            throw std::invalid_argument("chemistry continuation serialized policy changed");
    const auto full_digest = Sha256::of(bytes.first(bytes.size() - footer));
    if (!std::equal(full_digest.begin(), full_digest.end(), bytes.end() - footer))
        throw std::invalid_argument("chemistry continuation SHA256 footer mismatch");
    const auto policy_end = policy_start + envelope.size() * 4;
    Sha256 normalized;
    normalized.update(bytes.first(policy_count_offset));
    normalized.update(bytes.subspan(policy_end, bytes.size() - footer - policy_end));
    return {static_cast<std::uint64_t>(policy_count_offset + bytes.size() - footer - policy_end),
            normalized.finish()};
}

void continuation_negative_controls() {
    World world(config(SimulationBackend::SerialInPlace));
    populate(world, kFixtures.front());
    const auto original = world.save_physical_state();
    const auto expected = continuation(original, world.liquid_solver_policy());
    const auto repair_footer = [](std::vector<std::uint8_t>& bytes) {
        const auto digest = Sha256::of(std::span<const std::uint8_t>{bytes}.first(bytes.size() - 32));
        std::copy(digest.begin(), digest.end(), bytes.end() - 32);
    };
    const auto refuses = [&](const std::vector<std::uint8_t>& bytes) {
        try { (void)continuation(bytes, world.liquid_solver_policy()); }
        catch (const std::invalid_argument&) { return true; }
        return false;
    };
    auto corrupt = original;
    corrupt.back() ^= 1;
    require(refuses(corrupt), "continuation accepted a corrupt full-state checksum");
    corrupt = original;
    corrupt[55 + 20 * 4] ^= 1; // First material assignment, with a valid footer.
    repair_footer(corrupt);
    require(refuses(corrupt), "continuation accepted a changed excluded liquid assignment");
    corrupt = original;
    corrupt[47] = 1; // A configured transport envelope cannot reuse this layout.
    repair_footer(corrupt);
    require(refuses(corrupt), "continuation accepted a different policy-envelope boundary");
    corrupt = original;
    corrupt[8] ^= 1; // Included chunk-size byte before the policy.
    repair_footer(corrupt);
    require(continuation(corrupt, world.liquid_solver_policy()).digest != expected.digest,
            "continuation omitted pre-policy simulation configuration");
    corrupt = original;
    const auto policy_end = 55 + 4 * read_u32(corrupt, 51);
    corrupt[policy_end] ^= 1; // Included native semantic clock after the policy.
    repair_footer(corrupt);
    require(continuation(corrupt, world.liquid_solver_policy()).digest != expected.digest,
            "continuation omitted post-policy physical state");
    corrupt = original;
    corrupt[corrupt.size() - 33] ^= 1; // Last included state byte before checksum.
    repair_footer(corrupt);
    require(continuation(corrupt, world.liquid_solver_policy()).digest != expected.digest,
            "continuation omitted terminal physical state");
}

void capture(World& world, const Fixture& f, Record& result) {
    append(result.tuples, world.tick_index());
    for (int y = 0; y < 32; ++y) for (int x = 0; x < 32; ++x) {
        const auto wx = f.offset + x, wy = f.offset + y;
        const auto m = world.stored_material(wx, wy);
        append(result.tuples, static_cast<std::uint8_t>(m));
        append(result.tuples, world.stored_state_a(wx, wy));
        append(result.tuples, world.stored_state_b(wx, wy));
        append(result.tuples, world.stored_temperature(wx, wy));
        result.fire_samples += m == Material::Fire;
        result.smoke_samples += m == Material::Smoke;
        result.wood_samples += m == Material::Wood;
    }
    const auto q = world.quantity_ledger();
    append(result.accounting, world.tick_index());
    append(result.accounting, q.baseline_water);
    append(result.accounting, q.water_visible);
    append(result.accounting, q.water_overfill);
    for (const auto count : q.material_cells) append(result.accounting, count);
    for (const auto count : q.prepared_material_cells) append(result.accounting, count);
    for (const auto& flow : q.kinds) {
        append(result.accounting, flow.produced); append(result.accounting, flow.consumed);
    }
    for (std::size_t i = 0; i < q.pair_rules.size(); ++i) {
        append(result.accounting, q.pair_rules[i].produced);
        append(result.accounting, q.pair_rules[i].consumed);
        append(result.accounting, q.pair_events[i]);
    }
    for (const auto& flow : q.kernel_rules) {
        append(result.accounting, flow.produced); append(result.accounting, flow.consumed);
    }
    const auto physical = world.physical_state_hash();
    append(result.physical, physical);
#ifndef OBJECTSHARD_BASELINE_ORACLE
    require(physical == PrecisionProbe::literal_physical_hash(world),
            "complete current physical hash differs from the literal byte oracle");
#endif
    const auto state = continuation(world.save_physical_state(), world.liquid_solver_policy());
    append(result.physical_continuation, state.bytes);
    for (const auto byte : state.digest) append(result.physical_continuation, byte);
    ++result.continuation_frames;
#ifdef OBJECTSHARD_CONTINUATION_TRACE
    std::cerr << "{\"name\":\"" << f.name << "\",\"tick\":" << world.tick_index()
              << ",\"bytes\":" << state.bytes << ",\"sha256\":\"" << Sha256::hex(state.digest) << "\"}\n";
#endif
    result.water_pair_events = 0;
    for (const auto events : q.pair_events) result.water_pair_events += events;
}

Record execute(const Fixture& f, SimulationBackend backend) {
    World world(config(backend));
    assert_policy_domain(world.liquid_solver_policy());
    populate(world, f);
    Record result;
    capture(world, f, result);
    for (int tick = 0; tick < f.ticks; ++tick) {
        (void)world.tick();
        require(!world.has_failed(), "actual World fixture failed");
#ifndef OBJECTSHARD_BASELINE_ORACLE
        if (f.recipe == 5 && tick == 0) {
            require(world.stored_material(10, 10) == Material::Smoke &&
                    world.stored_material(11, 10) == Material::Steam,
                    "Fire/Water pair lost precedence");
            require(world.stored_material(10, 11) == Material::CharredTimber &&
                    world.stored_state_b(10, 11) == 0 &&
                    world.stored_material(11, 11) == Material::Wood &&
                    world.stored_state_a(11, 11) == 24,
                    "brief splash failed to char the burning board and wet the unlit board");
        }
#endif
        capture(world, f, result);
    }
    if (f.recipe == 1) {
        require(result.fire_samples != 0, "Wood fixture produced no real Fire");
        require(result.smoke_samples != 0, "Fire fixture produced no real Smoke");
    }
    if (f.recipe == 2) {
        // Wood this far through its burn is left as Charred Timber by the douse.
        require(world.stored_material(f.offset + 11, f.offset + 11) == Material::CharredTimber &&
                world.stored_state_b(f.offset + 11, f.offset + 11) == 0,
                "actual neighboring Water did not extinguish Wood");
        require(world.stored_state_a(f.offset + 11, f.offset + 11) == 225 &&
                world.stored_temperature(f.offset + 11, f.offset + 11) == 617,
                "extinguishing reset material state or temperature");
    }
    return result;
}

struct Oracle { std::uint64_t tuples, accounting, physical; };
// Frozen from unchanged source 30e1cddd3d678456df10f52f7a2fb2210a9daaad.
// Hashes cover every intermediate tuple/tick, all ledger counters and complete
// physical state; serial and phased executions have separate original oracles.
constexpr std::array<Oracle, 16> kOracle{{
    {696560134201903317ULL, 8478589081798612443ULL, 7495025039529568421ULL},
    {5839831428092041478ULL, 4357082588986299519ULL, 18079868852383678880ULL},
    {13278900821021796051ULL, 4429197230748566275ULL, 9811387371455260284ULL},
    {4777073293096219322ULL, 10581633867887538112ULL, 15193295293428992889ULL},
    {8369273419383457497ULL, 13351936969552617926ULL, 17328091190029446653ULL},
    {16039525658929031671ULL, 16666702268689922910ULL, 1986010265946479235ULL},
    {260832018664934841ULL, 9230241232283154301ULL, 9908478963579571654ULL},
    {12695958861557438906ULL, 16895749110581388086ULL, 10437447394126641309ULL},
    {696560134201903317ULL, 8478589081798612443ULL, 11192219377850141224ULL},
    {14379627785132089748ULL, 4357082588986299519ULL, 10651387148093695520ULL},
    {13278900821021796051ULL, 4429197230748566275ULL, 18130917225667177167ULL},
    {4777073293096219322ULL, 10581633867887538112ULL, 16804675019495133161ULL},
    {6121205645387371745ULL, 1117234305621800906ULL, 4405116412261868900ULL},
    {10267702091617186240ULL, 16666702268689922910ULL, 1834804824362245059ULL},
    {11600240701383245702ULL, 4064363662676547356ULL, 16398493659801937234ULL},
    {12695958861557438906ULL, 16895749110581388086ULL, 8166614909325151134ULL},
}};

// Complete CYPS2 continuation bytes, excluding only the independently asserted
// liquid-policy envelope and its dependent, independently verified SHA256
// footer. Generated from actual original source 30e1cddd3d678456df10f52f7a2fb2210a9daaad,
// never from the cumulative implementation. Every initial and intermediate
// state contributes its byte count and all 32 SHA256 bytes to this trajectory.
constexpr std::array<std::uint64_t, 16> kOriginalContinuation{{
    7381375465681034675ULL,
    14160031285245713622ULL,
    13308497879681519671ULL,
    4788317229583584714ULL,
    4831018960207902127ULL,
    3456868347076993938ULL,
    7114954927632747739ULL,
    879158500008298655ULL,
    18349759250811924926ULL,
    9574505736215984360ULL,
    16956665938924713147ULL,
    10354098332347580055ULL,
    1449648170874040349ULL,
    7900256731505013812ULL,
    4688823438505170952ULL,
    8615944344957520829ULL,
}};

// REACTION-QUALITY-22 changed how Wood lights, burns and is doused. The rows above
// stay the original evidence and still hold for every fixture that law does not
// touch; these rows are the same measurements for the fixtures it does.
struct QualityLaw { std::size_t index; std::uint64_t tuples, accounting, continuation; };
constexpr std::array<QualityLaw, 8> kQualityLaw{{
    {1, 12767926476082738749ULL, 9558960977860364328ULL, 8460498069752776375ULL},
    {2, 17804654321021702875ULL, 11082311078590165827ULL, 14619362495272163393ULL},
    {5, 2467681173142694771ULL, 142754303223117210ULL, 15022105487269928066ULL},
    {6, 12274342566665537196ULL, 12051198740078701179ULL, 7527087149549825975ULL},
    {9, 8084573220735699654ULL, 11914205173396300391ULL, 11194592399387371021ULL},
    {10, 17804654321021702875ULL, 11082311078590165827ULL, 1088121566792816047ULL},
    {13, 2467681173142694771ULL, 142754303223117210ULL, 9676476074802601032ULL},
    {14, 13028451985264976264ULL, 6699177039246543636ULL, 12936195525213407392ULL},
}};
[[nodiscard]] const QualityLaw* quality_law([[maybe_unused]] std::size_t index) noexcept {
#ifndef OBJECTSHARD_BASELINE_ORACLE
    for (const auto& law : kQualityLaw) if (law.index == index) return &law;
#endif
    return nullptr;
}

#ifndef OBJECTSHARD_BASELINE_ORACLE
void shared_decisions_match_actual_stationary_world() {
    using namespace material_lifecycle;
    const auto wait = combustible(Material::Wood, 211, 1, false, true);
    require(!wait.write && wait.keep_active && wait.state_b == 1,
            "off-lane Water must not add a combustion opportunity");
    const auto wet = combustible(Material::Wood, 211, 1, true, true);
    require(wet.write && wet.material == Material::Wood && wet.state_a == 211 &&
            wet.state_b == 0 && !wet.sample_fire_emission,
            "Water extinction must precede last-burn consumption");
    const auto consumed = combustible(Material::Wood, 211, 1, true, false);
    require(consumed.material == Material::Empty && consumed.state_a == 0 && consumed.state_b == 0,
            "last burn consumes Wood without a synthetic Smoke product");
    const auto emits = combustible(Material::Wood, 211, 8, true, false);
    require(emits.material == Material::Wood && emits.state_b == 7 && emits.sample_fire_emission &&
            kWoodFireLifetime == 48, "Wood emission follows the pre-decrement eight-step cadence");
    // REACTION-QUALITY-22: contact lights dry fuel once, never restarts a burn, and
    // doused fuel refuses exactly as many offers as it holds damp.
    require(offer_fire(Material::Wood, 0, 0, 0).lights && !offer_fire(Material::Wood, 0, 1, 0).lights &&
            !offer_fire(Material::Wood, 0, 0, 255).lights && offer_fire(Material::Wood, 0, 0, 255, true).lights,
            "one offer lights dry Wood at its own rate and never relights burning Wood");
    require(offer_fire(Material::Wood, 1, 0, 0, true).dries && !offer_fire(Material::Wood, 1, 0, 0, true).lights &&
            offer_fire(Material::Wood, 211, 0, 0).lights && with_damp(211, kDouse) == 211 && with_damp(0, kDouse) == kDouse,
            "damp is a bounded refusal and never rewrites an older opaque payload");
    const auto held = smoke_lifetime(Material::Smoke, 100, 0, true);
    const auto rim = smoke_lifetime(Material::Smoke, 100, 4, true);
    const auto wisp = smoke_lifetime(Material::Smoke, 100, 8, true);
    require(held.state_a == 98 && rim.state_a == 95 && wisp.state_a == 91 &&
            smoke_lifetime(Material::Smoke, 100, 0, true, true).state_a == 98 &&
            smoke_lifetime(Material::Smoke, 100, 8, true, true).state_a == 82 &&
            smoke_lifetime(Material::Smoke, 9, 8, true).material == Material::Empty,
            "open air clears Smoke and a closed body of it holds");
    const auto pair = MaterialRules::pair_reaction(Material::Fire, Material::Water, 0);
    require(pair && pair->source_product == Material::Smoke && pair->target_product == Material::Steam,
            "shared source still uses the original oriented pair resolver");

    for (const auto material : {Material::Wood, Material::Fire, Material::Smoke}) {
        World world(config(SimulationBackend::SerialInPlace));
        constexpr std::int64_t x = -11, y = 7;
        world.reserve_region({-32, -16, 64, 64});
        for (std::int64_t dy = -1; dy <= 1; ++dy)
            for (std::int64_t dx = -1; dx <= 1; ++dx)
                if (dx || dy) world.set(x + dx, y + dy, Material::Wall);
        std::uint16_t a = material == Material::Wood ? 211 : 17;
        std::uint8_t b = material == Material::Wood ? 64 : 0;
        (void)world.set_cell_state(x, y, material, a, b);
        world.set_temperature(x, y, 417);
        PrecisionProbe::chemical_clock(world, 250, 250);
        Material current = material;
        for (std::uint64_t tick = 251; tick <= 550; ++tick) {
            Transition next{current, a, b};
            if (current == Material::Wood)
                next = combustible(current, a, b, lane_due(tick, x, y, kCombustionPeriod,
                                                          kCombustionStream), false);
            else if (current == Material::Fire) next = fire_lifetime(a);
            else if (current == Material::Smoke)
                next = smoke_lifetime(current, a, 0, lane_due(tick, x, y, kSmokePeriod, kSmokeStream));
            if (next.write) { current = next.material; a = next.state_a; b = next.state_b; }
            (void)world.tick();
            require(world.stored_material(x, y) == current && world.stored_state_a(x, y) == a &&
                    world.stored_state_b(x, y) == b,
                    "shared selected decisions differ from actual World execution");
            // Temperature is a wrapper/storage responsibility, not a new helper law.
            if (current != Material::Empty)
                require(world.stored_temperature(x, y) == 417,
                        "state-only lifecycle update altered retained temperature");
        }
    }
}
#endif
}

struct ReactionLaw { std::size_t index; std::uint64_t tuples, fire, smoke, wood; };
inline constexpr std::array<ReactionLaw, 12> kReactionLaw{{
    {1, 17045126072081370770ULL, 4512, 8282, 1531},  // wood_emission_and_products
    {3, 9947083777816795074ULL, 1, 160, 0},  // fire_expiry
    {4, 1942979239869490156ULL, 0, 1895, 0},  // crowded_smoke
    {5, 8335696925714641461ULL, 1, 96, 99},  // pair_precedence
    {6, 4926443804272797872ULL, 4560, 8297, 1531},  // negative_logical_coordinates
    {7, 288834751222692982ULL, 255, 266, 509},  // burn_across_epoch_wrap
    {9, 13286517082442885496ULL, 4560, 8361, 1531},  // wood_emission_and_products
    {11, 9947083777816795074ULL, 1, 160, 0},  // fire_expiry
    {12, 15035876694093362217ULL, 0, 1914, 0},  // crowded_smoke
    {13, 8335696925714641461ULL, 1, 96, 99},  // pair_precedence
    {14, 5234073823786166971ULL, 4608, 8384, 1531},  // negative_logical_coordinates
    {15, 288834751222692982ULL, 255, 266, 509},  // burn_across_epoch_wrap
}};

int main() {
    try {
        continuation_negative_controls();
#ifndef OBJECTSHARD_BASELINE_ORACLE
        shared_decisions_match_actual_stationary_world();
#endif
        std::size_t index = 0;
        std::cout << "{\"source_baseline\":\"30e1cddd3d678456df10f52f7a2fb2210a9daaad\","
                  << "\"policy_hash\":\"" << LiquidSolverPolicy{}.policy_hash_hex() << "\","
                  << "\"physical_comparison\":\"policy-bound complete CYPS2 continuation\",\"fixtures\":[";
        for (const auto backend : {SimulationBackend::SerialInPlace, SimulationBackend::PhasedInPlace}) {
            for (const auto& f : kFixtures) {
                const auto r = execute(f, backend);
                const auto* law = quality_law(index);
                auto tuples = law ? law->tuples : kOracle[index].tuples;
#ifndef OBJECTSHARD_BASELINE_ORACLE
                // The brief splash chars the burning board one tick earlier
                // in the mixed fixture under both schedules.
                // Keep the prior quality law and the single Water pair pinned.
                if (index == 5 || index == 13) {
                    require(tuples == 2467681173142694771ULL && f.recipe == 5,
                            "predecessor pair fixture changed");
                    require(r.wood_samples == 99 && r.fire_samples == 1 && r.smoke_samples == 96 &&
                            r.water_pair_events == 1, "workshop wetting changed the mixed Water pair");
                    tuples = 17315634917500890ULL;
                }
#endif
                // Fire now leaves a short, sooty Smoke, and Smoke thins at its open edges instead of ending at once
                // (28 December 2026). Only fixtures with Fire or Smoke alight in them may differ.
                for (const auto& row : kReactionLaw) if (row.index == index) {
                    require(f.recipe != 0 && f.recipe != 2, "a fixture without live Fire or Smoke changed");
                    require(r.fire_samples == row.fire && r.smoke_samples == row.smoke && r.wood_samples == row.wood,
                            "Fire, Smoke or Wood population changed");
                    tuples = row.tuples;
                }
                require(r.tuples == tuples, "World tuple/timing parity failed");
#ifndef OBJECTSHARD_BASELINE_ORACLE
                // The ledger includes both pages. Rows are (002 value, successor).
                const auto accounting = law ? law->accounting : kOracle[index].accounting;
                const auto continuation = law ? law->continuation : kOriginalContinuation[index];
                if (std::getenv("CYBERSAND_PRINT_SUCCESSOR")) {
                    std::cerr << "SUCCESSOR chemistry " << accounting << "ULL " << r.accounting << "ULL " << continuation << "ULL " << r.physical_continuation << "ULL\n";
                    ++index; continue;
                }
                const auto& next = district_successor::kChemistry[index];
                require(next[0] == accounting && next[1] == r.accounting, "World accounting parity failed");
                require(next[2] == continuation && next[3] == r.physical_continuation,
                        "World complete physical continuation differs from original source");
#else
                require(r.accounting == (law ? law->accounting : kOracle[index].accounting), "World accounting parity failed");
#endif
#ifdef OBJECTSHARD_BASELINE_ORACLE
                require(r.physical == kOracle[index].physical, "World activity/traversal parity failed");
#endif
#ifdef OBJECTSHARD_BASELINE_ORACLE
                require(r.physical_continuation == (law ? law->continuation : kOriginalContinuation[index]),
                        "World complete physical continuation differs from original source");
#endif
                require(r.continuation_frames == static_cast<std::uint64_t>(f.ticks + 1),
                        "World continuation omitted an intermediate frame");
                if (index) std::cout << ',';
                std::cout << "{\"name\":\"" << f.name << "\",\"backend\":" << static_cast<int>(backend)
                          << ",\"ticks\":" << f.ticks << ",\"tuples\":" << r.tuples
                          << ",\"accounting\":" << r.accounting << ",\"physical\":" << r.physical
                          << ",\"original_physical\":" << kOracle[index].physical
                          << ",\"physical_continuation\":" << r.physical_continuation
                          << ",\"continuation_frames\":" << r.continuation_frames
                          << ",\"fire_samples\":" << r.fire_samples << ",\"smoke_samples\":" << r.smoke_samples
                          << ",\"wood_samples\":" << r.wood_samples << ",\"pair_events\":" << r.water_pair_events << '}';
                ++index;
            }
        }
        std::cout << "],\"checks\":" << checks << ",\"failures\":0}\n";
        return 0;
    } catch (const std::exception& error) {
        std::cerr << "FAIL: " << error.what() << '\n';
        return 1;
    }
}
