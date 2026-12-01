#include "cybersand/granular_contact_response.hpp"

#include <array>
#include <cmath>
#include <iostream>
#include <stdexcept>

namespace {
unsigned checks = 0;
void check(bool ok, const char* label) {
    ++checks;
    if (!ok) throw std::runtime_error(label);
}
}

int main() try {
    using namespace cybersand::gcr;
    static_assert(kCompoundShapes == 128);
    std::array<Bin, kCompoundBins> bins{};
    std::array<const Bin*, kCompoundBins + 1> pointers{};
    CompoundWorkspace workspace;
    const Body body{{2,20},{},.3,5,1000,.4};
    for (std::size_t i=0; i<bins.size(); ++i) {
        auto& bin = bins[i];
        const double x = double(i % 32) - 15.5;
        const double y = double(i / 32) * .1;
        bin.add({x-.2,y},{0,-1},{});
        bin.add({x+.2,y},{0,-1},{});
        pointers[i] = &bin;
    }
    const auto maximum = solve_compound(body,{pointers.data(),kCompoundBins},workspace,100,5,20);
    check(maximum.bins == 1024, "all 128 rectangle contact-bin groups retained");
    check(maximum.nodes == 2048, "two quadrature nodes per maximum bin retained");
    check(maximum.updates == 8 * maximum.nodes, "bounded eight contact update passes");
    check(!maximum.passive_rejected, "maximum contact workspace accepts passive solve");
    check(std::isfinite(maximum.impulse.x) && std::isfinite(maximum.impulse.y) && std::isfinite(maximum.torque),
          "maximum solve remains finite");
    check(maximum.energy_after <= maximum.energy_before + 1e-8, "passive solve does not add kinetic energy");
    check(maximum.normal <= 100.0000001, "compound owner shares one bounded load budget");
    pointers.back() = &bins.front();
    const auto over = solve_compound(body,pointers,workspace,100,5,20);
    check(over.passive_rejected && over.nodes == 0 && over.scale == 0, "over-capacity request refuses before writes");
    pointers[17] = nullptr;
    const auto invalid = solve_compound(body,{pointers.data(),kCompoundBins},workspace,100,5,20);
    check(invalid.passive_rejected && invalid.nodes == 0, "null source refuses before writes");
    pointers[17] = &bins[17];
    // Workspace capacity cannot alter arithmetic of existing short rosters.
    const auto legacy = solve_compound(body,{pointers.data(),8},workspace,20,1,20);
    for (std::size_t i=8; i<bins.size(); ++i) bins[i] = {};
    const auto padded = solve_compound(body,{pointers.data(),kCompoundBins},workspace,20,1,20);
    check(legacy.impulse.x == padded.impulse.x && legacy.impulse.y == padded.impulse.y &&
          legacy.torque == padded.torque && legacy.energy_after == padded.energy_after,
          "unused expanded workspace preserves legacy arithmetic exactly");
    std::cout << "PIXELFLYERS_COMPOUND_NATIVE {\"checks\":" << checks
              << ",\"failures\":0,\"rectangles\":128,\"contact_bins\":" << maximum.bins
              << ",\"contact_nodes\":" << maximum.nodes
              << ",\"workspace_bytes\":" << sizeof(workspace)
              << ",\"energy_before\":" << maximum.energy_before
              << ",\"energy_after\":" << maximum.energy_after << "}\n";
    return 0;
} catch (const std::exception& error) {
    std::cerr << "PIXELFLYERS_COMPOUND_NATIVE failed after " << checks << ": " << error.what() << '\n';
    return 1;
}
