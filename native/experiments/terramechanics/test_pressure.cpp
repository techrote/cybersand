#include "pressure.hpp"
#include <cstdint>
#include <iostream>
#include <limits>
#include <stdexcept>

namespace {
using namespace cybersand::terramechanics;
std::uint64_t assertions = 0;
void require(bool v, const char* m) { ++assertions; if (!v) throw std::runtime_error(m); }

void footprint_and_load() {
    const PressureLaw law{};
    PressureInput in{768, 4, 0, 0, 0, 0};
    const auto narrow = evaluate_pressure(law, in);
    in.effective_area = 16;
    const auto wide = evaluate_pressure(law, in);
    in.effective_area = 64;
    const auto broad = evaluate_pressure(law, in);
    require(narrow.pressure_q8 == 192U*256U && wide.pressure_q8 == 48U*256U,
        "pressure differs from load/area");
    require(narrow.target_sinkage_q8 > wide.target_sinkage_q8 &&
        wide.target_sinkage_q8 > broad.target_sinkage_q8, "footprint has no effect");
    require(broad.support_q8 == 256 && broad.target_sinkage_q8 == 0, "broad support");
    require(narrow.additional_sinkage_q8 == 0 && narrow.compaction_next_q8 == 0,
        "zero duration mutated history");
    std::uint32_t p = 0, z = 0;
    in.effective_area = 8;
    for (std::uint32_t load = 1; load <= 8192; load += 17) {
        in.normal_load = load;
        const auto r = evaluate_pressure(law, in);
        require(r.valid && r.pressure_q8 >= p && r.target_sinkage_q8 >= z,
            "nonmonotonic load");
        p = r.pressure_q8; z = r.target_sinkage_q8;
    }
}

void equilibrium_and_rigid() {
    PressureLaw law;
    law.compaction_rate = 0;
    PressureInput in{768, 4, 0, 0, 256, 0};
    for (int tick = 0; tick < 512; ++tick) {
        const auto r = evaluate_pressure(law, in);
        require(r.additional_sinkage_q8 <= 1024, "rate cap");
        // The integrated World must credit only measured successful moves.
        in.existing_sinkage_q8 += r.additional_sinkage_q8;
    }
    const auto eq = evaluate_pressure(law, in);
    require(in.existing_sinkage_q8 == 14U*256U && eq.additional_sinkage_q8 == 0 &&
        eq.support_q8 == 256, "stationary equilibrium never stops");
    in.existing_sinkage_q8 = 0;
    in.normal_load = kMaximumPressureLoad; in.effective_area = 1;
    const auto deep = evaluate_pressure(law, in);
    in.existing_sinkage_q8 = deep.target_sinkage_q8;
    const auto capped = evaluate_pressure(law, in);
    require(deep.sinkage_limited && deep.target_sinkage_q8 == 16U*256U &&
        capped.additional_sinkage_q8 == 0 && capped.support_q8 < 256,
        "depth cap fabricated support or continued digging");
    law.rigid = true;
    const auto rock = evaluate_pressure(law, in);
    require(rock.support_q8 == 256 && rock.target_sinkage_q8 == 0 &&
        rock.additional_sinkage_q8 == 0 && rock.compaction_next_q8 == 0, "rigid rock");
}

void compaction_and_subdivision() {
    PressureLaw law{};
    PressureInput in{640, 8, 0, 0, 0, 0};
    std::uint32_t z = kMaximumSinkageQ8;
    std::uint16_t support = 0;
    for (std::uint32_t c = 0; c <= 255; ++c) {
        in.compaction_q8 = c*256U;
        const auto r = evaluate_pressure(law, in);
        require(r.target_sinkage_q8 <= z && r.support_q8 >= support &&
            r.compaction_next_q8 == in.compaction_q8, "compaction monotonicity");
        z = r.target_sinkage_q8; support = r.support_q8;
    }
    in.compaction_q8 = 0; in.duration_q8 = 256;
    for (int pass = 0; pass < 20; ++pass) {
        const auto r = evaluate_pressure(law, in);
        require(r.compaction_next_q8 >= in.compaction_q8, "lost pass history");
        in.compaction_q8 = r.compaction_next_q8;
        in.compaction_residual = r.compaction_residual;
    }
    require(in.compaction_q8 > 0, "passes did not compact");
    in.normal_load = 0;
    require(evaluate_pressure(law, in).compaction_next_q8 == in.compaction_q8,
        "unloading erased history");

    law.bearing = 11; law.compaction_rate = 3;
    PressureInput whole{17, 3, 0, 9U*256U+7U, 256, 91};
    const auto once = evaluate_pressure(law, whole);
    auto split = whole; split.duration_q8 = 1;
    for (int step = 0; step < 256; ++step) {
        const auto r = evaluate_pressure(law, split);
        split.compaction_q8 = r.compaction_next_q8;
        split.compaction_residual = r.compaction_residual;
    }
    require(split.compaction_q8 == once.compaction_next_q8 &&
        split.compaction_residual == once.compaction_residual &&
        split.compaction_q8 > whole.compaction_q8, "tiny-duration integral lost");
    split.duration_q8 = 0;
    const auto pause = evaluate_pressure(law, split);
    require(pause.compaction_next_q8 == split.compaction_q8 &&
        pause.compaction_residual == split.compaction_residual, "pause consumed residual");
    whole.compaction_q8 = kMaximumCompactionQ8-1U; whole.compaction_residual = 255;
    const auto saturated = evaluate_pressure(law, whole);
    require(saturated.compaction_next_q8 == kMaximumCompactionQ8 &&
        saturated.compaction_residual == 0, "compaction saturation overflow");
}

void absence_and_extremes() {
    PressureLaw law{};
    PressureInput in{100, 0, 0, 1024, 256, 49};
    const auto absent = evaluate_pressure(law, in);
    require(absent.pressure_q8 == 0 && absent.support_q8 == 0 &&
        absent.target_sinkage_q8 == 0 && absent.additional_sinkage_q8 == 0 &&
        absent.compaction_next_q8 == in.compaction_q8 &&
        absent.compaction_residual == in.compaction_residual, "invented contact");
    const auto max = std::numeric_limits<std::uint32_t>::max();
    in = {max, max, max, max, max, std::numeric_limits<std::uint16_t>::max()};
    const auto extreme = evaluate_pressure(law, in);
    require(extreme.valid && extreme.clamped &&
        extreme.pressure_q8 <= kMaximumPressureQ8 &&
        extreme.target_sinkage_q8 <= kMaximumSinkageQ8 &&
        extreme.compaction_next_q8 == kMaximumCompactionQ8 &&
        extreme.support_q8 <= 256, "unsigned bounds escaped");
    in = {max, 1, 0, 0, 256, 0};
    const auto tiny = evaluate_pressure(law, in);
    require(tiny.clamped && tiny.sinkage_limited &&
        tiny.additional_sinkage_q8 <= 1024, "huge load/tiny footprint");
    law.bearing = 0;
    require(!evaluate_pressure(law, in).valid, "zero bearing admitted");
    law.bearing = 1; law.stiffness_per_cell = 0;
    require(!evaluate_pressure(law, in).valid, "zero stiffness admitted");
    law.rigid = true;
    require(evaluate_pressure(law, in).valid, "rigid zero stiffness refused");
    law = {}; law.max_sinkage_cells = 255;
    const auto over = evaluate_pressure(law, in);
    require(over.clamped && over.target_sinkage_q8 <= kMaximumSinkageQ8, "law cap escaped");
}
}  // namespace

int main() {
    try {
        footprint_and_load(); equilibrium_and_rigid();
        compaction_and_subdivision(); absence_and_extremes();
        std::cout << "terramechanics pressure PASS: " << assertions << " assertions\n";
        return 0;
    } catch (const std::exception& e) {
        std::cerr << "terramechanics pressure FAIL: " << e.what() << '\n';
        return 1;
    }
}
