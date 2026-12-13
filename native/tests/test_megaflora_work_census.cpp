#include "cybersand/megaflora_work_census.hpp"
#include <cstdint>
#include <iostream>
#include <stdexcept>
#if defined(CYBERSAND_BOTANICAL_WORK_CENSUS)
#include <array>
#include <limits>
#include <thread>
#endif

int main() {
    try {
#if defined(CYBERSAND_BOTANICAL_WORK_CENSUS)
        namespace mf=cybersand::megaflora;
        mf::work_census.reset();
        std::array<std::thread,4> workers;
        for(auto& worker:workers) worker=std::thread([] {
            for(unsigned i=0;i<10000;++i) {
                CYBERSAND_BOTANICAL_COUNT(Visits,1);
                CYBERSAND_BOTANICAL_COUNT(RelayCredits,7);
            }
        });
        for(auto& worker:workers) worker.join();
        const auto aggregate=mf::work_census.snapshot();
        if(aggregate.overflow||aggregate.values[static_cast<unsigned>(mf::WorkEvent::Visits)]!=40000U||
            aggregate.values[static_cast<unsigned>(mf::WorkEvent::RelayCredits)]!=280000U)
            throw std::runtime_error("worker aggregation lost botanical work");
        mf::work_census.reset();
        CYBERSAND_BOTANICAL_COUNT(Visits,std::numeric_limits<std::uint64_t>::max());
        if(mf::work_census.snapshot().overflow) throw std::runtime_error("maximum exact count falsely overflows");
        CYBERSAND_BOTANICAL_COUNT(Visits,1);
        if(!mf::work_census.snapshot().overflow) throw std::runtime_error("overflow could masquerade as valid census");
        mf::work_census.reset();
        const auto reset=mf::work_census.snapshot();
        if(reset.overflow) throw std::runtime_error("reset retained overflow");
        for(const auto value:reset.values) if(value) throw std::runtime_error("reset retained counts");
        std::cout<<"MEGAFLORA_WORK_CENSUS PASS enabled=1 aggregation=4x10000 overflow=detected fixed_bytes="
                 <<sizeof(mf::WorkCensus)<<'\n';
#else
        unsigned evaluated=0;
        CYBERSAND_BOTANICAL_COUNT(Visits,++evaluated);
        if(evaluated) throw std::runtime_error("disabled diagnostic evaluated its update");
        std::cout<<"MEGAFLORA_WORK_CENSUS PASS enabled=0 evaluated_updates=0\n";
#endif
        return 0;
    } catch(const std::exception& error) {
        std::cerr<<"MEGAFLORA_WORK_CENSUS FAIL "<<error.what()<<'\n';
        return 1;
    }
}
