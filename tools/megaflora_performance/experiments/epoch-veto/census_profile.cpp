// Diagnostic observer only: retain the original complete scale recipes while
// reporting both phase durations and actually executed botanical operations.
#if !defined(CYBERSAND_BOTANICAL_WORK_CENSUS) || !defined(CYBERSAND_NATIVE_WORK_PROFILE)
#error Both census and native phase profile are required in every translation unit.
#endif
#define main megaflora_scale_profile_main
#include "megaflora_scale_profile.cpp"
#undef main

int main(int argc, char** argv) {
    namespace mf = cybersand::megaflora;
    mf::work_census.reset();
    const auto code = megaflora_scale_profile_main(argc, argv);
    const auto census = mf::work_census.snapshot();
    std::cout << "MEGAFLORA_WORK_CENSUS {\"scope\":\"all actual botanical kernel calls in this process\","
              << "\"overflow\":" << (census.overflow ? "true" : "false")
              << ",\"fixed_counter_bytes\":" << sizeof(mf::WorkCensus) << ",\"counts\":{";
    for (unsigned index = 0; index < census.values.size(); ++index) {
        if (index) std::cout << ',';
        std::cout << '\"' << mf::kWorkEventNames[index] << "\":" << census.values[index];
    }
    std::cout << "}}\n";
    return census.overflow ? 1 : code;
}
