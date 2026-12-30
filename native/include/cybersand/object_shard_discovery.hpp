#pragma once

#include "cybersand/object_shard.hpp"
#include "cybersand/object_shard_structure.hpp"
#include <algorithm>
#include <array>
#include <utility>
#include <cstdint>
#include <limits>
#include <span>
#include <vector>

namespace cybersand::object_shard {

enum class AdmissionReason : std::uint8_t {
    None, Discovering, Ready, Anchored, UnknownBoundary, ComponentCells,
    BoundingBox, ShapeLimit, BodySlots, TotalArea, PendingEvent, Obstructed,
    StorageCapacity, StalePayload
};
inline const char* admission_reason_name(AdmissionReason reason) noexcept {
    switch (reason) {
#define CS_ADMISSION(name) case AdmissionReason::name: return #name
    CS_ADMISSION(None); CS_ADMISSION(Discovering); CS_ADMISSION(Ready);
    CS_ADMISSION(Anchored); CS_ADMISSION(UnknownBoundary); CS_ADMISSION(ComponentCells);
    CS_ADMISSION(BoundingBox); CS_ADMISSION(ShapeLimit); CS_ADMISSION(BodySlots);
    CS_ADMISSION(TotalArea); CS_ADMISSION(PendingEvent); CS_ADMISSION(Obstructed);
    CS_ADMISSION(StorageCapacity); CS_ADMISSION(StalePayload);
#undef CS_ADMISSION
    }
    return "Invalid";
}
struct AdmissionCandidate {
    std::int64_t x{}, y{};
    std::uint32_t cells{}, bbox_area{};
    std::uint64_t age{}; // Completed admissions waited; independent of frame rate.
    AdmissionReason reason{AdmissionReason::None};
};
struct AdmissionStatus {
    bool census_complete{};
    std::uint32_t pending_mutations{}, pending_seeds{}, frontier_cells{};
    std::uint32_t components{}, eligible{}, deferred{}, anchored{}, unknown_boundary{}, refused_geometry{};
    std::uint32_t slots_used{}, slot_limit{}, active_bodies{}, largest_cells{};
    std::uint32_t work_last{}, work_peak{};
    std::uint64_t completed_components{}, invalidations{}, interrupted_searches{}, cached_capacity_calls{};
    AdmissionReason reason{AdmissionReason::None};
    // Bounded owner diagnostics; counts above cover every cached component.
    std::array<AdmissionCandidate, 16> candidates{};
    std::uint32_t candidate_count{};
};

// A resident, opt-in Lab catalogue. Mutation invalidation costs five labels;
// discovery resumes one BFS rather than restarting a large component each
// frame. Cached membership is derived evidence only: World remains its owner.
// Each coordinate occurs at most once in each fixed-capacity queue. All
// structures are allocated at construction, by the admitted resident area.
class ComponentDiscovery {
public:
    struct Candidate {
        std::uint64_t first_eligible{}, retry_after{};
        std::uint32_t generation{}, cells{}, canonical{}, position{kNone};
        std::uint16_t min_x{}, min_y{}, max_x{}, max_y{};
        Material material{Material::Empty};
        AdmissionReason reason{AdmissionReason::None};
        AdmissionReason blocked_reason{AdmissionReason::None};
        bool valid{}, anchored{}, unknown_boundary{}, laid{}, disturbed{};
        [[nodiscard]] std::uint32_t bbox_area() const noexcept {
            return (static_cast<std::uint32_t>(max_x) - min_x + 3U) *
                (static_cast<std::uint32_t>(max_y) - min_y + 3U);
        }
    };
    ComponentDiscovery(Bounds bounds, Limits limits, bool rooted_architecture = false, bool every_solid = true)
        : bounds_(bounds), limits_(limits), rooted_architecture_(rooted_architecture), every_solid_(every_solid), labels_(bounds.area(), kNone),
          generations_(bounds.area()), queued_(bounds.area()), queue_(bounds.area()),
          candidates_(bounds.area()), laid_(bounds.area()), lowest_(bounds.height, kNone),
          foot_(rooted_architecture ? bounds.width : 0U, bounds.height),
          deck_(rooted_architecture ? bounds.height : 0U) {
        frontier_.reserve(bounds.area()); roots_.reserve(bounds.area());
    }
    // Whether cells of this material hold together as one part.
    [[nodiscard]] bool coheres(Material value) const noexcept { return cohesive(value); }
    // Apply runs at a completed owner boundary. Preserve the drawing/lay
    // contract while reseeding the catalogue under changed contact rules.
    void configure_structure(const StructuralPlan* plan, bool reseed) {
        structure_ = plan;
        if (reseed) {
            auto saved = std::move(laid_);
            reset();
            laid_ = std::move(saved);
        }
        withdrawn_.reserve(StructuralPlan::kMaxJoins);
        if (plan) for (const auto& j : plan->joins)
            if (plan->inside(j.bx,j.by)) laid_[plan->index(j.bx,j.by)] = kDisturbed;
    }
    void disturb(std::uint32_t at) noexcept { laid_[at] = kDisturbed; }
    // Losing the last virtual tie changes a root without deleting the
    // endpoint cell. Recheck it like a real cut, even mid-survey. A
    // currently running walk must finish before revisiting its evidence.
    void withdraw_root(std::uint32_t at) {
        laid_[at] = kDisturbed;
        withdrawn_.push_back(at);
        dirty_ = true;
    }
    void reset() noexcept {
        std::fill(labels_.begin(), labels_.end(), kNone);
        std::fill(generations_.begin(), generations_.end(), 0);
        std::fill(queued_.begin(), queued_.end(), 0);
        std::fill(candidates_.begin(), candidates_.end(), Candidate{});
        std::fill(laid_.begin(), laid_.end(), std::uint8_t{0});
        std::fill(lowest_.begin(), lowest_.end(), kNone);
        std::fill(foot_.begin(), foot_.end(), bounds_.height);
        std::fill(deck_.begin(), deck_.end(), Deck{});
        roots_.clear(); frontier_.clear(); cut_.clear(); grown_.clear(); reached_.clear(); withdrawn_.clear(); head_ = count_ = cursor_ = 0;
        stage_ = Stage::Idle; walking_ = false; next_ = 0;
        active_ = false; generation_ = 0; exhausted_ = false; dirty_ = true;
        completed_ = invalidations_ = interrupted_ = finalized_ = visited_ = peeled_ = grafted_ = 0;
    }
    void invalidate(std::uint32_t at) noexcept {
        if (at >= labels_.size()) return;
        if (rooted_architecture_) forget_post(at);
        ++invalidations_;
        // Editing a representative coordinate retires its old age witness.
        // A later same-material ABA at that slot is a new candidate.
        candidates_[at].first_eligible=0;
        // The removed coordinate can join/split several neighbours. Retaining
        // all five seeds is what prevents a cut from losing one of its arms.
        visit_neighbours_and_self(at, [&](std::uint32_t cell) {
            if (active_ && labels_[cell] == root_ && generations_[cell] == generation_) {
                active_ = false; frontier_.clear(); cursor_ = 0; ++interrupted_;
                enqueue(seed_);
            }
            invalidate_label(cell);
            enqueue(cell);
        });
        dirty_ = true;
    }
    // A change that neither peel nor graft could settle on the spot. Walking a part
    // that stands on the edge of the World again after every loss costs as much as the
    // World is large, so the change is only noted, and settle() asks what it did.
    void change(std::uint32_t at, bool structural) noexcept {
        if (at >= labels_.size()) return;
        if (!rooted_architecture_) { invalidate(at); return; }
        ++invalidations_; dirty_ = true;
        if (structural) { grown_.push_back(at); return; }
        forget_post(at);
        cut_.push_back(at);
        if (!current_label(at)) return;
        auto& c = candidates_[labels_[at]];
        if (c.reason == AdmissionReason::UnknownBoundary && c.cells > 1) --c.cells;
        else invalidate_label(at); // A loose part is looked at again as a whole.
        labels_[at] = kNone;
    }
    // A settled piece was handed back to the World cell by cell. It stays put,
    // although nothing ties it to the ground, until a structural cell of it or
    // beside it goes away. Then the whole piece is a candidate again.
    void lay(std::uint32_t at) noexcept { if (at < laid_.size()) laid_[at] = kLaid; }
    void structure_changed(std::uint32_t at, bool structural) noexcept {
        if (at >= laid_.size() || structural) return;
        laid_[at] = 0;
        visit_neighbours(at, [&](std::uint32_t next) { if (laid_[next] == kLaid) laid_[next] = kDisturbed; });
    }
    // Fire and acid mostly take cells from the surface of parts that stand on
    // the edge of the World. If what surrounds the lost cell still touches
    // itself around it, nothing came apart, and walking the whole part again
    // would only find the same part. Every other loss takes the full search:
    // membership is what this census knows, so a neighbour whose own loss is
    // still waiting counts as present until its turn comes.
    [[nodiscard]] bool peel(std::uint32_t at) noexcept {
        // Beside a cut whose walk is still to come, a cell that hangs by one side may be
        // where that walk would have started. It becomes part of the cut.
        if (!rooted_architecture_ || at >= labels_.size() || !current_label(at) || !cut_.empty()) return false;
        if (structure_ && structure_->root(at)) return false;
        const auto root = labels_[at];
        auto& c = candidates_[root];
        const auto width = static_cast<std::uint32_t>(bounds_.width);
        const auto x = at % width, y = at / width;
        if (c.reason != AdmissionReason::UnknownBoundary || at == root || at == c.canonical ||
            x <= c.min_x || x >= c.max_x || y <= c.min_y || y >= c.max_y) return false;
        const auto member = [&](std::uint32_t cell) {
            return current_label(cell) && labels_[cell] == root && (!structure_ || structure_->connected(at,cell));
        };
        const std::array<std::uint32_t, 8> ring{at - width, at - width + 1, at + 1, at + width + 1,
            at + width, at + width - 1, at - 1, at - width - 1};
        unsigned beside = 0, joined = 0;
        for (unsigned i = 0; i < 8; i += 2) if (member(ring[i])) {
            ++beside;
            joined += member(ring[(i + 1) % 8]) && member(ring[(i + 2) % 8]);
        }
        if (beside == 0 || (beside > joined + 1 && !joined_nearby(at, member))) return false;
        labels_[at] = kNone; candidates_[at].first_eligible = 0; --c.cells;
        forget_post(at);
        ++peeled_; dirty_ = true;
        return true;
    }
    // The other way round: a cell more on a part that stands on the edge of the World
    // is one more of its members, as long as nothing else touches it there.
    template<class Structural>
    [[nodiscard]] bool graft(std::uint32_t at, Structural structural) noexcept {
        if (!rooted_architecture_ || at >= labels_.size()) return false;
        if (current_label(at)) return true; // Still there, of another material.
        std::uint32_t root = kNone; bool clear = true;
        visit_neighbours(at, [&](std::uint32_t next) {
            if (!structural(next)) return;
            if (!current_label(next) || (root != kNone && labels_[next] != root)) { clear = false; return; }
            root = labels_[next];
        });
        if (!clear || root == kNone || candidates_[root].reason != AdmissionReason::UnknownBoundary) return false;
        auto& c = candidates_[root];
        labels_[at] = root; generations_[at] = c.generation; ++c.cells;
        c.canonical = std::min(c.canonical, at);
        const auto x = static_cast<std::uint16_t>(at % bounds_.width), y = static_cast<std::uint16_t>(at / bounds_.width);
        c.min_x = std::min(c.min_x, x); c.max_x = std::max(c.max_x, x); c.min_y = std::min(c.min_y, y); c.max_y = std::max(c.max_y, y);
        extend_post(at);
        ++grafted_; dirty_ = true;
        return true;
    }
    // The part a cell belongs to, or kNone. Parts that stand may share a number.
    [[nodiscard]] std::uint32_t part_of(std::uint32_t at) const noexcept { return at < labels_.size() && current_label(at) ? labels_[at] : kNone; }
    [[nodiscard]] std::uint64_t grafted_cells() const noexcept { return grafted_; }
    [[nodiscard]] std::uint64_t peeled_cells() const noexcept { return peeled_; }
    [[nodiscard]] bool laid(std::uint32_t at) const noexcept { return at < laid_.size() && laid_[at] != 0; }
    template<class MaterialAt>
    std::uint32_t advance(std::uint32_t budget, std::uint64_t admission_epoch, MaterialAt material_at, bool deck_proof = true) noexcept {
        std::uint32_t used = settle(admission_epoch, material_at, budget, deck_proof);
        while (stage_ == Stage::Idle && used < budget && !exhausted_) {
            if (!active_) {
                if (count_ == 0) break;
                const auto seed = queue_[head_];
                head_ = (head_ + 1) % queue_.size(); --count_; queued_[seed] = 0;
                ++used;
                if (current_label(seed)) continue;
                const auto material = material_at(seed);
                if (!cohesive(material)) continue;
                if (generation_ == std::numeric_limits<std::uint32_t>::max()) { exhausted_ = true; break; }
                seed_ = seed; root_ = free_name(seed);
                ++generation_; cursor_ = 0; frontier_.clear(); active_ = true;
                const auto age = root_ == seed ? candidates_[root_].first_eligible : 0;
                candidates_[root_] = {};
                auto& candidate = candidates_[root_];
                candidate.first_eligible = age;
                candidate.generation = generation_; candidate.material = material;
                candidate.canonical = seed;
                candidate.min_x = candidate.max_x = static_cast<std::uint16_t>(seed % bounds_.width);
                candidate.min_y = candidate.max_y = static_cast<std::uint16_t>(seed / bounds_.width);
                enqueue_frontier(seed);
            }
            if (used == budget) break;
            const auto at = frontier_[cursor_++]; ++used; ++visited_;
            auto& candidate = candidates_[root_];
            count_in(candidate, at);
            visit_neighbours(at, [&](std::uint32_t next) {
                const auto material = material_at(next);
                candidate.anchored = candidate.anchored || (!rooted_architecture_ && material == Material::Wall);
                if ((rooted_architecture_ ? cohesive(material) : material == candidate.material) &&
                    !(labels_[next] == root_ && generations_[next] == generation_)) {
                    invalidate_label(next);
                    enqueue_frontier(next);
                }
            });
            if (cursor_ == frontier_.size()) {
                finalized_ += frontier_.size();
                list(root_, admission_epoch);
                active_ = false;
            }
        }
        return used;
    }
    [[nodiscard]] bool complete() const noexcept { return count_ == 0 && !active_ && stage_ == Stage::Idle && cut_.empty() && grown_.empty() && withdrawn_.empty(); }
    // In the middle of finding out what the noted changes did: note no others now.
    [[nodiscard]] bool settling() const noexcept { return stage_ != Stage::Idle; }
    [[nodiscard]] bool exhausted() const noexcept { return exhausted_; }
    [[nodiscard]] std::uint32_t pending() const noexcept { return static_cast<std::uint32_t>(count_ + cut_.size() + grown_.size() + withdrawn_.size()); }
    [[nodiscard]] std::uint32_t frontier_pending() const noexcept {
        return active_ ? static_cast<std::uint32_t>(frontier_.size() - cursor_) : 0;
    }
    [[nodiscard]] std::uint64_t completed_components() const noexcept { return completed_; }
    // Size of the completed frontiers processed outside the incremental walk budget.
    [[nodiscard]] std::uint64_t finalized_cells() const noexcept { return finalized_; }
    [[nodiscard]] std::uint64_t visited_cells() const noexcept { return visited_; }
    [[nodiscard]] std::uint64_t invalidations() const noexcept { return invalidations_; }
    [[nodiscard]] std::uint64_t interrupted_searches() const noexcept { return interrupted_; }
    [[nodiscard]] std::span<const std::uint32_t> roots() const noexcept { return roots_; }
    [[nodiscard]] const Candidate& candidate(std::uint32_t root) const noexcept { return candidates_[root]; }
    [[nodiscard]] bool dirty() const noexcept { return dirty_; }
    void clear_dirty() noexcept { dirty_ = false; }
    void refuse(std::uint32_t root, AdmissionReason reason) noexcept {
        if (root < candidates_.size() && candidates_[root].valid) { candidates_[root].reason = reason; dirty_ = true; }
    }
    void defer(std::uint32_t root, AdmissionReason reason, std::uint64_t retry_after) noexcept {
        auto& c=candidates_[root];c.blocked_reason=reason;c.retry_after=retry_after;dirty_=true;
    }
    void retry(std::uint32_t root) noexcept {
        auto& c=candidates_[root];
        if (c.blocked_reason!=AdmissionReason::None) {c.blocked_reason=AdmissionReason::None;c.retry_after=0;dirty_=true;}
    }
    [[nodiscard]] std::uint32_t select(bool oldest, std::uint32_t available_area, std::uint64_t call) const noexcept {
        std::uint32_t selected = kNone;
        for (const auto root : roots_) {
            const auto& next = candidates_[root];
            if (next.reason != AdmissionReason::Ready || next.bbox_area() > available_area || next.retry_after>call) continue;
            if (selected == kNone) { selected = root; continue; }
            const auto& current = candidates_[selected];
            const bool better = oldest ?
                (next.first_eligible < current.first_eligible ||
                 (next.first_eligible == current.first_eligible && next.canonical < current.canonical)) :
                (next.cells > current.cells || (next.cells == current.cells &&
                 (next.first_eligible < current.first_eligible ||
                  (next.first_eligible == current.first_eligible && next.canonical < current.canonical))));
            if (better) selected = root;
        }
        return selected;
    }
    [[nodiscard]] bool members(std::uint32_t root, std::vector<std::uint32_t>& output) const noexcept {
        output.clear();
        if (root >= candidates_.size() || !candidates_[root].valid) return false;
        const auto& c = candidates_[root];
        if (c.cells > output.capacity()) return false;
        for (std::uint32_t y = c.min_y; y <= c.max_y; ++y)
            for (std::uint32_t x = c.min_x; x <= c.max_x; ++x) {
                const auto at = y * bounds_.width + x;
                if (labels_[at] == root && generations_[at] == c.generation) output.push_back(at);
            }
        return output.size() == c.cells;
    }
    // Where a loose part too large for one piece comes apart: near each even division of
    // it, along the row or column that crosses the least of it. Two cells wide.
    void seams(std::uint32_t root, std::uint32_t side, std::vector<std::uint32_t>& output) const {
        if (root >= candidates_.size() || !candidates_[root].valid || side < 8U) return;
        const auto& c = candidates_[root];
        const auto width = static_cast<std::uint32_t>(bounds_.width);
        const auto wide = static_cast<std::uint32_t>(c.max_x) - c.min_x + 1U, high = static_cast<std::uint32_t>(c.max_y) - c.min_y + 1U;
        std::vector<std::uint32_t> columns(wide), rows(high);
        const auto member = [&](std::uint32_t at) { return labels_[at] == root && generations_[at] == c.generation; };
        for (std::uint32_t y = 0; y < high; ++y) for (std::uint32_t x = 0; x < wide; ++x)
            if (member((c.min_y + y) * width + c.min_x + x)) { ++columns[x]; ++rows[y]; }
        const auto cut = [&](const std::vector<std::uint32_t>& across, bool upright) {
            const auto length = static_cast<std::uint32_t>(across.size());
            auto parts = (length + side - 1U) / side;
            // Compact enough to hold, but too many cells or outlines: halve the longer way.
            if (parts < 2U && wide <= side && high <= side && upright == (wide >= high)) parts = 2U;
            for (std::uint32_t k = 1; k < parts; ++k) {
                const auto middle = static_cast<std::uint32_t>(std::uint64_t{length} * k / parts), reach = length / parts / 3U;
                std::uint32_t best = middle;
                for (std::uint32_t d = 0; d <= reach; ++d) for (const auto at : {middle - std::min(middle, d), std::min(length - 1U, middle + d)})
                    if (across[at] < across[best]) best = at;
                for (std::uint32_t thick = 0; thick < 2U && best + thick < length; ++thick)
                    for (std::uint32_t along = 0; along < (upright ? high : wide); ++along) {
                        const auto at = upright ? (c.min_y + along) * width + c.min_x + best + thick : (c.min_y + best + thick) * width + c.min_x + along;
                        if (member(at)) output.push_back(at);
                    }
            }
        };
        cut(columns, true); cut(rows, false);
        std::sort(output.begin(), output.end()); output.erase(std::unique(output.begin(), output.end()), output.end());
    }
    [[nodiscard]] std::size_t storage_bytes() const noexcept {
        return sizeof(*this) + (labels_.capacity() + generations_.capacity() + queue_.capacity() +
            frontier_.capacity() + roots_.capacity() + lowest_.capacity() + foot_.capacity() + cut_.capacity() + grown_.capacity()) * sizeof(std::uint32_t) + queued_.capacity() +
            candidates_.capacity() * sizeof(Candidate) + laid_.capacity() + deck_.capacity() * sizeof(Deck);
    }
    static constexpr std::uint32_t kNone = std::numeric_limits<std::uint32_t>::max();
private:
    static constexpr std::uint8_t kLaid = 1, kDisturbed = 2;
    [[nodiscard]] bool cohesive(Material value) const noexcept {
        return rooted_architecture_ ? (every_solid_ ? structural_material_supported(value) : drawn_loose(value)) :
            value == Material::Wood || value == Material::RedBrick;
    }
    void count_in(Candidate& candidate, std::uint32_t at) const noexcept {
        ++candidate.cells;
        candidate.canonical = std::min(candidate.canonical, at);
        candidate.laid = candidate.laid || laid_[at] != 0;
        candidate.disturbed = candidate.disturbed || laid_[at] == kDisturbed;
        const auto x = static_cast<std::uint16_t>(at % bounds_.width);
        const auto y = static_cast<std::uint16_t>(at / bounds_.width);
        candidate.min_x = std::min(candidate.min_x, x); candidate.max_x = std::max(candidate.max_x, x);
        candidate.min_y = std::min(candidate.min_y, y); candidate.max_y = std::max(candidate.max_y, y);
        candidate.unknown_boundary = candidate.unknown_boundary || on_edge(at);
    }
    void list(std::uint32_t root, std::uint64_t admission_epoch) noexcept {
        auto& candidate = candidates_[root];
        candidate.valid = true;
        candidate.reason = candidate.unknown_boundary ? AdmissionReason::UnknownBoundary :
            candidate.anchored || (candidate.laid && !candidate.disturbed) ? AdmissionReason::Anchored :
            candidate.cells > limits_.max_area ? AdmissionReason::ComponentCells :
            candidate.bbox_area() > limits_.max_area ? AdmissionReason::BoundingBox : AdmissionReason::Ready;
        if (candidate.reason == AdmissionReason::Ready && candidate.first_eligible == 0)
            candidate.first_eligible = admission_epoch + 1;
        candidate.position = static_cast<std::uint32_t>(roots_.size()); roots_.push_back(root);
        if (rooted_architecture_ && candidate.unknown_boundary)
            for (auto it = frontier_.rbegin(); it != frontier_.rend(); ++it) extend_post(*it);
        ++completed_; dirty_ = true;
    }
    // Each column remembers a proven continuous run down to the World edge.
    // A loss truncates the proof in O(1) before any walks. An addition only
    // extends an adjacent proof, so missed extensions cost work, never a split.
    // No assumption about the support of a neighbouring column or shared label.
    // Remember one gap-free horizontal run [left,right) per row. The run
    // proves support only while its own post still reaches the floor. Cuts
    // truncate the run at once, and checking the post on use invalidates
    // every floor above a broken column without walking any of those rows.
    struct Deck { std::uint16_t left{}, right{}, post{}; };
    void extend_post(std::uint32_t at) noexcept {
        const auto x = static_cast<std::uint16_t>(at % bounds_.width);
        const auto y = at / bounds_.width;
        auto& foot = foot_[x];
        if (y + 1U == foot && (foot == bounds_.height || !structure_ || structure_->connected(at,at + bounds_.width))) --foot;
        auto& d = deck_[y];
        if (d.right && y >= foot_[d.post]) {
            if (x + 1U == d.left && (!structure_ || structure_->connected(at,at + 1U))) --d.left;
            if (x == d.right && (!structure_ || structure_->connected(at,at - 1U))) ++d.right;
        } else if (y >= foot) d = {x,static_cast<std::uint16_t>(x+1U),x};
    }
    void forget_post(std::uint32_t at) noexcept {
        const auto x = static_cast<std::uint16_t>(at % bounds_.width);
        const auto y = at / bounds_.width;
        auto& foot = foot_[x];
        foot = std::max(foot, y + 1U);
        auto& d = deck_[y];
        if (x < d.left || x >= d.right) return;
        if (x == d.post) d = {};
        else if (x < d.post) d.left = static_cast<std::uint16_t>(x+1U);
        else d.right = x;
    }
    [[nodiscard]] bool on_edge(std::uint32_t at) const noexcept {
        const auto x = at % static_cast<std::uint32_t>(bounds_.width), y = at / static_cast<std::uint32_t>(bounds_.width);
        return x == 0 || y == 0 || x + 1U == bounds_.width || y + 1U == bounds_.height ||
            (structure_ && structure_->root(at));
    }
    [[nodiscard]] bool grounded(std::uint32_t at) const noexcept {
        return current_label(at) && candidates_[labels_[at]].reason == AdmissionReason::UnknownBoundary;
    }
    // A part goes by the number of one of its cells. A part that lost that cell keeps
    // the number, so a new part there takes the next one nobody uses.
    [[nodiscard]] std::uint32_t free_name(std::uint32_t at) const noexcept {
        while (candidates_[at].valid) at = at + 1U < candidates_.size() ? at + 1U : 0U;
        return at;
    }
    // What all the noted changes did, once every one of them is known. New cells join
    // the part that stands on the edge of the World if they touch it, and are a part of
    // their own if not. Beside each lost cell the question is whether what is left still
    // reaches the edge: the walk goes down first and stops at the edge or where an earlier
    // walk went, so a standing part costs one path and a loose one its own size. Several
    // parts that stand may come to share a number; nothing tells them apart by it.
    // It may stop after `budget` cells and go on from there the next time: a tower cut
    // free takes a walk over all of it. Until it is through, complete() is false and no
    // further change may be noted; what changes in the World meanwhile waits in its queue.
    template<class MaterialAt>
    std::uint32_t settle(std::uint64_t admission_epoch, MaterialAt material_at, std::uint32_t budget, bool deck_proof) noexcept {
        const auto structural = [&](std::uint32_t at) { return cohesive(material_at(at)); };
        if (stage_ == Stage::Idle) {
            if (cut_.empty() && grown_.empty() && withdrawn_.empty()) return 0;
            withdrawals_ = withdrawn_.size();
            // A search still under way looks for cells without a part, as this does. Take it over.
            if (active_) { active_ = false; cursor_ = 0; ++interrupted_; grown_.push_back(seed_); }
            for (; count_ != 0; --count_) {
                const auto seed = queue_[head_];
                head_ = (head_ + 1) % queue_.size(); queued_[seed] = 0; grown_.push_back(seed);
            }
            stage_ = Stage::Adopt; next_ = 0; walking_ = false; reached_.clear();
        }
        std::uint32_t work = 0;
        const auto name_part = [&] { // Everything in the frontier is one part of its own.
            if (generation_ == std::numeric_limits<std::uint32_t>::max()) { exhausted_ = true; return; }
            ++generation_;
            const auto root = free_name(frontier_.front());
            candidates_[root] = {};
            auto& c = candidates_[root];
            c.generation = generation_; c.material = material_at(frontier_.front()); c.canonical = frontier_.front();
            c.min_x = c.max_x = static_cast<std::uint16_t>(c.canonical % bounds_.width);
            c.min_y = c.max_y = static_cast<std::uint16_t>(c.canonical / bounds_.width);
            for (const auto at : frontier_) {
                queued_[at] = 0;
                count_in(c, at); labels_[at] = root; generations_[at] = generation_;
            }
            list(root, admission_epoch);
        };
        // Cells without a part, new or left over when a loose part lost one.
        const std::size_t grown = grown_.size(), starts = grown + cut_.size() * 4U;
        while (stage_ == Stage::Adopt && work < budget) {
            if (!walking_) {
                if (next_ == starts || exhausted_) { stage_ = Stage::Stand; next_ = 0; grown_.clear(); break; }
                const auto start = next_ < grown ? grown_[next_] : beside(cut_[(next_ - grown) / 4U], static_cast<unsigned>((next_ - grown) % 4U));
                ++next_;
                if (start == kNone || current_label(start) || !structural(start)) continue;
                frontier_.clear(); ground_ = kNone; cursor_ = 0; walking_ = true;
                queued_[start] = 1; frontier_.push_back(start);
            }
            for (; cursor_ < frontier_.size() && work < budget; ++cursor_, ++work) visit_neighbours(frontier_[cursor_], [&](std::uint32_t next) {
                if (queued_[next] || !structural(next)) return;
                if (grounded(next)) { if (ground_ == kNone) ground_ = labels_[next]; return; }
                invalidate_label(next); queued_[next] = 1; frontier_.push_back(next);
            });
            if (cursor_ < frontier_.size()) break;
            walking_ = false; cursor_ = 0; visited_ += frontier_.size(); finalized_ += frontier_.size();
            if (ground_ == kNone) { name_part(); continue; }
            auto& c = candidates_[ground_];
            for (auto it = frontier_.rbegin(); it != frontier_.rend(); ++it) {
                const auto at = *it;
                queued_[at] = 0;
                extend_post(at);
                count_in(c, at); labels_[at] = ground_; generations_[at] = c.generation;
            }
        }
        // Walked and known to reach the edge: 2. Walked just now: 1. Rows are stacks of
        // cells, linked through the idle queue, so the lowest cell is always at hand.
        constexpr std::uint8_t kNow = 1, kReaches = 2;
        const auto width = static_cast<std::uint32_t>(bounds_.width);
        const auto put = [&](std::uint32_t at) {
            const auto y = at / width;
            queued_[at] = kNow; frontier_.push_back(at);
            queue_[at] = lowest_[y]; lowest_[y] = at; row_ = std::max(row_, y); top_ = std::min(top_, y);
        };
        while (stage_ == Stage::Stand && work < budget) {
            if (!walking_) {
                if (next_ == cut_.size() * 4U + withdrawals_ || exhausted_) {
                    for (const auto at : reached_) queued_[at] = 0;
                    cut_.clear();
                    if (withdrawals_) withdrawn_.erase(withdrawn_.begin(), withdrawn_.begin() + static_cast<std::ptrdiff_t>(withdrawals_));
                    stage_ = Stage::Idle; break;
                }
                const auto start = next_ < cut_.size() * 4U ?
                    beside(cut_[next_ / 4U], static_cast<unsigned>(next_ % 4U)) : withdrawn_[next_ - cut_.size() * 4U];
                ++next_;
                if (start == kNone || queued_[start] || !grounded(start)) continue;
                frontier_.clear(); row_ = top_ = start / width; walking_ = true;
                put(start); bottom_ = row_;
            }
            bool edge = false, through = false;
            for (; !edge && work < budget; ++work) {
                while (row_ > top_ && lowest_[row_] == kNone) --row_;
                const auto at = lowest_[row_];
                if (at == kNone) { through = true; break; }
                lowest_[row_] = queue_[at];
                const auto x = at % width;
                const auto& d = deck_[row_];
                if (on_edge(at) || row_ >= foot_[x] ||
                    (deck_proof && x >= d.left && x < d.right && row_ >= foot_[d.post])) { edge = true; break; }
                visit_neighbours(at, [&](std::uint32_t next) {
                    if (queued_[next] == kReaches) edge = true;
                    else if (!queued_[next] && grounded(next)) put(next);
                });
                bottom_ = std::max(bottom_, row_);
            }
            if (!edge && !through) break; // Out of cells for now.
            walking_ = false;
            for (auto y = top_; y <= bottom_; ++y) lowest_[y] = kNone;
            visited_ += frontier_.size(); finalized_ += frontier_.size();
            if (edge) {
                for (auto it = frontier_.rbegin(); it != frontier_.rend(); ++it) {
                    extend_post(*it); queued_[*it] = kReaches; reached_.push_back(*it);
                }
                continue;
            }
            for (const auto at : frontier_) {
                if (auto& from = candidates_[labels_[at]]; from.cells > 1) --from.cells; else invalidate_label(at);
            }
            name_part();
        }
        return work;
    }
    // The cell on one side of another, in the order visit_neighbours goes; kNone off the grid.
    [[nodiscard]] std::uint32_t beside(std::uint32_t at, unsigned side) const noexcept {
        const auto width = static_cast<std::uint32_t>(bounds_.width);
        std::uint32_t next = kNone;
        switch (side) {
        case 0: next = at % width ? at - 1U : kNone; break;
        case 1: next = at % width + 1U < width ? at + 1U : kNone; break;
        case 2: next = at >= width ? at - width : kNone; break;
        default: next = at + width < labels_.size() ? at + width : kNone; break;
        }
        return next == kNone || !structure_ || structure_->connected(at,next) ? next : kNone;
    }
    template<class Visitor> void visit_neighbours(std::uint32_t at, Visitor visitor) noexcept {
        const auto width = static_cast<std::uint32_t>(bounds_.width);
        const auto visit = [&](std::uint32_t next) {
            if (!structure_ || structure_->connected(at,next)) visitor(next);
        };
        if (at % width) visit(at - 1);
        if (at % width + 1 < width) visit(at + 1);
        if (at >= width) visit(at - width);
        if (at + width < labels_.size()) visit(at + width);
    }
    template<class Visitor> void visit_neighbours_and_self(std::uint32_t at, Visitor visitor) noexcept {
        visitor(at); visit_neighbours(at, visitor);
    }
    // Do the members beside a lost cell still reach each other within a few cells of it?
    template<class Member> [[nodiscard]] bool joined_nearby(std::uint32_t at, Member member) const noexcept {
        constexpr int kReach = 12, kSide = 2 * kReach + 1;
        const auto width = static_cast<int>(bounds_.width), height = static_cast<int>(bounds_.height);
        const int cx = static_cast<int>(at) % width, cy = static_cast<int>(at) / width;
        std::array<std::uint8_t, kSide * kSide> seen{};
        std::array<std::uint16_t, kSide * kSide> stack{};
        const auto cell = [&](int local) { return (cy + local / kSide - kReach) * width + cx + local % kSide - kReach; };
        const auto usable = [&](int lx, int ly) {
            if (lx < 0 || ly < 0 || lx >= kSide || ly >= kSide) return false;
            const int x = cx + lx - kReach, y = cy + ly - kReach;
            return x >= 0 && y >= 0 && x < width && y < height && (lx != kReach || ly != kReach) && !seen[static_cast<std::size_t>(ly * kSide + lx)] &&
                member(static_cast<std::uint32_t>(y * width + x));
        };
        constexpr int kCentre = kReach * kSide + kReach;
        const std::array<int, 4> beside{kCentre - 1, kCentre + 1, kCentre - kSide, kCentre + kSide};
        std::size_t count = 0;
        for (const int start : beside) if (usable(start % kSide, start / kSide)) { seen[static_cast<std::size_t>(start)] = 1; stack[count++] = static_cast<std::uint16_t>(start); break; }
        while (count != 0) {
            const int local = stack[--count], lx = local % kSide, ly = local / kSide;
            for (const auto& [dx, dy] : {std::pair{-1, 0}, std::pair{1, 0}, std::pair{0, -1}, std::pair{0, 1}})
                if (usable(lx + dx, ly + dy)) { const int next = local + dy * kSide + dx; seen[static_cast<std::size_t>(next)] = 1; stack[count++] = static_cast<std::uint16_t>(next); }
        }
        return std::all_of(beside.begin(), beside.end(), [&](int local) {
            const int x = cx + local % kSide - kReach, y = cy + local / kSide - kReach;
            return x < 0 || y < 0 || x >= width || y >= height || seen[static_cast<std::size_t>(local)] || !member(static_cast<std::uint32_t>(cell(local)));
        });
    }
    [[nodiscard]] bool current_label(std::uint32_t cell) const noexcept {
        const auto root = labels_[cell];
        return root != kNone && candidates_[root].valid && candidates_[root].generation == generations_[cell];
    }
    void invalidate_label(std::uint32_t cell) noexcept {
        if (!current_label(cell)) return;
        auto& c = candidates_[labels_[cell]];
        const auto moved = roots_.back();
        roots_[c.position] = moved; candidates_[moved].position = c.position; roots_.pop_back();
        c.position = kNone; c.valid = false; dirty_ = true;
    }
    void enqueue(std::uint32_t cell) noexcept {
        if (queued_[cell]) return;
        queued_[cell] = 1; queue_[(head_ + count_) % queue_.size()] = cell; ++count_;
    }
    void enqueue_frontier(std::uint32_t cell) noexcept {
        labels_[cell] = root_; generations_[cell] = generation_; frontier_.push_back(cell);
    }
    Bounds bounds_;
    const StructuralPlan* structure_{};
    std::vector<std::uint32_t> withdrawn_;
    std::size_t withdrawals_{};
    Limits limits_;
    bool rooted_architecture_{};
    const bool every_solid_;
    std::vector<std::uint32_t> labels_, generations_;
    std::vector<std::uint8_t> queued_;
    std::vector<std::uint32_t> queue_, frontier_, roots_;
    std::vector<Candidate> candidates_;
    std::vector<std::uint8_t> laid_;
    std::vector<std::uint32_t> lowest_, cut_, grown_, reached_, foot_;
    std::vector<Deck> deck_;
    std::size_t head_{}, count_{}, cursor_{};
    std::uint32_t root_{}, seed_{}, generation_{};
    bool active_{}, exhausted_{}, dirty_{true};
    enum class Stage : std::uint8_t { Idle, Adopt, Stand } stage_{Stage::Idle};
    bool walking_{}; // One walk of settle() is under way, with what follows.
    std::size_t next_{};
    std::uint32_t ground_{}, row_{}, top_{}, bottom_{};
    std::uint64_t completed_{}, invalidations_{}, interrupted_{}, finalized_{}, visited_{}, peeled_{}, grafted_{};
};

} // namespace cybersand::object_shard
