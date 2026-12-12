// Preserve the complete donor specimen beside this explicitly scoped campaign.
// Its separate large PF repair-budget experiment conflicts with the cumulative
// product's existing PF implementation; no PF law or original predicate changes.
#define main retained_cp13_marine_water_main
#include "test_marine_water.cpp"
#undef main

int main() {
    try {
        for (const int family:{0,1,3,4}) {observation_and_refusal(family);evolving_exchange(family);}
        for (int variant=0;variant<3;++variant) pressure_velocity_and_overfill(variant);
        evolving_exchange(3,1);evolving_exchange(3,2);
        water_contact_partition();
        pressure_mask_checkpoint();
        std::cout << "MECHANICAL_WATER_SUBSTRATE: " << checks << " checks, 0 failures\n";
        return 0;
    } catch (const std::exception& error) {
        std::cerr << "MECHANICAL_WATER_SUBSTRATE FAILED after " << checks << ": " << error.what() << '\n';
        return 1;
    }
}
