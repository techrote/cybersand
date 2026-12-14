#include "cybersand/water_normalization.hpp"

#include <array>
#include <iostream>
#include <limits>
#include <stdexcept>

namespace {
unsigned checks = 0;
void check(bool accepted, const char* reason) {
    ++checks;
    if (!accepted) throw std::runtime_error(reason);
}
bool descriptor(std::uint32_t width, std::uint32_t height,
                std::int64_t x = 0, std::int64_t y = 0) {
    cybersand::setup::SetupDescriptor input;
    input.domain = {x,y,width,height};
    try { cybersand::setup::validate_setup_descriptor(input); return true; }
    catch (const std::invalid_argument&) { return false; }
}
bool prepare(std::uint32_t width, std::uint32_t height, std::size_t cells,
             std::uint32_t side) {
    using namespace cybersand;
    using namespace cybersand::normalization;
    FinalSetupInput input;
    input.mass_bits = 8;
    input.ambient_temperature = 200;
    input.setup.domain = {0,0,width,height};
    input.cells = {{0,0,Material::Water,255,0,200},
                   {static_cast<std::int64_t>(width)-1,static_cast<std::int64_t>(height)-1,Material::Sand,0,0,200}};
    return std::holds_alternative<PreparedSetup>(PreparedSetup::prepare(input,
        WaterQuantityRegime::Fractional,NormalizationOptIn::None,{cells,side}));
}
}

int main() try {
    // Post-976 keeps main's existing finite-canvas contract. The donor's
    // 8192x2048 stretch canvas was never general gameplay-qualified and is
    // intentionally refused rather than expanding the admitted World here.
    constexpr std::size_t maximum_cells = 8'388'608;
    static_assert(cybersand::setup::kMaximumFiniteSetupCells == maximum_cells);
    for (const auto dimensions : {std::array<std::uint32_t,2>{512,512}, {1024,1024},
             {2048,512},{2048,1024},{4096,1024},{8192,1024},{4096,2048}}) {
        const auto width=dimensions[0], height=dimensions[1];
        check(descriptor(width,height),"supported finite aircraft canvas descriptor");
        check(prepare(width,height,std::size_t{width}*height,std::max(width,height)),
              "sparse native payload prepares at supported aircraft canvas bounds");
    }
    check(!descriptor(0,1024) && !descriptor(1024,0),"empty domain refused");
    check(!descriptor(8193,1024) && !descriptor(1024,8193),"over-maximum side refused");
    check(!descriptor(8192,8192),"side allowance cannot create unbounded square world");
    check(!descriptor(8192,1025),"area above 8,388,608 cells refused");
    check(!descriptor(8192,2048),"historical unqualified stretch canvas remains refused");
    check(!descriptor(8192,1024,std::numeric_limits<std::int64_t>::max()-8000,0),"coordinate overflow refused");
    check(descriptor(8192,1024,-8192,-1024),"representable negative domain offset remains legal");
    check(!prepare(1024,1024,maximum_cells+1,8192),"over-budget tuple allowance refused even for sparse input");
    check(!prepare(8192,1024,1024*1024,1024),"legacy default budget cannot silently admit extended canvas");
    check(!prepare(8192,8192,maximum_cells,8192),"large sparse descriptor cannot bypass area limit");
    std::cout << "PIXELFLYERS_WORLD_ADMISSION {\"checks\":" << checks
              << ",\"failures\":0,\"maximum_side\":8192,\"maximum_cells\":8388608,"
                 "\"scope\":\"native domain and sparse-payload preparation bounds; not full-world allocation or traversal\"}\n";
    return 0;
} catch (const std::exception& error) {
    std::cerr << "PIXELFLYERS_WORLD_ADMISSION failed after " << checks << ": " << error.what() << '\n';
    return 1;
}
