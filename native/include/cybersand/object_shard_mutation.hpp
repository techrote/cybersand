#pragma once

#include "cybersand/material.hpp"
#include "cybersand/material_rules.hpp"
#include "cybersand/object_shard.hpp"
#include <algorithm>
#include <array>
#include <cstdint>
#include <cstring>
#include <limits>
#include <span>
#include <stdexcept>
#include <vector>

namespace cybersand::object_shard {

// One opt-in bounded journal for the resident Lab, never one World-sized field
// per shard. Ordinary serial writes and merged worker effects converge here.
// Payload witnesses change even on ABA; topology seeds are separately deduped.
class MutationJournal {
public:
    MutationJournal(std::int64_t x, std::int64_t y, std::uint32_t width,
                    std::uint32_t height)
        : x_(x), y_(y), width_(width), height_(height),
          revisions_(checked_area(width, height)),
          materials_(revisions_.size(), Material::Empty),
          queued_(revisions_.size()), queue_(revisions_.size()), acid_(revisions_.size()),
          lava_(revisions_.size()), tiles_((static_cast<std::size_t>((width + 63U) / 64U) * ((height + 63U) / 64U) + 63U) / 64U, UINT64_MAX) {}

    void observe(std::int64_t x, std::int64_t y, Material material) noexcept {
        if (!contains(x, y)) return;
        const auto at = index(x, y);
        if (revision_ == std::numeric_limits<std::uint64_t>::max()) {
            exhausted_ = true;
            return;
        }
        revisions_[at] = ++revision_;
        if (materials_[at] != material) changed(at, x, y, material);
    }
    // The same for `count` cells of one row, which a worker's job may have written. They
    // share one number: a witness is only ever compared with one of the same cell.
    template<class MaterialAt>
    void observe_row(std::int64_t x, std::int64_t y, std::int64_t count, MaterialAt material_at) noexcept {
        const auto from = std::max(x, x_), to = std::min(x + count, x_ + static_cast<std::int64_t>(width_));
        if (from >= to || !contains(from, y)) return;
        if (revision_ == std::numeric_limits<std::uint64_t>::max()) { exhausted_ = true; return; }
        const auto at = index(from, y);
        const auto cells = static_cast<std::size_t>(to - from);
        std::fill_n(revisions_.begin() + static_cast<std::ptrdiff_t>(at), cells, ++revision_);
        for (std::size_t i = 0; i < cells; ++i) {
            const Material material = material_at(from - x + static_cast<std::int64_t>(i));
            if (materials_[at + i] != material) changed(at + i, from + static_cast<std::int64_t>(i), y, material);
        }
    }
    [[nodiscard]] bool pop(std::int64_t& x, std::int64_t& y) noexcept {
        if (count_ == 0) return false;
        const auto at = queue_[head_];
        head_ = (head_ + 1) % queue_.size();
        --count_; queued_[at] = 0;
        x = x_ + static_cast<std::int64_t>(at % width_);
        y = y_ + static_cast<std::int64_t>(at / width_);
        return true;
    }
    void requeue(std::int64_t x, std::int64_t y) noexcept {
        if (!contains(x,y)) return;
        const auto at=index(x,y);
        if (queued_[at]) return;
        if (count_==queue_.size()) {exhausted_=true;return;}
        queued_[at]=1;
        queue_[(head_+count_)%queue_.size()]=static_cast<std::uint32_t>(at);
        ++count_;
    }
    // Endpoint identity follows material changes, including remove and
    // restore before one deduplicated topology seed is consumed. Ordinary
    // payload, temperature and simulation row refreshes keep the bond.
    void watch_endpoints(std::vector<std::uint32_t> indices) {
        std::sort(indices.begin(),indices.end());
        endpoints_ = std::move(indices);
        lost_.assign(endpoints_.size(),0U);
        loss_ = false;
    }
    [[nodiscard]] bool endpoint_loss() const noexcept { return loss_; }
    void consumed_loss() noexcept { loss_ = false; }
    [[nodiscard]] bool endpoint_lost(std::uint32_t at) const noexcept {
        auto i = std::lower_bound(endpoints_.begin(),endpoints_.end(),at);
        return i != endpoints_.end() && *i == at && lost_[static_cast<std::size_t>(i - endpoints_.begin())];
    }
    // One marker per strength block, enabled only for general Breakable.
    // The journal sees both serial edits and joined worker writes. Changes to
    // temperature, timers and finishes cannot change the strain input.
    void watch_loads(bool enabled) {
        load_columns_=(width_+7U)/8U;
        load_changed_.assign(enabled ? load_columns_*((height_+7U)/8U) : 0U,1U);
    }
    void load_rect(std::int64_t left, std::int64_t top, std::int64_t right, std::int64_t bottom) noexcept {
        if (load_changed_.empty()) return;
        left=std::max(left,x_); top=std::max(top,y_);
        right=std::min(right,x_+width_-1); bottom=std::min(bottom,y_+height_-1);
        if (right<left || bottom<top) return;
        const auto last=load_index(left,bottom);
        const auto width=load_index(right,top)-load_index(left,top)+1U;
        for (auto at=load_index(left,top); at<=last; at+=load_columns_)
            std::fill_n(load_changed_.begin()+static_cast<std::ptrdiff_t>(at),width,1U);
    }
    void moved_load(std::size_t block) noexcept {
        if (block < load_changed_.size()) load_changed_[block]=1U;
    }
    [[nodiscard]] bool take_load(std::int64_t x, std::int64_t y) noexcept {
        if (!contains(x,y) || load_changed_.empty()) return true;
        auto& flag=load_changed_[load_index(x,y)];
        const bool dirty=flag!=0;
        flag=0;
        return dirty;
    }
    void invalidate_all() noexcept {
        std::fill(load_changed_.begin(),load_changed_.end(),1U);
        end_owner_chemistry_tick();
        // Destructive replacement/reset is a new source incarnation. It must
        // invalidate a prepared capture even when the new tuples are identical.
        if (incarnation_ == std::numeric_limits<std::uint64_t>::max()) exhausted_ = true;
        else ++incarnation_;
        if (topology_revision_ == std::numeric_limits<std::uint64_t>::max()) exhausted_ = true;
        else ++topology_revision_;
        std::fill(tiles_.begin(), tiles_.end(), UINT64_MAX);
        for (std::size_t i = 0; i < revisions_.size(); ++i) {
            if (revision_ == std::numeric_limits<std::uint64_t>::max()) { exhausted_ = true; break; }
            revisions_[i] = ++revision_;
            if (!queued_[i]) {
                queued_[i] = 1;
                queue_[(head_ + count_) % queue_.size()] = static_cast<std::uint32_t>(i);
                ++count_;
            }
        }
    }
    // What burns so fast that it breaks things. Every cell of gas, vapour, dust or powder
    // that catches fire adds to the heat of its place; the heat fades within some turns, so a
    // flame that creeps along never gets there. 0 for no bursts at all.
    struct Burst { std::int64_t x{}, y{}; float heat{}; };
    void set_burst(float at) { burst_at_ = at; heat_.assign(at == 0.F ? 0U : heat_columns() * ((height_ + 31U) / 32U), {}); }
    // Once a turn: the places hot enough, hottest first, which start again from nothing.
    void take_bursts(std::vector<Burst>& out) {
        out.clear();
        for (std::size_t i = 0; i < heat_.size(); ++i) {
            auto& h = heat_[i];
            if (h.sum <= 0.F) continue;
            if (h.sum >= burst_at_) { out.push_back({x_ + static_cast<std::int64_t>(h.x / h.sum), y_ + static_cast<std::int64_t>(h.y / h.sum), h.sum}); h = {}; continue; }
            h.sum *= 0.85F; h.x *= 0.85F; h.y *= 0.85F;
            if (h.sum < 0.5F) h = {};
        }
        std::stable_sort(out.begin(), out.end(), [](const Burst& a, const Burst& b) { return a.heat > b.heat; });
    }
    [[nodiscard]] static constexpr float burst_heat(Material material) noexcept {
        switch (material) {
        case Material::Gunpowder: return 3.F;
        case Material::FuelGas: case Material::FlammableVapour: case Material::Dust: return 1.F;
        default: return 0.F;
        }
    }
    // One bit per 64 by 64 tile that gained or lost hard cells.
    [[nodiscard]] std::uint64_t take_tiles(std::size_t word) noexcept {
        if (word >= tiles_.size()) return UINT64_MAX;
        const auto bits = tiles_[word]; tiles_[word] = 0; return bits;
    }
    void reset_empty() noexcept {
        std::fill(materials_.begin(),materials_.end(),Material::Empty);
        invalidate_all();
    }
    [[nodiscard]] std::uint64_t witness(std::int64_t x, std::int64_t y) const noexcept {
        return contains(x, y) ? revisions_[index(x, y)] : 0;
    }
    [[nodiscard]] std::uint64_t revision() const noexcept { return revision_; }
    [[nodiscard]] std::uint64_t topology_revision() const noexcept { return topology_revision_; }
    [[nodiscard]] std::uint64_t incarnation() const noexcept { return incarnation_; }
    [[nodiscard]] std::size_t pending() const noexcept { return count_; }
    [[nodiscard]] bool exhausted() const noexcept { return exhausted_; }
    // Exclusive-owner transactions reserve a conservative write count before
    // the first payload debit. Reaching the final representable witness is
    // allowed; trying to write beyond it must never produce a changed prefix.
    [[nodiscard]] bool can_observe(std::uint64_t payload_writes,
                                   std::uint64_t topology_writes) const noexcept {
        return !exhausted_ &&
            payload_writes <= std::numeric_limits<std::uint64_t>::max() - revision_ &&
            topology_writes <= std::numeric_limits<std::uint64_t>::max() - topology_revision_;
    }
    // Synchronous, opt-in coordinator seam. A real Fire opportunity already
    // applied to shard Wood must not execute again against World Wood after
    // mechanical displacement. The coordinator owns this bounded field and
    // lends it only for the immediately following World tick.
    void set_external_fire_claims(std::span<const std::uint32_t> claims,std::uint64_t tick) {
        if (!claims.empty() && claims.size()!=revisions_.size())
            throw std::invalid_argument("ObjectShard Fire claim bounds mismatch");
        fire_claims_=claims;fire_claim_tick_=tick;
    }
    [[nodiscard]] bool external_fire_claimed(std::int64_t x,std::int64_t y,std::uint64_t tick) const noexcept {
        return tick==fire_claim_tick_ && !fire_claims_.empty() && contains(x,y) &&
            (fire_claims_[index(x,y)]&0x80000000U)!=0;
    }
    // One bounded slot per World coordinate, not per body. The ordinary kernel
    // records its actual selected neighbour only after transport/pair precedence.
    // Phased workers already have disjoint write footprints; these byte slots
    // follow the same source/destination ownership and have no shared counter.
    void begin_acid_tick(std::uint64_t tick,std::uint16_t first_mutable_id) noexcept {
        std::fill(acid_.begin(), acid_.end(), 0);
        acid_first_mutable_id_=first_mutable_id;
        acid_tick_=tick;
    }
    [[nodiscard]] bool acid_mask_candidate(std::uint16_t id,std::uint64_t tick) const noexcept {
        return acid_tick_current(tick) && id>=acid_first_mutable_id_;
    }
    void end_acid_tick() noexcept { acid_tick_=0; }
    [[nodiscard]] bool acid_tick_current(std::uint64_t tick) const noexcept {
        return acid_tick_!=0 && acid_tick_==tick;
    }
    void stage_acid(std::int64_t x,std::int64_t y,std::uint64_t tick,std::uint8_t direction) noexcept {
        if (acid_tick_current(tick) && contains(x,y) && direction<8U)
            acid_[index(x,y)]=static_cast<std::uint8_t>(direction+1U);
    }
    // Clear on actual source writes/moves, including ABA, rather than using the
    // coarse merged dirty rectangle as a false per-cell identity witness.
    void invalidate_acid(std::int64_t x,std::int64_t y) noexcept {
        if (acid_tick_ && contains(x,y)) acid_[index(x,y)]=0;
    }
    [[nodiscard]] std::uint8_t take_acid(std::int64_t x,std::int64_t y,std::uint64_t tick) noexcept {
        if (!acid_tick_current(tick) || !contains(x,y)) return 0;
        auto& slot=acid_[index(x,y)];
        const auto value=slot;slot=0;return value;
    }
    // Lava's ordinary kernel selects ignition BEFORE transport. This records
    // that already-executed, non-consuming opportunity, not a source debit.
    // A subsequent legitimate source move/write therefore does not revoke it.
    // Workers write only their source slot; the owner consumes after the join.
    void begin_lava_tick(std::uint64_t tick,std::uint16_t first_mutable_id) noexcept {
        std::fill(lava_.begin(),lava_.end(),0);
        lava_first_mutable_id_=first_mutable_id;lava_tick_=tick;
    }
    [[nodiscard]] bool lava_tick_current(std::uint64_t tick) const noexcept {
        return lava_tick_!=0 && lava_tick_==tick;
    }
    [[nodiscard]] bool lava_mask_candidate(std::uint16_t id,std::uint64_t tick) const noexcept {
        return lava_tick_current(tick) && id>=lava_first_mutable_id_;
    }
    void stage_lava(std::int64_t x,std::int64_t y,std::uint64_t tick,std::uint8_t direction) noexcept {
        if(lava_tick_current(tick) && contains(x,y) && direction<8U)
            lava_[index(x,y)]=static_cast<std::uint8_t>(direction+1U);
    }
    [[nodiscard]] std::uint8_t take_lava(std::int64_t x,std::int64_t y,std::uint64_t tick) noexcept {
        if(!lava_tick_current(tick) || !contains(x,y))return 0;
        auto& slot=lava_[index(x,y)];const auto value=slot;slot=0;return value;
    }
    void end_lava_tick() noexcept {lava_tick_=0;}
    // First column in [x,end) of one row whose slot holds an observation, or end.
    // Almost every slot is empty, so read eight at a time. Order is unchanged.
    [[nodiscard]] std::int64_t next_acid(std::int64_t x,std::int64_t end,std::int64_t y) const noexcept {
        return next_observed(acid_,x,end,y);
    }
    [[nodiscard]] std::int64_t next_lava(std::int64_t x,std::int64_t end,std::int64_t y) const noexcept {
        return next_observed(lava_,x,end,y);
    }
    void end_owner_chemistry_tick() noexcept {end_acid_tick();end_lava_tick();}
    [[nodiscard]] std::size_t storage_bytes() const noexcept {
        return revisions_.capacity() * sizeof(std::uint64_t) +
            materials_.capacity() * sizeof(Material) + queued_.capacity() +
            queue_.capacity() * sizeof(std::uint32_t) + acid_.capacity() + lava_.capacity() + tiles_.capacity() * sizeof(std::uint64_t);
    }
private:
    struct Heat { float sum{}, x{}, y{}; };
    [[nodiscard]] std::size_t heat_columns() const noexcept { return (width_ + 31U) / 32U; }
    void note_burst(std::int64_t x, std::int64_t y, Material fuel) noexcept {
        const auto heat = burst_heat(fuel);
        if (heat == 0.F) return;
        const auto lx = static_cast<std::size_t>(x - x_), ly = static_cast<std::size_t>(y - y_);
        auto& h = heat_[ly / 32U * heat_columns() + lx / 32U];
        h.sum += heat; h.x += heat * static_cast<float>(lx); h.y += heat * static_cast<float>(ly);
    }
    float burst_at_{};
    std::vector<Heat> heat_;
    friend struct MutationJournalTestAccess;
    static bool hard(Material material) noexcept {
        static const auto table = [] {
            std::array<bool, kMaterialCapacity> t{};
            for (std::size_t m = 0; m < kMaterialDefinitions.size(); ++m) t[m] = MaterialRules::is_hard_surface(static_cast<Material>(m));
            return t;
        }();
        return table[static_cast<std::uint16_t>(material)];
    }
    [[nodiscard]] std::size_t tile(std::size_t at) const noexcept {
        return at / width_ / 64U * ((width_ + 63U) / 64U) + at % width_ / 64U;
    }
    void changed(std::size_t at, std::int64_t x, std::int64_t y, Material material) noexcept {
        if (!load_changed_.empty()) load_changed_[load_index(x,y)]=1U;
        if (!endpoints_.empty()) {
            auto i = std::lower_bound(endpoints_.begin(),endpoints_.end(),at);
            if (i != endpoints_.end() && *i == at) {
                lost_[static_cast<std::size_t>(i - endpoints_.begin())] = 1U;
                loss_ = true;
            }
        }
        if (material == Material::Fire && burst_at_ != 0.F) note_burst(x, y, materials_[at]);
        const auto previous = topology_class(materials_[at]);
        if (hard(materials_[at]) != hard(material)) {
            const auto index = tile(at);
            tiles_[index / 64U] |= std::uint64_t{1} << (index % 64U);
        }
        materials_[at] = material;
        // Fire/Smoke/Sand motion is still payload-observed, but it cannot
        // create a Wood bond or remove a scenery anchor. Such movement
        // must not invalidate an otherwise unchanged structural census.
        if (previous == topology_class(material)) return;
        if (topology_revision_ == std::numeric_limits<std::uint64_t>::max()) { exhausted_ = true; return; }
        ++topology_revision_;
        if (!queued_[at]) {
            // One bit and one slot per admitted coordinate: no overflow
            // can be hidden by dropping an invalidation.
            if (count_ == queue_.size()) { exhausted_ = true; return; }
            queued_[at] = 1;
            queue_[(head_ + count_) % queue_.size()] = static_cast<std::uint32_t>(at);
            ++count_;
        }
    }
    static std::uint8_t topology_class(Material material) noexcept {
        if (material == Material::Wood) return 1;
        if (material == Material::RedBrick) return 2;
        if (material == Material::Wall) return 3;
        if (structural_material_supported(material)) return drawn_loose(material) ? 4 : 5; // Older maps hold the second kind still.
        return 0;
    }
    static std::size_t checked_area(std::uint32_t width, std::uint32_t height) {
        if (width == 0 || height == 0 || width > static_cast<std::uint32_t>(kMaximumAttachedSide) ||
            height > static_cast<std::uint32_t>(kMaximumAttachedSide) ||
            static_cast<std::uint64_t>(width) * height > kMaximumAttachedCells)
            throw std::invalid_argument("ObjectShard mutation window exceeds admitted bound");
        return static_cast<std::size_t>(width) * height;
    }
    [[nodiscard]] bool contains(std::int64_t x, std::int64_t y) const noexcept {
        return x >= x_ && y >= y_ &&
            static_cast<std::uint64_t>(x) - static_cast<std::uint64_t>(x_) < width_ &&
            static_cast<std::uint64_t>(y) - static_cast<std::uint64_t>(y_) < height_;
    }
    [[nodiscard]] std::int64_t next_observed(const std::vector<std::uint8_t>& slots,std::int64_t x,
                                             std::int64_t end,std::int64_t y) const noexcept {
        if (y<y_ || static_cast<std::uint64_t>(y)-static_cast<std::uint64_t>(y_)>=height_) return end;
        x=std::max(x,x_);
        const auto last=std::min(end,x_+static_cast<std::int64_t>(width_));
        if (x>=last) return end;
        const auto* slot=slots.data()+index(x,y);
        while (last-x>=8) {
            std::uint64_t word;std::memcpy(&word,slot,sizeof word);
            if (word!=0) break;
            x+=8;slot+=8;
        }
        for (;x<last;++x,++slot) if (*slot!=0) return x;
        return end;
    }
    [[nodiscard]] std::size_t index(std::int64_t x, std::int64_t y) const noexcept {
        return static_cast<std::size_t>(y - y_) * width_ + static_cast<std::size_t>(x - x_);
    }
    [[nodiscard]] std::size_t load_index(std::int64_t x,std::int64_t y) const noexcept {
        return (static_cast<std::size_t>(y-y_)>>3U)*load_columns_+(static_cast<std::size_t>(x-x_)>>3U);
    }
    std::size_t load_columns_{};
    std::vector<std::uint8_t> load_changed_;
    std::int64_t x_{}, y_{};
    std::uint32_t width_{}, height_{};
    std::uint64_t revision_{}, topology_revision_{}, incarnation_{1};
    bool exhausted_{};
    std::vector<std::uint64_t> revisions_;
    std::vector<Material> materials_;
    std::vector<std::uint8_t> queued_;
    std::vector<std::uint32_t> endpoints_;
    std::vector<std::uint8_t> lost_;
    bool loss_{};
    std::vector<std::uint32_t> queue_;
    std::span<const std::uint32_t> fire_claims_{};
    std::uint64_t fire_claim_tick_{};
    std::vector<std::uint8_t> acid_;
    std::uint64_t acid_tick_{};
    std::uint16_t acid_first_mutable_id_{1};
    std::vector<std::uint8_t> lava_;
    std::uint64_t lava_tick_{};
    std::uint16_t lava_first_mutable_id_{1};
    std::vector<std::uint64_t> tiles_;
    std::size_t head_{}, count_{};
};

} // namespace cybersand::object_shard
