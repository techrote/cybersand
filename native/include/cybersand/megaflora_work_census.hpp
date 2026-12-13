#pragma once

// Optional diagnostic build only. Normal builds contain neither these atomics
// nor their update instructions. Reset/snapshot belong to a quiescent owner;
// counters aggregate all native workers and Worlds in the current process.
#if defined(CYBERSAND_BOTANICAL_WORK_CENSUS)
#include <array>
#include <atomic>
#include <cstdint>
#include <limits>
#include <string_view>

namespace cybersand::megaflora {
enum class WorkEvent : std::uint8_t {
    Visits,
    ZeroCreditNoDonor,
    PlannerCalls,
    ProposedBuds,
    GrowthAttempts,
    GrowthWrites,
    BlockedGrowth,
    NutrientUptakes,
    UptakeCredits,
    RelayWrites,
    RelayCredits,
    DependencyChecks,
    UnsupportedRetirements,
    PlannedNoOpCalls,
    TerminalNoPlan,
    CertificateBoxOverlaps,
    CertificateEpochScans,
    CertificateEpochReleases,
    Count,
};
inline constexpr std::array<std::string_view,static_cast<unsigned>(WorkEvent::Count)>
    kWorkEventNames{"visits","zero_credit_no_donor","planner_calls","proposed_buds",
    "growth_attempts","growth_writes","blocked_growth","nutrient_uptakes",
    "uptake_credits","relay_writes","relay_credits","dependency_checks",
    "unsupported_retirements","planned_no_op_calls","terminal_no_plan",
    "certificate_box_overlaps","certificate_epoch_scans","certificate_epoch_releases"};
struct WorkCensusSnapshot {
    std::array<std::uint64_t,static_cast<unsigned>(WorkEvent::Count)> values{};
    bool overflow=false;
};
class WorkCensus final {
public:
    void add(WorkEvent event,std::uint64_t amount=1) noexcept {
        const auto before=values_[static_cast<unsigned>(event)].fetch_add(amount,std::memory_order_relaxed);
        if(before>std::numeric_limits<std::uint64_t>::max()-amount)
            overflow_.store(true,std::memory_order_relaxed);
    }
    void reset() noexcept {
        for(auto& value:values_) value.store(0,std::memory_order_relaxed);
        overflow_.store(false,std::memory_order_relaxed);
    }
    [[nodiscard]] WorkCensusSnapshot snapshot() const noexcept {
        WorkCensusSnapshot result;
        for(unsigned i=0;i<result.values.size();++i)
            result.values[i]=values_[i].load(std::memory_order_relaxed);
        result.overflow=overflow_.load(std::memory_order_relaxed);
        return result;
    }
private:
    std::array<std::atomic<std::uint64_t>,static_cast<unsigned>(WorkEvent::Count)> values_{};
    std::atomic<bool> overflow_{};
};
inline WorkCensus work_census;
} // namespace cybersand::megaflora
#define CYBERSAND_BOTANICAL_COUNT(event,amount) \
    ::cybersand::megaflora::work_census.add(::cybersand::megaflora::WorkEvent::event,(amount))
#else
#define CYBERSAND_BOTANICAL_COUNT(event,amount) ((void)0)
#endif
