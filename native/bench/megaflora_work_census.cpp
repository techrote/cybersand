// Reuse the existing authored recipes and complete measurement windows. This
// observer is a separate diagnostic binary, never the owner application's
// normal runtime or the accepted production timing comparator.
#if !defined(CYBERSAND_BOTANICAL_WORK_CENSUS)
#error Build this diagnostic with CYBERSAND_BOTANICAL_WORK_CENSUS
#endif
#define main megaflora_scale_census_main
#include "megaflora_scale.cpp"
#undef main

int main(int argc,char** argv) {
    namespace mf=cybersand::megaflora;
    mf::work_census.reset();
    const auto code=megaflora_scale_census_main(argc,argv);
    const auto census=mf::work_census.snapshot();
    std::cout<<"MEGAFLORA_WORK_CENSUS {\"scope\":\"all kernel calls in this process, including replay Worlds\","
             <<"\"overflow\":"<<(census.overflow?"true":"false")<<",\"fixed_counter_bytes\":"
             <<sizeof(mf::WorkCensus)<<",\"counts\":{";
    for(unsigned i=0;i<census.values.size();++i) {
        if(i)std::cout<<',';
        std::cout<<'\"'<<mf::kWorkEventNames[i]<<"\":"<<census.values[i];
    }
    std::cout<<"}}\n";
    return census.overflow?1:code;
}
