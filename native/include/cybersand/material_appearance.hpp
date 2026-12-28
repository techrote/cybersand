#pragma once

#include "cybersand/material.hpp"
#include "cybersand/water_experiment_policy.hpp"

#include <array>
#include <cstddef>
#include <cstdint>

namespace cybersand {

// RenderBridge projection only. Authoritative material kernels retain both
// state bytes; the compact RG8 presentation stream selects the one channel
// that best communicates each material's current condition. Appearance code
// may read this projection but must never write it back into simulation.
enum class VisualStateSource : std::uint8_t {
    Zero = 0,
    StateA = 1,
    StateB = 2,
};

inline constexpr std::array<VisualStateSource, kMaterialDefinitions.size()>
    kVisualStateSources{{
        VisualStateSource::Zero,   // empty
        VisualStateSource::Zero,   // wall
        VisualStateSource::Zero,   // sand
        VisualStateSource::StateA, // water mass
        VisualStateSource::StateA, // smoke lifetime
        VisualStateSource::Zero,   // cloner
        VisualStateSource::StateA, // fire lifetime
        VisualStateSource::StateB, // wood burn progress
        VisualStateSource::StateA,   // lava
        VisualStateSource::Zero,   // ice
        VisualStateSource::Zero,   // invalid
        VisualStateSource::StateA, // plant energy
        VisualStateSource::StateA, // acid mass/state
        VisualStateSource::StateB, // stone collapse state
        VisualStateSource::Zero,   // dust
        VisualStateSource::StateA, // mite heading/state
        VisualStateSource::StateB, // oil burn progress
        VisualStateSource::StateA, // rocket flight state
        VisualStateSource::StateA, // fungus energy
        VisualStateSource::StateA, // seed growth stage
        VisualStateSource::Zero,   // paste
        VisualStateSource::Zero,   // slush
        VisualStateSource::StateA, // steam lifetime
        VisualStateSource::Zero,   // salt
        VisualStateSource::Zero,   // brine
        VisualStateSource::Zero,   // sodium
        VisualStateSource::Zero,   // gunpowder
        VisualStateSource::StateB, // coal burn progress
        VisualStateSource::StateB, // metal charge
        VisualStateSource::StateA,   // rust
        VisualStateSource::StateA, // cement cure remaining
        VisualStateSource::StateA,   // concrete etch
        VisualStateSource::Zero,   // toxic sludge
        VisualStateSource::Zero,   // mercury
        VisualStateSource::StateA, // spark lifetime
        VisualStateSource::StateA,   // glass etch
        VisualStateSource::StateA, // molten glass heat/cooling
        VisualStateSource::StateA, // foam lifetime
        VisualStateSource::Zero,   // limestone block
        VisualStateSource::Zero,   // sandstone block
        VisualStateSource::StateA,   // granite block etch
        VisualStateSource::StateA,   // cobblestone etch
        VisualStateSource::StateA,   // mossy cobblestone etch
        VisualStateSource::StateA,   // red brick etch
        VisualStateSource::Zero,   // lime plaster
        VisualStateSource::Zero,   // wattle and daub
        VisualStateSource::StateB, // oak timber burn progress
        VisualStateSource::StateB, // thatch burn progress
        VisualStateSource::StateA,   // terracotta tile etch
        VisualStateSource::StateA,   // slate etch
        VisualStateSource::StateA,   // wrought iron etch
        VisualStateSource::Zero,   // lead sheet
        VisualStateSource::Zero,   // bronze
        VisualStateSource::Zero,   // copper
        VisualStateSource::Zero,   // verdigris copper
        VisualStateSource::StateA,   // stained glass etch
        VisualStateSource::Zero,   // packed earth
        VisualStateSource::StateA,   // industrial brick etch
        VisualStateSource::StateA,   // reinforced concrete etch
        VisualStateSource::Zero,   // asphalt
        VisualStateSource::Zero,   // wet asphalt
        VisualStateSource::StateA,   // wet cobblestone etch
        VisualStateSource::StateA,   // steel plate etch
        VisualStateSource::StateA,   // painted steel etch
        VisualStateSource::StateA,   // corrugated steel etch
        VisualStateSource::Zero,   // rusted steel
        VisualStateSource::Zero,   // steel grating
        VisualStateSource::Zero,   // chainlink
        VisualStateSource::StateA,   // steel pipe etch
        VisualStateSource::Zero,   // copper pipe
        VisualStateSource::StateA,   // ceramic tile etch
        VisualStateSource::Zero,   // chemical glass
        VisualStateSource::StateA,   // dark glass etch
        VisualStateSource::Zero,   // rubber
        VisualStateSource::Zero,   // cable bundle
        VisualStateSource::Zero,   // insulation
        VisualStateSource::Zero,   // hazard stripe
        VisualStateSource::Zero,   // neon cyan
        VisualStateSource::Zero,   // neon magenta
        VisualStateSource::Zero,   // neon amber
        VisualStateSource::Zero,   // LED white
        VisualStateSource::StateB,  // pine planks burn progress
        VisualStateSource::StateB,  // birch log burn progress
        VisualStateSource::StateB,  // rough oak log burn progress
        VisualStateSource::StateB,  // walnut panel burn progress
        VisualStateSource::StateB,  // mahogany panel burn progress
        VisualStateSource::StateB,  // bamboo burn progress
        VisualStateSource::StateB,  // plywood burn progress
        VisualStateSource::StateB,  // driftwood burn progress
        VisualStateSource::StateB,  // cedar shingles burn progress
        VisualStateSource::StateB,  // charred timber burn progress
        VisualStateSource::StateB,  // cork burn progress
        VisualStateSource::StateB,  // wicker burn progress
        VisualStateSource::StateB,  // cardboard burn progress
        VisualStateSource::StateB,  // paper screen burn progress
        VisualStateSource::StateB,  // tar block burn progress
        VisualStateSource::StateB,  // acrylic sheet burn progress
        VisualStateSource::StateB,  // moss wall burn progress
        VisualStateSource::Zero,   // marble
        VisualStateSource::Zero,   // chalk block
        VisualStateSource::Zero,   // basalt columns
        VisualStateSource::Zero,   // obsidian
        VisualStateSource::Zero,   // adobe brick
        VisualStateSource::Zero,   // raw clay
        VisualStateSource::StateA,   // firebrick etch
        VisualStateSource::Zero,   // packed snow
        VisualStateSource::Zero,   // rock salt block
        VisualStateSource::Zero,   // gypsum board
        VisualStateSource::Zero,   // quicklime block
        VisualStateSource::Zero,   // rammed earth
        VisualStateSource::Zero,   // sandbag
        VisualStateSource::Zero,   // terrazzo
        VisualStateSource::Zero,   // gabion
        VisualStateSource::Zero,   // galvanised zinc sheet
        VisualStateSource::Zero,   // aluminium panel
        VisualStateSource::Zero,   // magnesium plate
        VisualStateSource::Zero,   // thermite brick
        VisualStateSource::Zero,   // bare iron plate
        VisualStateSource::Zero,   // gold leaf
        VisualStateSource::Zero,   // brass panel
        VisualStateSource::StateA,   // glass block etch
        VisualStateSource::StateA,   // frosted glass etch
        VisualStateSource::Zero,   // quartz crystal
        VisualStateSource::Zero,   // uranium glass
        VisualStateSource::Zero,   // sugar glass
        VisualStateSource::Zero,   // wax block
        VisualStateSource::Zero,   // sulfur block
        VisualStateSource::Zero,   // phosphor panel
        VisualStateSource::Zero,   // polymer panel
        VisualStateSource::Zero,   // solar panel
        VisualStateSource::Zero,   // carbon fibre
        VisualStateSource::Zero,   // heat-shield tile
        VisualStateSource::Zero, // fuel-gas
        VisualStateSource::StateA, // flammable-vapour
        VisualStateSource::StateA, // ash
        VisualStateSource::StateA, // resin
        VisualStateSource::StateB, // cured-resin
        VisualStateSource::Zero, // aerogel
        VisualStateSource::StateB, // conductive-granules
        VisualStateSource::Zero, // nano-feed
        VisualStateSource::Zero, // nano-waste
        VisualStateSource::Zero, // nano-seed
        VisualStateSource::StateA, // morph-gel
        VisualStateSource::StateA, // branchite
        VisualStateSource::Zero, // repair-gel
        VisualStateSource::Zero, // scar-tissue
        VisualStateSource::StateA, // synaptech
        VisualStateSource::StateB, // pulse-cell
        VisualStateSource::Zero, // inhibitor-cell
        VisualStateSource::StateA, // grey-goo
        VisualStateSource::StateB, // branch-vine
        VisualStateSource::StateB, // tide-kelp
        VisualStateSource::StateB, // shore-creeper
        VisualStateSource::StateB, // bloom-climber
        VisualStateSource::StateB, // lumen-coral
        VisualStateSource::StateB, // mycelium
        VisualStateSource::StateA, // living-spore
        VisualStateSource::StateA, // nibblebyte
        VisualStateSource::StateA, // bloomboing
        VisualStateSource::StateA, // lanternsnail
        VisualStateSource::StateA, // coilviper
        VisualStateSource::Zero,   // crystal-solution: local facets are presentation only
        VisualStateSource::StateA, // wick-fibre: one held Oil cell
        VisualStateSource::StateB, // reactive-foam: cure age
        VisualStateSource::StateA, // edge-weaver: remaining construction budget
        VisualStateSource::StateB, // memory-mesh: custom excitation/latch projection below
        VisualStateSource::StateA, // nutrient-vein: travelling resource packet
        VisualStateSource::StateB, // broad-oak structural role
        VisualStateSource::StateB, // spire-tree structural role
        VisualStateSource::StateB, // blue-conifer structural role
        VisualStateSource::StateB, // drywood-tree structural role
        VisualStateSource::StateB, // mangrove-tree structural role
        VisualStateSource::StateB, // lattice-tree structural role
        VisualStateSource::StateB, // meadow-grass structural role
        VisualStateSource::StateB, // marsh-reed structural role
        VisualStateSource::StateB, // bramble-shrub structural role
        VisualStateSource::StateB, // climbing-vine structural role
        VisualStateSource::StateB, // carpet-moss structural role
        VisualStateSource::StateB, // giant-kelp structural role
        VisualStateSource::StateB, // floating-fern structural role
        VisualStateSource::StateB, // myco-network structural role
        VisualStateSource::StateB, // tower-fungus structural role
        VisualStateSource::StateB, // fan-coral structural role
        VisualStateSource::StateB, // prism-flora structural role
        VisualStateSource::StateB, // weave-flora structural role
        VisualStateSource::StateB, // lantern-bloom structural role
        VisualStateSource::StateB, // giant-redwood structural role
        VisualStateSource::StateB, // banyan-tree structural role
        VisualStateSource::StateB, // weeping-willow structural role
        VisualStateSource::StateB, // umbrella-acacia structural role
        VisualStateSource::StateB, // fern-bracken structural role
        VisualStateSource::StateB, // bamboo-reed structural role
        VisualStateSource::StateB, // water-lily structural role
        VisualStateSource::StateB, // hanging-epiphyte structural role
        VisualStateSource::StateB, // shelf-fungus structural role
        VisualStateSource::StateB, // puffball-colony structural role
        VisualStateSource::StateB, // spiral-coral structural role
        VisualStateSource::StateB, // living-lattice structural role
        VisualStateSource::StateB, // slow-match
        VisualStateSource::StateB, // quick-match
        VisualStateSource::Zero, // swell-board
        VisualStateSource::StateA, // fire-char
        VisualStateSource::StateB, // peat-block
        VisualStateSource::StateA, // smother-sand
        VisualStateSource::StateA, // hearthstone
        VisualStateSource::StateA, // chill-stone
        VisualStateSource::Zero, // fusible-plate
        VisualStateSource::StateA, // fusible-beads
        VisualStateSource::StateB, // powder-sieve
        VisualStateSource::StateB, // gas-vent
        VisualStateSource::Zero, // glazed-lining
        VisualStateSource::Zero, // soda-ash
        VisualStateSource::StateA, // shatter-panel
        VisualStateSource::StateA, // cullet
        VisualStateSource::StateA, // rich-loam
        VisualStateSource::Zero, // spent-loam
        VisualStateSource::StateB, // thirst-moss
        VisualStateSource::StateB, // ember-bloom
        VisualStateSource::StateA, // rust-lichen
        VisualStateSource::StateA, // silkling
        VisualStateSource::Zero, // silk
        VisualStateSource::StateA, // desalt-reed
        VisualStateSource::StateA, // delay-cell
        VisualStateSource::StateA, // pair-cell
        VisualStateSource::StateB, // moist-cell
        VisualStateSource::StateB, // thermo-cell
        VisualStateSource::StateB, // load-cell
        VisualStateSource::StateA, // glow-plug
        VisualStateSource::StateB, // shutter-cell
        VisualStateSource::Zero, // shutter-slat
        VisualStateSource::StateB, // auger-head
        VisualStateSource::StateA, // signal-lamp
        VisualStateSource::StateA, // charge-bank
        VisualStateSource::Zero, // swell-clay
        VisualStateSource::StateB, // swollen-clay
        VisualStateSource::StateA, // alloy-filings, substrate of the cut
        VisualStateSource::StateB, // trellis-bud moisture
        VisualStateSource::StateA, // latch-relay pulse
        VisualStateSource::StateA, // lime-mortar
        VisualStateSource::StateA, // kiln-brick
        VisualStateSource::StateA, // tempered-pane
        VisualStateSource::StateA, // quench-tile
        VisualStateSource::StateB, // felt-board
        VisualStateSource::StateB, // pitch-pine
        VisualStateSource::StateA, // fire-door
        VisualStateSource::StateA, // salt-plaster
        VisualStateSource::StateB, // dock-moss
        VisualStateSource::StateB, // salt-vine
        VisualStateSource::StateB, // ash-fern
        VisualStateSource::StateB, // lantern-cap
        VisualStateSource::StateB, // spark-fuse
        VisualStateSource::StateB, // float-switch
        VisualStateSource::StateB, // smoke-eye
        VisualStateSource::StateB, // trip-bolt
        VisualStateSource::StateA, // hydraulic-lime
        VisualStateSource::StateA, // sand-cast
        VisualStateSource::StateA, // boiler-scale
        VisualStateSource::StateA, // ceramic-fibre
        VisualStateSource::StateA, // bitumen-roll
        VisualStateSource::StateA, // straw-bale
        VisualStateSource::StateA, // frost-block
        VisualStateSource::StateA, // cast-wax
        VisualStateSource::StateA, // foam-concrete
        VisualStateSource::StateA, // tempering-clay
        VisualStateSource::StateA, // oilcloth
        VisualStateSource::StateA, // sea-cement
        VisualStateSource::StateA, // slag-glass
        VisualStateSource::StateA, // copper-laminate
        VisualStateSource::StateA, // bloom-steel
        VisualStateSource::StateA, // shock-grout
        VisualStateSource::StateA, // smoke-baffle
        VisualStateSource::StateA, // steam-trap
        VisualStateSource::StateA, // salt-screen
        VisualStateSource::StateA, // cullet-chute
        VisualStateSource::StateA, // filings-grate
        VisualStateSource::StateA, // oil-wick
        VisualStateSource::StateA, // ember-screen
        VisualStateSource::StateA, // soot-bed
        VisualStateSource::StateA, // reed-knot
        VisualStateSource::StateA, // salt-fan
        VisualStateSource::StateA, // brick-ivy
        VisualStateSource::StateA, // cinder-cup
        VisualStateSource::StateA, // rust-root
        VisualStateSource::StateA, // silk-pod
        VisualStateSource::StateA, // salt-bladder
        VisualStateSource::StateA, // ash-mat
        VisualStateSource::StateA, // oil-float
        VisualStateSource::StateA, // brine-probe
        VisualStateSource::StateA, // frost-stat
        VisualStateSource::StateA, // steam-bell
        VisualStateSource::StateA, // glass-counter
        VisualStateSource::StateA, // ore-pickup
        VisualStateSource::StateA, // root-tap
        VisualStateSource::StateA, // flue-stat
        VisualStateSource::StateA, // diode-plate
        VisualStateSource::StateA, // fork-relay
        VisualStateSource::StateA, // coincidence-gate
        VisualStateSource::StateA, // odd-gate
        VisualStateSource::StateA, // seal-relay
        VisualStateSource::StateA, // tick-relay
        VisualStateSource::StateA, // drop-glass
        VisualStateSource::StateA, // flood-patch
        VisualStateSource::StateA, // fireclay
        VisualStateSource::StateA, // kiln-shelf
        VisualStateSource::StateA, // char-board
        VisualStateSource::StateA, // drench-pad
        VisualStateSource::StateA, // drain-cord
        VisualStateSource::StateA, // slip-grout
        VisualStateSource::StateA, // stitch-plate
        VisualStateSource::StateA, // ash-cement
        VisualStateSource::StateA, // blast-laminate
        VisualStateSource::StateA, // mesh-concrete
        VisualStateSource::StateA, // ablative-tile
        VisualStateSource::StateA, // brine-seal
        VisualStateSource::StateA, // jacket-cable
        VisualStateSource::StateA, // retained-glass
        VisualStateSource::StateA, // bare-mesh
        VisualStateSource::StateA, // cable-core
        VisualStateSource::StateB, // lava-crust heat
        VisualStateSource::StateA, // cladding-panel
        VisualStateSource::StateA, // cladding-core
        VisualStateSource::StateA, // ladle-lining
        VisualStateSource::StateA, // enamel-steel
        VisualStateSource::StateA, // condenser-fin
        VisualStateSource::StateA, // lagged-pipe
        VisualStateSource::StateA, // powered-louvre
        VisualStateSource::StateA, // shade-glass
        VisualStateSource::StateA, // sentry-plate
        VisualStateSource::StateA, // sentry-tripped
    }};

[[nodiscard]] constexpr std::uint8_t project_visual_state(
    Material material, std::uint16_t state_a, std::uint8_t state_b,
    const WaterExperimentPolicy& water_policy = WaterExperimentPolicy{}) noexcept {
    const auto index = static_cast<std::size_t>(material);
    if (index >= kVisualStateSources.size()) return 0;
    // The laboratory mesh has three visible states: unlatched, remembered and
    // firing. This projection is never written back into authoritative state.
    if (material == Material::MemoryMesh)
        return state_a != 0U ? 255U : (state_b & 128U) != 0U ? 128U : 0U;
    // Logic and sense cells: a live pulse is bright, waiting or tripped is half lit.
    if (material >= Material::DelayCell && material <= Material::LoadCell)
        return state_a != 0U && state_a <= 4U ? 255U : (state_a != 0U && material == Material::DelayCell) || state_b != 0U ? 96U : 0U;
    // A grain carries its exact parent in the 16-bit A field. The one-byte
    // surface channel selects the closest palette family for wide origins.
    if (carries_wide_identity(material, state_a) && state_a >= 256U) {
        const auto parent = static_cast<Material>(state_a);
        if (material == Material::Stone && parent == Material::AblativeTile)
            return static_cast<std::uint8_t>(Material::TerracottaTile);
        if (material == Material::Rust && parent == Material::BareMesh)
            return static_cast<std::uint8_t>(Material::RustedSteel);
        if (material == Material::AlloyFilings && (parent == Material::CableCore || parent == Material::JacketCable))
            return static_cast<std::uint8_t>(Material::Copper);
        switch (material) {
        case Material::Stone: return static_cast<std::uint8_t>(Material::Concrete);
        case Material::Rust: return static_cast<std::uint8_t>(Material::SteelPlate);
        case Material::Ash: return static_cast<std::uint8_t>(Material::FeltBoard);
        case Material::Cullet: return static_cast<std::uint8_t>(Material::TemperedPane);
        case Material::AlloyFilings:
            return static_cast<std::uint8_t>(state_a == static_cast<unsigned>(Material::CopperLaminate) ?
                Material::Copper : Material::AluminiumPanel);
        default: break;
        }
    }
    // Event Stone still shows states 0/1. Only crumbled islands have a substrate.
    if (material == Material::Stone && state_b == 2U && state_a > 2U)
        return static_cast<std::uint8_t>(state_a);
    if (material == Material::FeltBoard)
        return state_b != 0U ? 255U : (state_a > 0U && state_a <= 24U ? 128U : 0U);
    if (material == Material::LatchRelay)
        return state_a != 0U ? 255U : state_b == 1U ? 128U : state_b == 2U ? 32U : 0U;
    switch (kVisualStateSources[index]) {
        case VisualStateSource::StateA:
            return material == Material::Water
                       ? water_policy.normalized_mass(state_a)
                       : static_cast<std::uint8_t>(state_a);
        case VisualStateSource::StateB:
            return state_b;
        case VisualStateSource::Zero:
            return 0;
    }
    return 0;
}

}  // namespace cybersand
