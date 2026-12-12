// Compares the compact activity byte with the unmodified #862 predicate.
#include "cybersand/world.hpp"
#include "cybersand/material_rules.hpp"
#include <array>
#include <cstdint>
#include <iostream>
#include <stdexcept>

namespace cybersand {
class PrecisionProbe {
public:
    static bool active(const World& world, Material material,
                       std::uint16_t a, std::uint8_t b) noexcept {
        return world.rule_is_active(material, a, b);
    }
};
}
namespace {
using namespace cybersand;
bool reference(Material material, std::uint16_t state_a_value,
               std::uint8_t state_b_value, bool wave) noexcept {
    const auto& definition = MaterialRules::descriptor(material);
    if (!definition.current_rule_available) return false;
    const auto kernel = definition.kernel;
    // wave_flow_v1 owns Water motion in bulk; the per-cell kernel never runs.
    if (kernel == RuleKernel::Water && wave) return false;
    switch (kernel) {
        case RuleKernel::None:
            return false;
        case RuleKernel::Combustible:
            return state_b_value != 0;
        case RuleKernel::Metal:
            return state_b_value != 0;
        case RuleKernel::Plant:
        case RuleKernel::Fungus:
            return state_a_value != 0 || state_b_value != 0;
        case RuleKernel::Sand:
        case RuleKernel::Water:
        case RuleKernel::Gas:
        case RuleKernel::Cloner:
        case RuleKernel::Fire:
        case RuleKernel::Lava:
        case RuleKernel::Ice:
        case RuleKernel::Acid:
        case RuleKernel::Stone:
        case RuleKernel::Dust:
        case RuleKernel::Mite:
        case RuleKernel::Oil:
        case RuleKernel::Rocket:
        case RuleKernel::Seed:
        case RuleKernel::YieldingLiquid:
        case RuleKernel::Steam:
        case RuleKernel::Gunpowder:
        case RuleKernel::Coal:
        case RuleKernel::Cement:
        case RuleKernel::Spark:
        case RuleKernel::MoltenGlass:
        case RuleKernel::Foam:
        case RuleKernel::RenaissanceExotic:
        case RuleKernel::LivingPlant:
        case RuleKernel::LivingSpore:
        case RuleKernel::LivingCritter:
        case RuleKernel::ArtisticMatter:
        case RuleKernel::LivingLaboratory:
        case RuleKernel::Megaflora:
            return true;
    }
    return false;
}

}
int main() {
    try {
        std::uint64_t checks = 0;
        constexpr std::array<std::uint16_t, 5> states_a{0, 1, 255, 256, 65535};
        constexpr std::array<std::uint8_t, 4> states_b{0, 1, 127, 255};
        for (const bool wave : {false, true}) {
            WorldConfig config;
            config.wave_flow.enabled = wave;
            const World world(config);
            // Every uint16 identifier, including protected gap 10 and all
            // out-of-catalogue IDs; representative zero/nonzero register
            // classes include both sides of the historical byte boundary.
            for (unsigned id = 0; id <= 65535U; ++id)
                for (const auto a : states_a) for (const auto b : states_b) {
                    ++checks;
                    const auto material = static_cast<Material>(id);
                    if (PrecisionProbe::active(world, material, a, b) != reference(material, a, b, wave))
                        throw std::runtime_error("descriptor-derived activity predicate differs");
                }
            // Exercise each complete state register independently for all
            // byte-width IDs rather than relying only on selected examples.
            for (unsigned id = 0; id <= 255U; ++id) {
                const auto material = static_cast<Material>(id);
                for (unsigned a = 0; a <= 65535U; ++a) {
                    ++checks;
                    if (PrecisionProbe::active(world, material, static_cast<std::uint16_t>(a), 0) !=
                        reference(material, static_cast<std::uint16_t>(a), 0, wave))
                        throw std::runtime_error("wide state_a activity predicate differs");
                }
                for (unsigned b = 0; b <= 255U; ++b) {
                    ++checks;
                    if (PrecisionProbe::active(world, material, 0, static_cast<std::uint8_t>(b)) !=
                        reference(material, 0, static_cast<std::uint8_t>(b), wave))
                        throw std::runtime_error("state_b activity predicate differs");
                }
            }
        }
        std::cout << "RULE_ACTIVITY PASS comparisons=" << checks << '\n';
        return 0;
    } catch (const std::exception& error) {
        std::cerr << "RULE_ACTIVITY FAIL: " << error.what() << '\n';
        return 1;
    }
}
