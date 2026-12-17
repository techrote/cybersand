#pragma once
// OBJECTSHARD-M5-SLEEP-LOAD-TRANSMISSION-001: omitted-gravity ledger for
// optional debris sleep. Opt-in and inert unless the lane records it.
//
// A sleeping native carrier skips its gravity step. Every sleeper rests on
// either a physical-owner raster mask directly below or another sleeper, so
// each sleeping column ends on exactly one terminal mask (settle_sleep_update
// walks bottom-up and memoizes it). At the actual gravity-skip branch the
// lane stages, per terminal mask, the number of skipped unit carriers and the
// exact doubled first moments of their cell centres. The stage becomes the
// published receipt only when that same native interval completes. A refused,
// retried or revoked interval never publishes its stage, and a new interval
// overwrites it, so a receipt cannot be charged twice or carried forward.
//
// Units: one skipped original_60_ballistic step from rest is exactly
// 1 cell/s of a unit-mass carrier, i.e. 1 impulse unit per sleeper per
// interval. Cell centres are (2x+1)/2, kept doubled to stay integral.
// The ledger never stores owner identity; the application rebinds each mask
// to an authenticated physical owner before delivering anything.
#include <array>
#include <cstdint>
#include <span>
#include <vector>

namespace m5_debris::world_v2 {

struct SleepLoadRow {
    std::uint16_t mask{};
    std::uint32_t count{};
    // Sum of doubled cell-centre coordinates: sum(2x+1), sum(2y+1).
    std::int64_t sum_x2{},sum_y2{};
};

struct SleepLoadReceipt {
    std::uint64_t session{},generation{},tick{};
    unsigned segments{};
    std::uint64_t skipped{},unresolved{},refused_rows{};
    std::span<const SleepLoadRow> rows{};
    bool available{};
};

class SleepLoadLedger {
public:
    // Bounded by distinct physical-owner masks, never by grain count.
    static constexpr std::size_t kMaximumRows=256;

    SleepLoadLedger(){
        staged_.reserve(kMaximumRows);committed_.reserve(kMaximumRows);
    }
    void begin_stage() noexcept {
        for(const auto& row:staged_)slot_[row.mask]=0;
        staged_.clear();staged_skipped_=0;staged_unresolved_=0;staged_refused_=0;staging_=true;
    }
    // Called exactly once per actual gravity skip of one sleeping carrier.
    void stage(std::uint16_t terminal,int x,int y) noexcept {
        ++staged_skipped_;
        if(!terminal){++staged_unresolved_;return;}
        auto slot=slot_[terminal];
        if(!slot){
            if(staged_.size()==kMaximumRows){++staged_refused_;return;}
            staged_.push_back({terminal,0,0,0});
            slot=static_cast<std::uint16_t>(staged_.size());slot_[terminal]=slot;
        }
        auto& row=staged_[slot-1U];
        ++row.count;row.sum_x2+=2LL*x+1;row.sum_y2+=2LL*y+1;
    }
    // Publish only at the completed frontier of the same interval.
    void commit(std::uint64_t session,std::uint64_t generation,std::uint64_t tick,unsigned segments) noexcept {
        if(!staging_){clear_committed(session,generation,tick,segments);return;}
        committed_.assign(staged_.begin(),staged_.end());
        skipped_=staged_skipped_;unresolved_=staged_unresolved_;refused_=staged_refused_;
        session_=session;generation_=generation;tick_=tick;segments_=segments;available_=true;
        staging_=false;++commits_;
    }
    // Completed interval with no staged skips (e.g. revoked population).
    void clear_committed(std::uint64_t session,std::uint64_t generation,std::uint64_t tick,unsigned segments) noexcept {
        committed_.clear();skipped_=unresolved_=refused_=0;
        session_=session;generation_=generation;tick_=tick;segments_=segments;available_=true;
        staging_=false;
    }
    // Held, revoked or disabled lane: nothing may be delivered.
    void discard() noexcept {
        for(const auto& row:staged_)slot_[row.mask]=0;
        staged_.clear();committed_.clear();staging_=false;available_=false;
        staged_skipped_=staged_unresolved_=staged_refused_=0;skipped_=unresolved_=refused_=0;
    }
    SleepLoadReceipt receipt() const noexcept {
        return {session_,generation_,tick_,segments_,skipped_,unresolved_,refused_,
            std::span<const SleepLoadRow>(committed_.data(),committed_.size()),available_};
    }
    std::uint64_t commits() const noexcept {return commits_;}
    std::size_t memory_bytes() const noexcept {
        return sizeof(*this)+(staged_.capacity()+committed_.capacity())*sizeof(SleepLoadRow);
    }
private:
    std::vector<SleepLoadRow> staged_,committed_;
    // Mask -> staged row index + 1. Only touched slots are reset.
    std::array<std::uint16_t,65536> slot_{};
    std::uint64_t staged_skipped_{},staged_unresolved_{},staged_refused_{};
    std::uint64_t skipped_{},unresolved_{},refused_{};
    std::uint64_t session_{},generation_{},tick_{},commits_{};
    unsigned segments_{};
    bool staging_{},available_{};
};

} // namespace m5_debris::world_v2
