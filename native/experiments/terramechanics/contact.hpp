#pragma once

#include <cstdint>

namespace cybersand::terramechanics {

// Side-view contact: width along x, explicit out-of-plane width for area.
// Speeds are signed cells per simulation tick, Q8. Slip is belt/ground relative
// speed, so a stationary spinning fixture can have velocity=0 and slip!=0.
// The caller supplies each discrete contact; high speed never expands a scan.
struct Contact {
    std::int64_t left = 80;
    std::int64_t surface_y = 64;
    std::uint16_t width = 16;
    std::uint16_t out_of_plane_width = 1;
    std::uint32_t normal_load = 1024;
    std::int32_t velocity_q8 = 256;
    std::int32_t slip_q8 = 0;
    std::uint16_t duration_q8 = 256;
    bool pivot = false;
};

}  // namespace cybersand::terramechanics
