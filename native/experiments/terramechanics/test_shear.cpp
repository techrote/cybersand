#include "shear.hpp"

#include <array>
#include <cstdint>
#include <iostream>
#include <limits>
#include <stdexcept>
#include <string>
#include <string_view>

namespace terrain = cybersand::terramechanics;

namespace {
void require(bool value, std::string_view message) {
    if (!value) throw std::runtime_error(std::string(message));
}

struct Cell {
    std::uint16_t material = 0;
    std::uint16_t state = 0;
    std::int16_t temperature = 200;
    bool mask = false;
    friend bool operator==(const Cell&, const Cell&) = default;
};

struct Grid {
    static constexpr std::int64_t width = 80;
    static constexpr std::int64_t height = 48;
    std::array<Cell, static_cast<std::size_t>(width * height)> cells{};
    std::uint32_t examination_calls = 0;
    std::uint32_t move_calls = 0;
    bool refuse_move = false;

    bool in_bounds(std::int64_t x, std::int64_t y) {
        ++examination_calls;
        return x >= 0 && y >= 0 && x < width && y < height;
    }
    Cell& at(std::int64_t x, std::int64_t y) {
        if (x < 0 || y < 0 || x >= width || y >= height)
            throw std::runtime_error("adapter read outside admitted bounds");
        return cells[static_cast<std::size_t>(y * width + x)];
    }
    const Cell& at(std::int64_t x, std::int64_t y) const {
        if (x < 0 || y < 0 || x >= width || y >= height)
            throw std::runtime_error("adapter read outside admitted bounds");
        return cells[static_cast<std::size_t>(y * width + x)];
    }
    bool is_empty(std::int64_t x, std::int64_t y) const { return at(x, y).material == 0; }
    bool is_blocked(std::int64_t x, std::int64_t y) const { return at(x, y).mask; }
    std::uint16_t material(std::int64_t x, std::int64_t y) const { return at(x, y).material; }
    bool supports(std::int64_t x, std::int64_t y) const {
        return material(x, y) != 0 && material(x, y) != 3;
    }
    bool move(std::int64_t sx, std::int64_t sy, std::int64_t dx, std::int64_t dy) {
        ++move_calls;
        if (refuse_move || is_empty(sx, sy) || !is_empty(dx, dy) ||
            is_blocked(sx, sy) || is_blocked(dx, dy)) return false;
        at(dx, dy) = at(sx, sy);
        at(sx, sy) = Cell{};
        return true;
    }
    void ground(std::int64_t level = 24, std::uint16_t material_id = 2) {
        for (std::int64_t y = level; y < height; ++y) {
            for (std::int64_t x = 0; x < width; ++x)
                at(x, y) = Cell{material_id, static_cast<std::uint16_t>(x + y), 200, false};
        }
    }
    std::array<std::uint32_t, 256> populations() const {
        std::array<std::uint32_t, 256> result{};
        for (const auto& cell : cells) ++result[cell.material];
        return result;
    }
};

terrain::TransferRequest source(std::int64_t x = 40, std::int64_t y = 24,
                           std::int8_t direction = 1) {
    return {x, y, 36, 44, direction, 8, 16};
}

void consolidated_erosion_dose() {
    using terrain::consolidation_work_scale_q8;
    require(consolidation_work_scale_q8(0,160,0)==256, "virgin bed unchanged");
    require(consolidation_work_scale_q8(65280,160,0)==96, "dry compacted clay resistance");
    require(consolidation_work_scale_q8(65280,160,255)>96, "wetting reduces consolidation");
    require(consolidation_work_scale_q8(65280,48,0)>96, "material-dependent resistance");
    require(consolidation_work_scale_q8(65535,65535,0)==64, "bounded work scale");
    terrain::ShearParameters params;
    terrain::ShearInput input{256,16,256,128,256,128};
    terrain::ShearState original, compacted, split;
    std::uint32_t original_cells=0, compacted_cells=0, split_cells=0;
    for (int i=0;i<32;++i) {
        input.erosion_work_scale_q8=256;
        const auto a=terrain::evaluate_shear(input,params,original);
        input.erosion_work_scale_q8=96;
        const auto b=terrain::evaluate_shear(input,params,compacted);
        require(a.valid && b.valid && a.traction_limit_q8==b.traction_limit_q8 &&
                a.traction_proxy_q8==b.traction_proxy_q8 &&
                a.resistance_proxy_q8==b.resistance_proxy_q8,
                "consolidation does not increase or reduce reported mechanical traction");
        original_cells+=a.requested_cells; compacted_cells+=b.requested_cells;
        input.duration_q8=128;
        for (int k=0;k<2;++k) split_cells+=terrain::evaluate_shear(input,params,split).requested_cells;
        input.duration_q8=256;
    }
    require(original_cells==32 && compacted_cells==12 && split_cells==12 &&
            split.fractional_dose_q24==compacted.fractional_dose_q24,
            "dose reduction and exact fixed-state time subdivision");
    const auto before=compacted;
    input.erosion_work_scale_q8=257;
    require(!terrain::evaluate_shear(input,params,compacted).valid &&
            before.fractional_dose_q24==compacted.fractional_dose_q24 &&
            before.resistance_identity==compacted.resistance_identity,
            "invalid scale refused without history mutation");
}

void shear_rates_and_pressure() {
    terrain::ShearParameters parameters;
    terrain::ShearInput input{256, 16, 256, 128, 256, 128};
    terrain::ShearState ordinary_state;
    const auto ordinary = terrain::evaluate_shear(input, parameters, ordinary_state);
    require(ordinary.valid && ordinary.requested_cells == 1, "unit slip excavation");
    input.slip_speed_q8 = 32 * 256;
    terrain::ShearState spin_state;
    const auto spinning = terrain::evaluate_shear(input, parameters, spin_state);
    require(spinning.requested_cells == 32, "high slip causally increases displacement demand");
    require(spinning.traction_proxy_q8 < ordinary.traction_proxy_q8,
            "high slip softens traction proxy after mobilization");
    input.area = 64;
    terrain::ShearState wide_state;
    const auto wide = terrain::evaluate_shear(input, parameters, wide_state);
    require(wide.requested_cells < spinning.requested_cells, "wide footprint lowers pressure");

    input.body_speed_q8 = 0;
    terrain::ShearState stuck_state;
    const auto stuck = terrain::evaluate_shear(input, parameters, stuck_state);
    require(stuck.requested_cells > 0 && stuck.resistance_proxy_q8 == 0,
            "stationary spinning can excavate without invented translation");
    input.slip_speed_q8 = 0;
    input.body_speed_q8 = 512;
    terrain::ShearState rolling_state;
    const auto rolling = terrain::evaluate_shear(input, parameters, rolling_state);
    require(rolling.valid && rolling.requested_cells == 0 && rolling.traction_limit_q8 > 0,
            "zero relative slip requests no shear excavation");
}

void shear_fractional_and_split_duration() {
    terrain::ShearParameters parameters;
    parameters.excavation_resistance = 1;
    terrain::ShearInput input{1, 4, 128, 0, 256, 128};
    terrain::ShearState state;
    std::uint32_t requested = 0;
    for (int step = 0; step < 8; ++step) {
        const auto result = terrain::evaluate_shear(input, parameters, state);
        require(result.valid, "fractional input valid");
        requested += result.requested_cells;
    }
    require(requested == 1 && state.fractional_dose_q24 == 0,
            "fractional work survives seven subcell requests");
    input = {130, 7, 335, 0, 256, 128};
    parameters.excavation_resistance = 16;
    terrain::ShearState full_state;
    const auto full = terrain::evaluate_shear(input, parameters, full_state);
    input.duration_q8 = 128;
    terrain::ShearState split_state;
    const auto first = terrain::evaluate_shear(input, parameters, split_state);
    const auto second = terrain::evaluate_shear(input, parameters, split_state);
    require(full.requested_cells == first.requested_cells + second.requested_cells &&
            full_state.fractional_dose_q24 == split_state.fractional_dose_q24,
            "duration subdivision preserves integrated shear dose");
}

void shear_pathologies_and_reversal() {
    terrain::ShearParameters parameters;
    terrain::ShearInput input{1'000'000, 1, 16'384, 16'384, 256, 3};
    terrain::ShearState state;
    for (int i = 0; i < 20'000; ++i) {
        input.slip_speed_q8 = (i & 1) == 0 ? 16'384 : -16'384;
        const auto result = terrain::evaluate_shear(input, parameters, state);
        require(result.valid && result.requested_cells == 3 && result.saturated_cells > 0,
                "stationary extreme requests are capped each call");
        require(state.fractional_dose_q24 < 16ULL * (1ULL << 24U),
                "no unbounded work debt");
    }
    auto prior = state;
    input.load = 0;
    require(terrain::evaluate_shear(input, parameters, state).requested_cells == 0 &&
            state.fractional_dose_q24 == prior.fractional_dose_q24,
            "zero load produces no excavation");
    input.load = std::numeric_limits<std::uint32_t>::max();
    require(!terrain::evaluate_shear(input, parameters, state).valid, "enormous load refused");
    input.load = 100;
    input.slip_speed_q8 = std::numeric_limits<std::int32_t>::min();
    require(!terrain::evaluate_shear(input, parameters, state).valid, "signed minimum speed refused");
    require(state.fractional_dose_q24 == prior.fractional_dose_q24,
            "invalid input preserves fractional state");
    input = {100, 8, 768, 512, 256, 128};
    terrain::ShearState positive_state;
    const auto positive = terrain::evaluate_shear(input, parameters, positive_state);
    input.slip_speed_q8 *= -1;
    input.body_speed_q8 *= -1;
    terrain::ShearState negative_state;
    const auto negative = terrain::evaluate_shear(input, parameters, negative_state);
    require(positive.requested_cells == negative.requested_cells &&
            positive.traction_proxy_q8 == negative.traction_proxy_q8 &&
            positive.resistance_proxy_q8 == negative.resistance_proxy_q8,
            "reversal is sign symmetric");
    parameters.excavation_resistance = 17;
    require(!terrain::evaluate_shear(input, parameters, positive_state).valid,
            "changed work threshold requires explicit state reset");
    parameters.friction_q8 = 512;
    parameters.cohesion_q8 = 65535;
    input.load = 1'000'000;
    input.area = 16'384;
    terrain::ShearState maximum_cohesion_state;
    const auto maximum_cohesion = terrain::evaluate_shear(input, parameters, maximum_cohesion_state);
    require(maximum_cohesion.valid && maximum_cohesion.traction_limit_q8 == 1'585'725'440U,
            "full Q8 cohesion range admits cohesive clay without overflowing traction");
}

void move_conserves_complete_cells() {
    Grid grid;
    grid.ground();
    grid.at(40, 24) = Cell{103, 621, -119, false};
    const auto before = grid.populations();
    const auto payload = grid.at(40, 24);
    terrain::TransferBudget budget;
    const auto result = terrain::transfer_to_berm(grid, source(), budget);
    require(result.outcome == terrain::TransferOutcome::Moved, "exposed surface excavates");
    require(result.dx == 45 && result.dy == 23, "first supported berth becomes berm");
    require(grid.at(result.dx, result.dy) == payload && grid.is_empty(40, 24),
            "material state and temperature preserved");
    require(grid.populations() == before, "per-material population conserved");
    require(result.removed_cells == 1 && result.deposited_cells == 1 &&
            result.lost_cells == 0 && result.transformed_cells == 0,
            "explicit move accounting");
    require(result.examined_cells == grid.examination_calls &&
            16'384U - budget.examinations_remaining == result.examined_cells,
            "every inspected cell is charged");
    require(budget.moves_remaining == 127 && grid.move_calls == 1,
            "one committed relocation consumes one move");
}

void blocked_sources_and_enclosed_routes() {
    Grid grid;
    grid.ground();
    grid.at(40, 24).mask = true;
    auto before = grid.cells;
    terrain::TransferBudget budget;
    auto result = terrain::transfer_to_berm(grid, source(), budget);
    require(result.outcome == terrain::TransferOutcome::SourceBlocked &&
            grid.cells == before && grid.move_calls == 0, "masked source refused");
    grid.at(40, 24).mask = false;
    for (std::int64_t y = 0; y < Grid::height; ++y)
        grid.at(43, y).material = 1;
    before = grid.cells;
    budget = {40'000, 128};
    result = terrain::transfer_to_berm(grid, source(), budget);
    require(result.outcome == terrain::TransferOutcome::NoBerth &&
            grid.cells == before && grid.move_calls == 0,
            "no relocation through full-height solid wall");
    for (std::int64_t y = 0; y < Grid::height; ++y) {
        grid.at(43, y).material = 0;
        grid.at(43, y).mask = true;
    }
    before = grid.cells;
    budget = {40'000, 128};
    result = terrain::transfer_to_berm(grid, source(), budget);
    require(result.outcome == terrain::TransferOutcome::NoBerth && grid.cells == before,
            "no relocation through full-height body mask");
}

void water_and_masked_destinations() {
    Grid grid;
    grid.ground();
    for (std::int64_t x = 45; x <= 52; ++x) {
        for (std::int64_t y = 24; y < Grid::height; ++y) grid.at(x, y).material = 3;
    }
    auto before = grid.cells;
    terrain::TransferBudget budget{40'000, 128};
    auto result = terrain::transfer_to_berm(grid, source(), budget);
    require(result.outcome == terrain::TransferOutcome::NoBerth && grid.cells == before,
            "water cannot create floating berm support");
    grid.ground();
    for (std::int64_t x = 45; x <= 52; ++x) grid.at(x, 23).mask = true;
    before = grid.cells;
    budget = {40'000, 128};
    result = terrain::transfer_to_berm(grid, source(), budget);
    require(result.outcome == terrain::TransferOutcome::NoBerth && grid.cells == before,
            "all masked destinations retain source");
}

void edge_budget_and_adapter_refusals() {
    Grid grid;
    grid.ground();
    const auto before = grid.cells;
    terrain::TransferBudget budget{1, 128};
    auto result = terrain::transfer_to_berm(grid, source(), budget);
    require(result.outcome == terrain::TransferOutcome::BudgetExhausted &&
            result.examined_cells == 1 && grid.cells == before,
            "read budget exhausts before mutation");
    budget = {64, 0};
    result = terrain::transfer_to_berm(grid, source(), budget);
    require(result.outcome == terrain::TransferOutcome::BudgetExhausted &&
            result.examined_cells == 0, "no move budget means no scanning");
    auto request = source(79);
    request.left = 76;
    request.right = 79;
    budget = {40'000, 128};
    result = terrain::transfer_to_berm(grid, request, budget);
    require(result.outcome == terrain::TransferOutcome::NoBerth && grid.cells == before,
            "finite world edge preserves material");
    request.sx = std::numeric_limits<std::int64_t>::max();
    budget = {40'000, 128};
    result = terrain::transfer_to_berm(grid, request, budget);
    require(result.outcome == terrain::TransferOutcome::InvalidRequest &&
            result.examined_cells == 0 && grid.cells == before,
            "extreme coordinates refused before arithmetic and reads");
    grid.refuse_move = true;
    result = terrain::transfer_to_berm(grid, source(), budget);
    require(result.outcome == terrain::TransferOutcome::MoveRefused &&
            result.removed_cells == 0 && result.deposited_cells == 0 && grid.cells == before,
            "adapter storage refusal cannot remove source");
}

void batch_validation_and_pivot() {
    Grid grid;
    grid.ground();
    const auto before = grid.cells;
    std::array<terrain::TransferRequest, 8> requests;
    for (std::size_t i = 0; i < requests.size(); ++i) {
        requests[i] = source(36 + static_cast<std::int64_t>(i), 24,
                             (i & 1U) == 0U ? std::int8_t{-1} : std::int8_t{1});
    }
    terrain::TransferBudget budget{40'000, 3};
    auto duplicate = requests;
    duplicate[7] = duplicate[0];
    auto result = terrain::transfer_batch(grid, duplicate, budget);
    require(!result.valid && result.processed == 0 && grid.cells == before,
            "whole batch duplicate validation precedes mutation");
    auto mismatch = requests;
    mismatch[7].right = 45;
    result = terrain::transfer_batch(grid, mismatch, budget);
    require(!result.valid && grid.cells == before, "shared footprint invariant checked");
    const auto populations = grid.populations();
    result = terrain::transfer_batch(grid, requests, budget);
    require(result.valid && result.moved == 3 && budget.moves_remaining == 0,
            "pivot source batch respects endpoint cap");
    require(grid.populations() == populations, "pivot conserves every material");
    require(result.rows[0].dx < 36 && result.rows[1].dx > 44,
            "pivot sends cells to both footprint edges");
}

void bounded_cyclic_berth_preference() {
    Grid grid;
    grid.ground();
    const auto populations = grid.populations();
    auto request = source();
    request.search_start = 3;
    terrain::TransferBudget budget;
    auto result = terrain::transfer_to_berm(grid, request, budget);
    require(result.outcome == terrain::TransferOutcome::Moved &&
            result.dx == 48 && result.dy == 23 && grid.populations() == populations,
            "cyclic offset disperses a parcel to the chosen supported berm column");
    const auto before = grid.cells;
    request = source(41);
    request.search_start = request.margin;
    result = terrain::transfer_to_berm(grid, request, budget);
    require(result.outcome == terrain::TransferOutcome::InvalidRequest &&
            result.examined_cells == 0 && grid.cells == before,
            "invalid cyclic offset refused before any reads or writes");
}

void known_berth_under_overhead_mask() {
    Grid grid;
    grid.ground();
    for (int y=24;y<28;++y) grid.at(45,y)=Cell{};
    for (int x=39;x<=46;++x) for (int y=9;y<=20;++y) grid.at(x,y).mask=true;
    auto request=source(); request.margin=1; request.maximum_deposit_rise=0;
    const auto before=grid.cells;
    terrain::TransferBudget budget{4096,1};
    require(terrain::transfer_to_berm(grid,request,budget).outcome!=terrain::TransferOutcome::Moved && grid.cells==before,
            "unknown berth scan cannot tunnel through overhead body");
    request.required_deposit_y=27;
    budget={4096,1};
    auto blocked=grid;
    for (int y=21;y<=28;++y) blocked.at(43,y).mask=true;
    const auto blocked_before=blocked.cells;
    require(terrain::transfer_to_berm(blocked,request,budget).outcome!=terrain::TransferOutcome::Moved && blocked.cells==blocked_before,
            "exact observed berth cannot bypass an occupied actual route");
    auto occupied=grid; occupied.at(45,27).mask=true;
    const auto occupied_before=occupied.cells;
    budget={4096,1};
    require(terrain::transfer_to_berm(occupied,request,budget).outcome!=terrain::TransferOutcome::Moved && occupied.cells==occupied_before,
            "exact observed berth cannot bypass destination mask");
    auto stale=grid;stale.at(45,28)=Cell{};
    const auto stale_before=stale.cells;
    budget={4096,1};
    require(terrain::transfer_to_berm(stale,request,budget).outcome!=terrain::TransferOutcome::Moved && stale.cells==stale_before,
            "exact observed berth refuses vanished support");
    budget={4096,1};
    const auto result=terrain::transfer_to_berm(grid,request,budget);
    require(result.outcome==terrain::TransferOutcome::Moved && result.dx==45 && result.dy==27 &&
            grid.at(45,27)==before[24*Grid::width+40] && grid.is_empty(40,24) &&
            result.examined_cells<=4096 && budget.moves_remaining==0,
            "direct verified downhill berth uses only its clear low route and preserves tuple");
}

void cached_source_clearance_under_stationary_hull() {
    Grid initial;
    initial.ground();
    initial.at(40,20).mask=true;
    for (int y=21;y<=23;++y) initial.at(48,y).mask=true;
    auto request=source();
    request.search_start=7; // blocked distant berth before nearer legal one
    auto original=initial, candidate=initial;
    terrain::TransferBudget a{4096,1}, b{4096,1};
    const auto legacy=terrain::transfer_to_berm(original,request,a);
    request.reuse_source_clearance=true;
    const auto optimized=terrain::transfer_to_berm(candidate,request,b);
    require(legacy.outcome==terrain::TransferOutcome::Moved &&
            optimized.outcome==legacy.outcome && optimized.dx==legacy.dx &&
            optimized.dy==legacy.dy && candidate.cells==original.cells &&
            candidate.populations()==initial.populations(), "same first legal berth and full tuple census");
    require(optimized.examined_cells<legacy.examined_cells &&
            candidate.examination_calls==optimized.examined_cells,
            "actual source prefix inspection savings, not uncounted reads");
    const auto limited=optimized.examined_cells;
    auto tight_old=initial, tight_new=initial;
    terrain::TransferBudget c{limited,1}, d{limited,1};
    request.reuse_source_clearance=false;
    const auto old_limited=terrain::transfer_to_berm(tight_old,request,c);
    request.reuse_source_clearance=true;
    const auto new_limited=terrain::transfer_to_berm(tight_new,request,d);
    require(old_limited.outcome==terrain::TransferOutcome::BudgetExhausted &&
            tight_old.cells==initial.cells && new_limited.outcome==terrain::TransferOutcome::Moved &&
            tight_new.cells==candidate.cells && d.moves_remaining==0,
            "bounded witness: legal relocation recovered without extra budget");
    std::cout << "V8_SOURCE_PREFIX_WITNESS " << legacy.examined_cells << ' '
              << optimized.examined_cells << ' ' << optimized.dx << ' ' << optimized.dy << '\n';
    // Broad deterministic parity with ample budgets, across variable roofs,
    // obstacles, lift heights, signed direction and known/unknown berths.
    std::uint32_t state=0x41ab23cdU;
    auto random=[&]() { state=1664525U*state+1013904223U; return state; };
    for (int i=0;i<2048;++i) {
        Grid first; first.ground();
        for (int j=0;j<36;++j) {
            const auto x=static_cast<int>(random()%35U)+23;
            const auto y=static_cast<int>(random()%18U)+6;
            first.at(x,y).mask=true;
        }
        auto second=first;
        auto r=source(40,24,(i&1)?-1:1);
        r.height=static_cast<std::uint8_t>(1+random()%16U);
        r.search_start=static_cast<std::uint8_t>(random()%r.margin);
        if (i%3==0) r.required_deposit_y=23;
        terrain::TransferBudget e{65536,1}, f{65536,1};
        const auto x=terrain::transfer_to_berm(first,r,e);
        r.reuse_source_clearance=true;
        const auto y=terrain::transfer_to_berm(second,r,f);
        require(x.outcome==y.outcome && x.dx==y.dx && x.dy==y.dy && first.cells==second.cells &&
                x.removed_cells==y.removed_cells && y.examined_cells<=x.examined_cells &&
                second.examination_calls==y.examined_cells,
                "V8 randomized ample-budget exact route/census parity");
    }
    std::cout << "V8_SOURCE_PREFIX_PARITY 2048\n";
}

void deterministic_spinning_with_bounded_examinations() {
    Grid first;
    first.ground();
    Grid second = first;
    const auto before = first.populations();
    std::uint32_t moved = 0;
    for (int tick = 0; tick < 4096; ++tick) {
        const auto sx = 36 + tick % 9;
        std::int64_t sy = 24;
        while (sy < Grid::height && first.is_empty(sx, sy)) ++sy;
        if (sy == Grid::height) sy = Grid::height - 1;
        auto request = source(sx, sy, (tick & 1) == 0 ? std::int8_t{1} : std::int8_t{-1});
        terrain::TransferBudget first_budget{4096, 1}, second_budget{4096, 1};
        const auto a = terrain::transfer_to_berm(first, request, first_budget);
        const auto b = terrain::transfer_to_berm(second, request, second_budget);
        require(a.outcome == b.outcome && a.dx == b.dx && a.dy == b.dy &&
                a.examined_cells == b.examined_cells && first.cells == second.cells,
                "long reversal sequence deterministic");
        require(a.examined_cells <= 4096 && a.removed_cells <= 1,
                "every long-run call stays bounded");
        moved += a.removed_cells;
    }
    require(moved > 9 && first.populations() == before, "long spin changes matter without loss");
}
}  // namespace

int main() {
    try {
        consolidated_erosion_dose();
        shear_rates_and_pressure();
        shear_fractional_and_split_duration();
        shear_pathologies_and_reversal();
        move_conserves_complete_cells();
        blocked_sources_and_enclosed_routes();
        water_and_masked_destinations();
        edge_budget_and_adapter_refusals();
        batch_validation_and_pivot();
        bounded_cyclic_berth_preference();
        known_berth_under_overhead_mask();
        cached_source_clearance_under_stationary_hull();
        deterministic_spinning_with_bounded_examinations();
        std::cout << "terramechanics shear: 13 groups passed; 20000 dose steps and 4096 deterministic transfers\n";
        return 0;
    } catch (const std::exception& error) {
        std::cerr << "terramechanics shear failure: " << error.what() << '\n';
        return 1;
    }
}
