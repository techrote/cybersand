#pragma once
// MATERIAL-EXPANSION-23: the few value-only facts that more than one kernel shares.
#include "cybersand/material.hpp"

namespace cybersand::expansion {
inline constexpr int kPlateReach = 24;     // cells above or below a Load Cell in which it feels a body
inline constexpr int kEyeReach = 160;      // the same, straight down only, for one with Glass under it
inline constexpr unsigned kPulse = 4U;          // steps a cell stays excited
inline constexpr unsigned kDelaySteps = 14U;    // Delay Cell: about 30 ticks a cell
inline constexpr unsigned kHearthActs = 60U;    // heat at which a Hearthstone lights and boils

// A live pulse that any receiver may read from its own side. Spark and Metal are power;
// the rest is information. Synaptech, Memory Mesh, Shutter, Lamp and Plug all use this.
[[nodiscard]] constexpr bool signals(Material m, std::uint16_t a, std::uint8_t b) noexcept {
    if (m == Material::CableCore || m == Material::SentryTripped) return a != 0U;
    if (m >= Material::OilFloat && m <= Material::TickRelay) return a >= 240U;
    switch (m) {
        case Material::Spark: return true;
        case Material::Metal: case Material::ConductiveGranules: return b != 0U;
        case Material::PulseCell: return b >= 23U;
        case Material::Synaptech: case Material::MemoryMesh: return a != 0U;
        case Material::DelayCell: case Material::PairCell: case Material::MoistCell:
        case Material::ThermoCell: case Material::LoadCell: case Material::LatchRelay:
        case Material::LanternCap: case Material::SparkFuse: case Material::FloatSwitch:
        case Material::SmokeEye: return a != 0U && a <= kPulse;
        default: return false;
    }
}
// The appended emitters only, for the older receivers' own predicates.
[[nodiscard]] constexpr bool appended_signal(Material m, std::uint16_t a, std::uint8_t b) noexcept {
    if (m == Material::CableCore || m == Material::SentryTripped || (m >= Material::OilFloat && m <= Material::TickRelay)) return signals(m, a, b);
    return ((m >= Material::DelayCell && m <= Material::LoadCell) ||
            m == Material::LatchRelay || (m >= Material::LanternCap && m <= Material::SmokeEye)) &&
           a != 0U && a <= kPulse;
}
[[nodiscard]] constexpr bool obeys_inhibitor(Material m) noexcept {
    return (m >= Material::DelayCell && m <= Material::SignalLamp && m != Material::ShutterSlat) ||
           m == Material::LatchRelay || m == Material::TrellisBud ||
           (m >= Material::DockMoss && m <= Material::TripBolt) ||
           (m >= Material::ReedKnot && m <= Material::FloodPatch);
}
[[nodiscard]] constexpr bool flashes(Material m) noexcept {
    return m == Material::Gunpowder || m == Material::Dust || m == Material::Seed || m == Material::FuelGas ||
        m == Material::FlammableVapour || m == Material::QuickMatch || m == Material::PeatBlock ||
        m == Material::Silk || m == Material::ShatterPanel || m == Material::FusiblePlate || m == Material::EmberBloom;
}
[[nodiscard]] constexpr bool diggable(Material m) noexcept {
    switch (m) {
        case Material::PackedEarth: case Material::RammedEarth: case Material::RawClay: case Material::AdobeBrick:
        case Material::ChalkBlock: case Material::GypsumBoard: case Material::SandstoneBlock:
        case Material::LimestoneBlock: case Material::RichLoam: case Material::SpentLoam:
        case Material::LimeMortar: case Material::SaltPlaster: case Material::KilnBrick:
        case Material::PackedSnow: case Material::Ice: case Material::SwollenClay: case Material::FireChar:
            return true;
        default: return material_definition(m).state == MaterialState::Powder;
    }
}
}  // namespace cybersand::expansion
