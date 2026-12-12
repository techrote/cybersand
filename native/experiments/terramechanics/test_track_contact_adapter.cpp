#include "track_contact_adapter.hpp"

#include <algorithm>
#include <array>
#include <iostream>
#include <limits>
#include <stdexcept>
#include <string>

namespace terrain = cybersand::terramechanics;
using terrain::TrackContactRow;
using S = terrain::TrackContactStatus;

int main() {
    unsigned checks = 0;
    const auto require = [&](bool value) {
        ++checks;
        if (!value) throw std::runtime_error("contact projection check " + std::to_string(checks));
    };
    const TrackContactRow a{0, 0, true, true, false, 80, 64, 1, 8, 3, 512, 30, 60};
    auto b = a; b.side = 1;
    std::array rows{a, b};
    auto project = [&] { return terrain::project_track_contacts(rows, 1.0); };
    auto result = project();
    require(result.status == S::Ok && result.count == 1);
    const auto c = result.contacts[0];
    require(c.left == 76 && c.surface_y == 64 && c.width == 8 && c.out_of_plane_width == 6);
    require(c.normal_load == 1024 && c.velocity_q8 == 128 && c.slip_q8 == 128);
    require(c.duration_q8 == 256 && !c.pivot);
    std::swap(rows[0], rows[1]);
    require(project().contacts[0].normal_load == 1024);
    rows = {a, b};
    for (auto& r : rows) { r.tangent_x = -1; }
    require(project().contacts[0].velocity_q8 == -128 && project().contacts[0].slip_q8 == -128);
    for (auto& r : rows) { r.relative_speed = 0; }
    require(project().contacts[0].velocity_q8 == 0 && project().contacts[0].slip_q8 == -256);
    rows = {a, b};
    for (auto& r : rows) r.belt_speed = r.relative_speed;
    require(project().contacts[0].slip_q8 == 0);
    rows = {a, b};
    for (auto& r : rows) r.native_support = false;
    require(project().status == S::Ok && project().count == 0);
    for (auto& r : rows) { r.native_support = true; r.dynamic_support = true; }
    require(project().status == S::Ok && project().count == 0);
    rows = {a, b}; rows[1].side = 0;
    require(project().status == S::Invalid && project().count == 0);
    rows = {a, b}; rows[1].belt_speed = 61;
    require(project().status == S::PairMismatch && project().count == 0);
    rows = {a, b}; rows[0].x = std::numeric_limits<double>::quiet_NaN();
    require(project().status == S::Invalid && project().count == 0);
    rows = {a, b};
    require(terrain::project_track_contacts(rows, 0).status == S::Invalid);
    require(terrain::project_track_contacts(rows, 100000).status == S::OutOfRange);
    require(terrain::project_track_contacts(std::span(rows).first(1), 1).status == S::PairMismatch);
    for (auto& r : rows) r.length = 129;
    require(project().status == S::OutOfRange && project().count == 0);
    rows = {a, b}; for (auto& r : rows) r.belt_speed = 100000;
    require(project().status == S::OutOfRange && project().count == 0);
    rows = {a, b}; for (auto& r : rows) r.x = 1e20;
    require(project().status == S::OutOfRange && project().count == 0);
    std::array<TrackContactRow, 24> fleet{};
    for (unsigned i = 0; i < 12; ++i) {
        fleet[2*i] = a; fleet[2*i+1] = b;
        fleet[2*i].station = fleet[2*i+1].station = 11-i;
        fleet[2*i].x = fleet[2*i+1].x = 100 + 8*(11-i);
    }
    result = terrain::project_track_contacts(fleet, 1);
    require(result.status == S::Ok && result.count == 12);
    for (unsigned i = 0; i < 12; ++i) require(result.contacts[i].left == 96 + 8*i);
    std::cout << "Track contact projection: " << checks << " checks passed\n";
}
