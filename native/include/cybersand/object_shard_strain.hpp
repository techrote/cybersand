#pragma once
#include "cybersand/material_mechanical_compat.hpp"
#include "cybersand/object_shard_structure.hpp"
#include <algorithm>
#include <array>
#include <bit>
#include <cmath>
#include <cstdint>
#include <functional>
#include <span>
#include <vector>

// How hard every solid thing in a World is working, and where it gives.
//
// The World is read in blocks of 8 by 8 cells. Whatever is joined inside a block is one
// node; two nodes are joined by the cells they touch along. Weight goes from node to node
// towards the edge of the World, along the shortest way there: down is easy, sideways and
// up cost more. Every step sideways adds leverage, to one side or the other, so what is
// balanced on a column does not bend it. What a contact feels is the weight on
// it over the full depth of the section it is part of, and the leverage over that depth
// squared: a thick section works as one. Both are measured against the weaker material of the two.
//
// The drawing decides what is safe. The first answer is taken as the way things are meant
// to be, and a contact gives only when it feels clearly more than that and more than its
// material bears. So any map stands as drawn, and anything in it can be brought down.
//
// This is a game's idea of statics, not an elastic solver: it has no stiffness and no
// tension of its own. Values only: it reads cells, moves nothing and starts no thread. An
// owner may lend it one for work(), and must join that before it touches the field again.
namespace cybersand::object_shard {

[[nodiscard]] constexpr float strain_strength(Material m) noexcept {
    // Cells of concrete one cell of width can carry.
    switch (material_mechanical::crumb(m)) {
    case Material::Rust: return 2600.F;
    case Material::Cullet: return 420.F;
    case Material::Ash: return 700.F;
    case Material::Dust: return 380.F;
    default: break;
    }
    switch (m) {
    case Material::ReinforcedConcrete: return 1500.F;
    case Material::GraniteBlock: case Material::BasaltColumns: case Material::Wall: return 4000.F;
    default: return 900.F;
    }
}
// Weight in cells of concrete. Steel is about three, timber a third, water not quite a half.
[[nodiscard]] constexpr float strain_weight(Material m) noexcept {
    return static_cast<float>(kMaterialDefinitions[static_cast<std::uint16_t>(m)].density) / 2400.F;
}

// The same for every material, worked out once.
struct StrainTable { std::array<float, kMaterialCapacity> strength{}, weight{}, loose{}; std::array<std::uint8_t, kMaterialCapacity> carries{}; };
inline constexpr StrainTable kStrain = [] {
    StrainTable t;
    for (std::size_t i = 0; i < kMaterialDefinitions.size(); ++i) {
        const auto m = static_cast<Material>(i); const auto& d = kMaterialDefinitions[i];
        t.carries[i] = material_mechanical::structural_supported(m) ? 1U : 0U; t.strength[i] = strain_strength(m); t.weight[i] = strain_weight(m);
        t.loose[i] = d.valid && d.movable && d.state != MaterialState::Gas ? strain_weight(m) : 0.F;
    }
    return t;
}();

class StrainField {
public:
    static constexpr int kBlock = 8;
    static constexpr float kLever = 0.35F;      // share of a full beam's leverage: floors spread load in ways this does not see
    static constexpr float kDrawnMargin = 1.35F;
    static constexpr float kYield = 0.12F;      // of an overloaded contact, for each answer, times how far it is over
    static constexpr std::uint8_t kLoose = 255;
    struct Fracture { std::int64_t x{}, y{}; std::int32_t width{}; bool upright{}; float stress{}; };
    // Fills 64 materials of the block whose corner is (x, y), row by row, and gives the
    // weight of what is loose in it: matter that flows, and pieces that have come to lie there.
    using Reader = std::function<float(std::int64_t, std::int64_t, std::array<Material, 64>&)>;
    // Runs a number of independent jobs, side by side where the owner can.
    using Share = std::function<void(std::size_t, const std::function<void(std::size_t)>&)>;

    void configure(std::int64_t x, std::int64_t y, std::int32_t width, std::int32_t height, const StructuralPlan* plan = nullptr) {
        structure_ = plan;
        x_ = x; y_ = y; wide_ = width / kBlock; high_ = height / kBlock;
        const auto n = static_cast<std::size_t>(wide_) * static_cast<std::size_t>(high_);
        blocks_.assign(n, {}); dirty_.assign(n, 1U); queue_.clear(); queue_.reserve(n);
        local_.assign(plan ? n : 0U, {});
        endpoints_.assign(plan ? n : 0U,0U);
        if (plan) {
            ties_.reserve(plan->joins.size());
            for (const auto& j : plan->joins) if (j.active) {
                const auto mark = [&](std::int64_t px,std::int64_t py) {
                    if (px < x || py < y || px-x >= wide_*8 || py-y >= high_*8) return;
                    endpoints_[static_cast<std::size_t>((py-y)/8*wide_ + (px-x)/8)] = 1U;
                };
                mark(j.ax,j.ay); mark(j.bx,j.by);
            }
        }
        ties_.clear(); fractures_.clear(); found_.clear(); yielding_ = reroute_ = false;
        visits_ = 0;
        for (std::size_t i = 0; i < n; ++i) queue_.push_back(static_cast<std::uint32_t>(i));
        for (auto& side : sides_) side.assign(n, {});
        failing_.clear(); failing_.reserve(n * 2U);
        touching_.resize(n * 2U);
        rebuilds_ = 0;
        drawn_ = false; answers_ = 0; stage_ = 0U;
    }
    [[nodiscard]] std::uint64_t graph_builds() const noexcept { return rebuilds_; }
    [[nodiscard]] std::uint64_t block_visits() const noexcept { return visits_; }
    // Called only after joining work(). A retired tie cannot participate
    // in the next answer, including a partially computed, unpublished one.
    void reroute() noexcept {
        stage_ = 0U; found_.clear(); reroute_ = true; yielding_ = true; settled();
    }
    struct TieLoad { std::size_t join{}; float load{}, limit{}, stress{}; };
    [[nodiscard]] std::span<const TieLoad> tie_loads() const noexcept { return ties_; }
    struct Route {
        bool available{}, complete{};
        float load{}, limit_stress{};
        std::int64_t x{}, y{}, root_x{}, root_y{};
        std::size_t join{SIZE_MAX};
    };
    // Follow the most loaded outgoing edge at each node. This is one
    // measured route, not an assertion that the other branches do no work.
    // Read a published answer only, after joining the helper.
    [[nodiscard]] Route route(std::int64_t x, std::int64_t y) const noexcept {
        Route result;
        if (!ready() || busy() || reroute_ || !answers_) return result;
        auto v = node_at(x,y);
        if (v == kFar || nodes_[v].way == kFar) return result;
        result.available = true;
        result.load = nodes_[v].load;
        for (unsigned step = 0; step < 4096U; ++step) {
            if (!nodes_[v].way) {
                const auto after = std::upper_bound(blocks_.begin(),blocks_.end(),v,
                    [](auto index,const auto& block) {return index < block.first;});
                const auto block = std::distance(blocks_.begin(),after) - 1;
                result.root_x = x_ + (block % wide_) * kBlock;
                result.root_y = y_ + (block / wide_) * kBlock;
                result.complete = true;
                break;
            }
            auto best = kNoEdge;
            std::uint32_t next = kFar;
            float load = 0.F;
            for (auto i = nodes_[v].edge; i != kNoEdge;) {
                const auto& e = edges_[i];
                const auto u = e.a == v ? e.b : e.a;
                if (nodes_[u].way < nodes_[v].way && e.load > load) {
                    load = e.load; best = i; next = u;
                }
                i = e.a == v ? e.next_a : e.next_b;
            }
            if (best == kNoEdge) break;
            const auto& e = edges_[best];
            const auto stress = best < ordinary_ ? sides_[e.below][e.block].feels : ties_[best-ordinary_].stress;
            if (best >= ordinary_) result.join = ties_[best-ordinary_].join;
            if (step == 0 || stress > result.limit_stress) {
                result.limit_stress = stress;
                if (best < ordinary_) {
                    result.x = x_ + (e.block % static_cast<std::uint32_t>(wide_)) * kBlock;
                    result.y = y_ + (e.block / static_cast<std::uint32_t>(wide_)) * kBlock;
                } else {
                    const auto& j = structure_->joins[result.join];
                    result.x = j.bx; result.y = j.by;
                }
            }
            v = next;
        }
        return result;
    }
    [[nodiscard]] bool ready() const noexcept { return !blocks_.empty(); }
    void touch(std::int64_t x, std::int64_t y) {
        const auto bx = (x - x_) / kBlock, by = (y - y_) / kBlock;
        if (x < x_ || y < y_ || bx >= wide_ || by >= high_) return;
        const auto at = static_cast<std::size_t>(by) * static_cast<std::size_t>(wide_) + static_cast<std::size_t>(bx);
        if (dirty_[at] == 0U) { dirty_[at] = 1U; queue_.push_back(static_cast<std::uint32_t>(at)); }
    }
    [[nodiscard]] bool waiting() const noexcept { return !queue_.empty() || yielding_; }
    // A blow counts as weight for a few answers.
    void strike(std::int64_t x, std::int64_t y, float weight) {
        const auto bx = (x - x_) / kBlock, by = (y - y_) / kBlock;
        if (x < x_ || y < y_ || bx >= wide_ || by >= high_) return;
        blocks_[static_cast<std::size_t>(by) * static_cast<std::size_t>(wide_) + static_cast<std::size_t>(bx)].blow += weight; yielding_ = true;
    }
    [[nodiscard]] std::span<const Fracture> fractures() const noexcept { return fractures_; }
    void taken() noexcept { fractures_.clear(); }
    [[nodiscard]] std::uint64_t answers() const noexcept { return answers_; }
    [[nodiscard]] std::size_t nodes() const noexcept { return nodes_.size(); }
    [[nodiscard]] float worst() const noexcept { return worst_; }
    // The most any contact of a block feels, 1 being what it can bear.
    [[nodiscard]] float at(std::int64_t x, std::int64_t y) const noexcept {
        const auto bx = (x - x_) / kBlock, by = (y - y_) / kBlock;
        if (x < x_ || y < y_ || bx >= wide_ || by >= high_ || blocks_.empty()) return 0.F;
        const auto i = static_cast<std::size_t>(by) * static_cast<std::size_t>(wide_) + static_cast<std::size_t>(bx);
        return std::max(sides_[0][i].feels, sides_[1][i].feels);
    }

    void answer(const Reader& read) {
        if (!ready()) return;
        begin(read);
        while (busy()) go_on();
    }
    // For this many more answers whatever a contact feels is still how things are meant to
    // be: liquids find their level, grains their slope. An edit ends it.
    void settle(std::uint32_t answers) noexcept { settling_ = answers; }
    void settled() noexcept { settling_ = 0U; }
    // The same answer in four parts of like cost, for an owner that would rather spend a
    // little every turn. Only the first part looks at the World; what changes after it is
    // for the next answer.
    void begin(const Reader& read, const Share& share = {}) {
        if (!ready() || stage_ != 0U) return;
        read_blocks(read, share);
        number_nodes();
        stage_ = 1U;
    }
    void go_on() {
        if (stage_ == 1U) {
            // A moving liquid, mask or blow can change load without changing
            // routes. Keep the graph while all ports and their strengths match.
            if (rebuild_) { join(); measure_depth(); }
            else {
                for (auto& e : edges_) e.load = e.lever = 0.F;
                for (auto& section : sections_) section = {section.depth};
            }
            stage_ = 2U;
        }
        else if (stage_ == 2U) { if (rebuild_) find_way(); stage_ = 3U; }
        else if (stage_ == 3U) { carry(); judge(); stage_ = 4U; publish(); }
    }
    // The same parts for an owner with a thread to spare: work() touches nothing an owner
    // reads or marks in the meantime, and what it finds is seen only once published.
    void work() { if (stage_ == 3U) { carry(); judge(); stage_ = 4U; } else go_on(); }
    [[nodiscard]] bool judged() const noexcept { return stage_ == 4U; }
    void publish() {
        if (stage_ != 4U) return;
        fractures_.insert(fractures_.end(), found_.begin(), found_.end()); found_.clear();
        std::sort(fractures_.begin(), fractures_.end(), [](const Fracture& p, const Fracture& q) { return p.stress != q.stress ? p.stress > q.stress : p.y != q.y ? p.y < q.y : p.x < q.x; });
        worst_ = found_worst_; ++answers_; stage_ = 0U;
    }
    [[nodiscard]] bool busy() const noexcept { return stage_ != 0U; }

private:
    struct Block {
        std::array<std::uint8_t, 64> part{};    // 0 for nothing that carries, else 1 + the node of this block
        std::array<float, 4> weight{}, strength{};
        std::uint8_t parts{};
        float loose{}, blow{};
        std::uint64_t sum{};
        std::uint32_t first{};
    };
    struct Side { float drawn{}, spent{}, feels{}; };   // of the contact with the block to the right, and the one below
    struct Local {
        std::array<float,4> bending{}, transfer{};
        std::array<bool,4> fixed{};
        bool operator==(const Local&) const = default;
    };
    struct Node { float load{}, lever{}; std::uint32_t way{}, edge{}; float incoming{}, outgoing{}; };
    struct Edge { std::uint32_t a{}, b{}, block{}; float width{}, strength{}, load{}, lever{}; std::uint8_t below{}; std::uint32_t next_a{}, next_b{}; };
    struct Section { float depth{}, load{}, lever{}, peak{}, neighbour{}; };
    static constexpr std::uint32_t kFar = UINT32_MAX;

    void read_blocks(const Reader& read, const Share& share) {
        visits_ += queue_.size();
        for (const auto i : queue_) dirty_[i] = 0U;
        std::array<bool, 24> changed{};
        const auto jobs = share && queue_.size() >= 256U ? changed.size() : std::size_t{1};
        const std::function<void(std::size_t)> some = [&](std::size_t job) {
            changed[job] = read_some(read, std::span<const std::uint32_t>(queue_).subspan(queue_.size() * job / jobs, queue_.size() * (job + 1U) / jobs - queue_.size() * job / jobs));
        };
        if (jobs > 1U) share(jobs, some); else some(0U);
        rebuild_ = answers_ == 0 || reroute_ || std::any_of(changed.begin(), changed.end(), [](bool v) { return v; });
        reroute_ = false;
        queue_.clear();
    }
    bool read_some(const Reader& read, std::span<const std::uint32_t> some) {
        bool changed = false;
        std::array<Material, 64> cells{};
        for (const auto i : some) {
            auto& b = blocks_[i];
            const auto bx = static_cast<std::int64_t>(i % static_cast<std::uint32_t>(wide_)), by = static_cast<std::int64_t>(i / static_cast<std::uint32_t>(wide_));
            b.loose = read(x_ + bx * kBlock, y_ + by * kBlock, cells);
            // Most of what is awake only moved something loose: the parts of the block are as they were.
            std::uint64_t sum = 1469598103934665603ULL; for (const auto m : cells) sum = (sum ^ (kStrain.carries[static_cast<std::uint16_t>(m)] != 0U ? static_cast<std::uint16_t>(m) : 0U)) * 1099511628211ULL;
            if (sum == b.sum) continue;
            // Numbering uses the part count. Edges and section runs read only
            // the four faces and per-part strength. Interior erosion can change
            // the load without changing any of those graph inputs.
            const auto prior = b;
            Local prior_local;
            if (structure_) {
                prior_local = local_[i];
                local_[i] = {};
                local_[i].transfer.fill(1.F);
            }
            b.sum = sum;
            b.part.fill(0U); b.parts = 0U; b.weight.fill(0.F); b.strength.fill(0.F);
            std::array<std::uint8_t, 64> stack;
            for (std::uint8_t s = 0; s < 64U; ++s) {
                if (b.part[s] != 0U || kStrain.carries[static_cast<std::uint16_t>(cells[s])] == 0U) continue;
                // A block with more than four separate parts gives its smallest scraps to the last one.
                const auto part = b.parts < 4U ? ++b.parts : std::uint8_t{4};
                std::size_t n = 0; float strength = b.strength[part - 1U] > 0.F ? b.strength[part - 1U] : 1.0e9F;
                stack[n++] = s; b.part[s] = part;
                while (n != 0U) {
                    const auto c = stack[--n]; const int cx = c & 7, cy = c >> 3;
                    b.weight[part - 1U] += kStrain.weight[static_cast<std::uint16_t>(cells[c])];
                    auto capacity = kStrain.strength[static_cast<std::uint16_t>(cells[c])];
                    const auto x = x_ + bx * kBlock + cx, y = y_ + by * kBlock + cy;
                    if (structure_) {
                        const auto v = structure_->resolve(x,y,cells[c]);
                        capacity *= v.strength;
                        auto& attr = local_[i];
                        const auto p = part - 1U;
                        attr.fixed[p] = attr.fixed[p] || v.fixed;
                        attr.bending[p] = std::max(attr.bending[p],v.bending);
                        // Zero transfer isolates a region at its perimeter.
                        // Its own members continue to carry ordinary load.
                        if (v.transfer > 0.F) attr.transfer[p] = std::min(attr.transfer[p],v.transfer);
                    }
                    strength = std::min(strength,capacity);
                    const auto visit = [&](int nx, int ny) {
                        if (nx < 0 || ny < 0 || nx > 7 || ny > 7) return;
                        const auto q = static_cast<std::uint8_t>(ny * 8 + nx);
                        if (structure_ && !structure_->connected(structure_->index(x,y),structure_->index(x + nx - cx,y + ny - cy))) return;
                        if (b.part[q] == 0U && kStrain.carries[static_cast<std::uint16_t>(cells[q])] != 0U) { b.part[q] = part; stack[n++] = q; }
                    };
                    visit(cx - 1, cy); visit(cx + 1, cy); visit(cx, cy - 1); visit(cx, cy + 1);
                }
                b.strength[part - 1U] = strength;
            }
            if (!changed) {
                changed = b.parts != prior.parts || b.strength != prior.strength ||
                    (structure_ && (prior_local != local_[i] || endpoints_[i]));
                for (std::size_t k = 0; k < 8U && !changed; ++k)
                    changed = b.part[k] != prior.part[k] || b.part[56 + k] != prior.part[56 + k] ||
                        b.part[8 * k] != prior.part[8 * k] || b.part[8 * k + 7] != prior.part[8 * k + 7];
            }
        }
        return changed;
    }
    void number_nodes() {
        if (rebuild_) {
            ++rebuilds_;
            std::uint32_t n = 0;
            for (auto& b : blocks_) { b.first = n; n += b.parts; }
            nodes_.assign(n, {0.F, 0.F, kFar, kNoEdge});
        } else {
            for (auto& node : nodes_) node.lever = node.incoming = node.outgoing = 0.F;
        }
        // Loose matter rests on the first thing under it, as long as nothing but more of it lies between.
        above_.assign(static_cast<std::size_t>(wide_), 0.F);
        for (std::size_t i = 0; i < blocks_.size(); ++i) {
            auto& b = blocks_[i]; auto& down = above_[i % static_cast<std::size_t>(wide_)];
            const auto pressing = down + b.loose + b.blow;
            for (std::uint8_t p = 0; p < b.parts; ++p) nodes_[b.first + p].load = b.weight[p];
            if (b.parts != 0U) {
                std::uint8_t most = 0;
                for (std::uint8_t p = 1; p < b.parts; ++p) if (b.weight[p] > b.weight[most]) most = p;
                nodes_[b.first + most].load += pressing; down = 0.F;
            } else down = b.loose > 4.F || b.blow > 0.F ? pressing : 0.F;
            b.blow = b.blow > 1.F ? b.blow * 0.6F : 0.F;
        }
    }
    static constexpr std::uint32_t kNoEdge = UINT32_MAX;
    void join() {
        edges_.clear();
        // Emit one eight-bit contact mask per shared face while both
        // neighbours are hot. Lay out each direction in section scan order.
        std::fill(touching_.begin(), touching_.end(), 0U);
        const auto add = [&](std::uint32_t block, const Block& p, const Block& q, bool below) {
            std::array<std::uint8_t, 16> width{};
            std::uint8_t contacts = 0U;
            for (int k = 0; k < 8; ++k) {
                const auto u = below ? p.part[static_cast<std::size_t>(56 + k)] : p.part[static_cast<std::size_t>(k * 8 + 7)];
                const auto v = below ? q.part[static_cast<std::size_t>(k)] : q.part[static_cast<std::size_t>(k * 8)];
                if (u != 0U && v != 0U) {
                    if (structure_ && structure_->isolated) {
                        const auto x = x_ + (block % static_cast<std::uint32_t>(wide_)) * 8 + (below ? k : 7);
                        const auto y = y_ + (block / static_cast<std::uint32_t>(wide_)) * 8 + (below ? 7 : k);
                        if (!structure_->connected(structure_->index(x,y),structure_->index(x + !below,y + below))) continue;
                    }
                    ++width[static_cast<std::size_t>((u - 1U) * 4U + v - 1U)];
                    contacts |= static_cast<std::uint8_t>(1U << k);
                }
            }
            if (!contacts) return;
            const auto w = static_cast<std::size_t>(wide_);
            touching_[below ? blocks_.size() + block : block % w * static_cast<std::size_t>(high_) + block / w] = contacts;
            for (std::uint32_t c = 0; c < 16U; ++c) if (width[c] != 0U) {
                const auto a = p.first + c / 4U, b = q.first + c % 4U; const auto e = static_cast<std::uint32_t>(edges_.size());
                edges_.push_back({a, b, block, static_cast<float>(width[c]), std::min(p.strength[c / 4U], q.strength[c % 4U]), 0.F, 0.F, static_cast<std::uint8_t>(below), nodes_[a].edge, nodes_[b].edge});
                if (structure_) {
                    const auto& left = local_[block];
                    const auto& right = local_[block + (below ? w : 1U)];
                    const auto transfer = std::min(left.transfer[c / 4U],right.transfer[c % 4U]);
                    edges_.back().strength *= transfer;
                    edges_.back().width *= transfer;
                }
                nodes_[a].edge = e; nodes_[b].edge = e;
            }
        };
        for (std::int32_t by = 0; by < high_; ++by) for (std::int32_t bx = 0; bx < wide_; ++bx) {
            const auto i = static_cast<std::uint32_t>(by) * static_cast<std::uint32_t>(wide_) + static_cast<std::uint32_t>(bx);
            const auto& b = blocks_[i]; if (b.parts == 0U) continue;
            if (bx + 1 < wide_ && blocks_[i + 1U].parts != 0U) add(i, b, blocks_[i + 1U], false);
            if (by + 1 < high_ && blocks_[i + static_cast<std::uint32_t>(wide_)].parts != 0U) add(i, b, blocks_[i + static_cast<std::uint32_t>(wide_)], true);
        }
        // A tie carries load like another edge but never fuses distant
        // endpoints into one disconnected rigid body. Only its fixed end
        // is rooted in the strength graph. Discovery sees its supported end.
        ordinary_ = edges_.size();
        ties_.clear();
        if (!structure_) return;
        for (std::size_t i = 0; i < structure_->joins.size(); ++i) {
            const auto& j = structure_->joins[i];
            if (!j.active) continue;
            const auto a = node_at(j.ax,j.ay), b = node_at(j.bx,j.by);
            if (a == kFar || b == kFar || a == b) continue;
            const auto e = static_cast<std::uint32_t>(edges_.size());
            const auto limit = std::min(strain_strength(j.ma),strain_strength(j.mb)) * j.values.strength * j.values.transfer;
            ties_.push_back({i,0.F,limit});
            edges_.push_back({a,b,0U,j.values.transfer,limit,0.F,0.F,static_cast<std::uint8_t>(j.ay != j.by),nodes_[a].edge,nodes_[b].edge});
            nodes_[a].edge = e; nodes_[b].edge = e;
        }
    }
    [[nodiscard]] std::uint32_t node_at(std::int64_t x, std::int64_t y) const noexcept {
        if (x < x_ || y < y_ || x - x_ >= wide_ * 8 || y - y_ >= high_ * 8) return kFar;
        const auto& block = blocks_[static_cast<std::size_t>((y - y_) / 8 * wide_ + (x - x_) / 8)];
        const auto part = block.part[static_cast<std::size_t>((y - y_) % 8 * 8 + (x - x_) % 8)];
        return part ? block.first + part - 1U : kFar;
    }
    // A thick section is met by several blocks. Its depth is the whole unbroken run of cells touching along one line.
    void measure_depth() {
        run_.assign(blocks_.size() * 2U, 0.F); section_of_.assign(blocks_.size() * 2U, 0U); sections_.assign(1U, {});
        const auto w = static_cast<std::size_t>(wide_);
        const auto line = [&](std::size_t start, std::size_t step, std::size_t count, bool below) {
            const auto offset = below ? blocks_.size() + start : start * count;
            std::size_t from = 0; float length = 0.F;
            const auto close = [&](std::size_t to) {
                const auto id = static_cast<std::uint32_t>(sections_.size()); sections_.push_back({length, 0.F, 0.F});
                for (auto q = from; q <= to && q < count; ++q) { const auto at = (start + q * step) * 2U + (below ? 1U : 0U); if (length > run_[at]) { run_[at] = length; section_of_[at] = id; } }
            };
            for (std::size_t q = 0; q < count; ++q) {
                const auto mask = touching_[offset + q];
                if (mask == 0U) { if (length > 0.F) close(q == 0U ? 0U : q - 1U); length = 0.F; continue; }
                if (mask == 255U) {
                    if (length == 0.F) from = q;
                    length += 8.F;
                    continue;
                }
                for (int k = 0; k < 8; ++k) {
                    if ((mask & (1U << k)) != 0U) { if (length == 0.F) from = q; length += 1.F; }
                    else if (length > 0.F) { close(q); length = 0.F; }
                }
            }
            if (length > 0.F) close(count - 1U);
        };
        for (std::size_t bx = 0; bx + 1U < w; ++bx) line(bx, w, static_cast<std::size_t>(high_), false);
        for (std::size_t by = 0; by + 1U < static_cast<std::size_t>(high_); ++by) line(by * w, 1U, w, true);
    }
    // Steps to the edge of the World: 2 for one that stands on something, 4 for one that hangs, 5 for one held from the side.
    void find_way() {
        for (auto& ring : rings_) ring.clear();
        order_.clear(); order_.reserve(nodes_.size());
        for (std::size_t i = 0; i < blocks_.size(); ++i) {
            const auto bx = i % static_cast<std::size_t>(wide_), by = i / static_cast<std::size_t>(wide_);
            const bool boundary = bx == 0U || bx + 1U == static_cast<std::size_t>(wide_) || by + 1U == static_cast<std::size_t>(high_) || by == 0U;
            if (!boundary && !structure_) continue;
            for (std::uint8_t p = 0; p < blocks_[i].parts; ++p) if (boundary || local_[i].fixed[p]) {
                nodes_[blocks_[i].first + p].way = 0U; rings_[0].push_back(blocks_[i].first + p);
            }
        }
        std::size_t idle = 0;
        for (std::uint32_t d = 0; idle < rings_.size(); ++d) {
            auto& ring = rings_[d % rings_.size()];
            if (ring.empty()) { ++idle; continue; }
            idle = 0;
            for (std::size_t k = 0; k < ring.size(); ++k) {
                const auto u = ring[k]; if (nodes_[u].way != d) continue;
                nodes_[u].way = d | kDone; order_.push_back(u);
                each(u, [&](const Edge& e, std::uint32_t v) {
                    if (nodes_[v].way != kFar && (nodes_[v].way & kDone) != 0U) return;
                    const auto next = d + cost(e, v);
                    if (next < nodes_[v].way) { nodes_[v].way = next; rings_[next % rings_.size()].push_back(v); }
                });
            }
            ring.clear();
        }
        for (const auto u : order_) nodes_[u].way &= ~kDone;
    }
    static constexpr std::uint32_t kDone = std::uint32_t{1} << 31;
    template <class F> void each(std::uint32_t u, F&& f) const {
        for (auto e = nodes_[u].edge; e != kNoEdge;) { const auto& x = edges_[e]; const bool a = x.a == u; f(x, a ? x.b : x.a); e = a ? x.next_a : x.next_b; }
    }
    // What it costs v to be carried across e. In a pair the first is above, or to the left.
    static std::uint32_t cost(const Edge& e, std::uint32_t v) noexcept { return e.below == 0U ? 5U : v == e.a ? 2U : 4U; }
    void carry() {
        for (std::size_t k = order_.size(); k-- > 0U;) {
            const auto v = order_[k]; const auto& node = nodes_[v]; if (node.way == 0U) continue;
            float room = 0.F;
            const auto share = [&](const Edge& e, std::uint32_t u) {
                if (nodes_[u].way >= node.way) return 0.F;
                const auto slack = static_cast<float>(nodes_[u].way + cost(e, v) - node.way);
                return e.width / ((1.F + slack) * (1.F + slack));
            };
            each(v, [&](const Edge& e, std::uint32_t u) { room += share(e, u); });
            if (room <= 0.F) continue;
            const float load = node.load, lever = node.lever;
            for (auto i = node.edge; i != kNoEdge;) {
                auto& e = edges_[i]; const bool a = e.a == v; const auto u = a ? e.b : e.a; const auto part = share(e, u) / room;
                i = a ? e.next_a : e.next_b;
                if (part <= 0.F) continue;
                e.load = load * part;
                e.lever = e.below != 0U ? lever * part * 0.5F : (lever + (a ? -load : load) * static_cast<float>(kBlock)) * part;
                nodes_[u].load += e.load; nodes_[u].lever += e.lever;
            }
        }
    }
    void judge() {
        found_worst_ = 0.F; yielding_ = false; failing_.clear();
        for (auto& side : sides_) for (auto& s : side) s.feels = 0.F;
        for (std::size_t i = 0; i < ties_.size(); ++i) {
            auto& t = ties_[i];
            const auto& e = edges_[ordinary_ + i];
            const auto& tie = structure_->joins[t.join];
            t.load = e.load;
            t.stress = (t.load + kLever * std::abs(e.lever) * tie.values.bending / kBlock) / t.limit;
        }
        for (const auto& e : contacts()) { auto& t = sections_[section_of_[static_cast<std::size_t>(e.block) * 2U + e.below]]; t.load += e.load; t.lever += e.lever; }
        for (const auto& e : contacts()) {
            if (e.load <= 0.F) continue;
            const auto& t = sections_[section_of_[static_cast<std::size_t>(e.block) * 2U + e.below]]; if (t.depth <= 0.F) continue;
            float bending = 1.F;
            if (structure_) {
                const auto dest = e.block + (e.below ? static_cast<std::uint32_t>(wide_) : 1U);
                bending = std::max(local_[e.block].bending[e.a - blocks_[e.block].first],local_[dest].bending[e.b - blocks_[dest].first]);
            }
            const auto feels = (t.load / t.depth + kLever * bending * 6.F * std::abs(t.lever) / (t.depth * t.depth)) / e.strength;
            auto& s = sides_[e.below][e.block]; s.feels = std::max(s.feels, feels);
        }
        for (std::uint8_t below = 0; below < 2U; ++below) for (std::size_t i = 0; i < blocks_.size(); ++i) {
            auto& s = sides_[below][i];
            if (!drawn_ || settling_ != 0U) { s.drawn = std::max(drawn_ ? s.drawn : 0.F, s.feels * kDrawnMargin); s.spent = 0.F; }
            const auto bears = std::max(1.F, s.drawn); const auto over = s.feels / bears;
            s.feels = over; found_worst_ = std::max(found_worst_, over);
            if (over <= 1.F) { s.spent = std::max(0.F, s.spent - kYield * 0.5F); continue; }
            s.spent += kYield * std::min(over, 6.F); yielding_ = true;
            if (s.spent < 1.F) continue;
            const auto at = static_cast<std::uint32_t>(i * 2U + below);
            failing_.push_back(at);
            auto& section = sections_[section_of_[at]];
            section.peak = std::max(section.peak, over);
        }
        if (!failing_.empty()) release();
        drawn_ = true; if (settling_ != 0U) { --settling_; yielding_ = true; } // Come back for the next one.
    }

    // A load that snaps a beam cannot also snap every joint between the beam
    // and the pier in the same answer. Break at peaks along actual load paths.
    // Two arms resting on the same pier do not compete with each other. A thick
    // section competes as one, including where only one face touches the beam.
    [[nodiscard]] std::span<const Edge> contacts() const noexcept { return {edges_.data(),ordinary_}; }
    void release() {
        if (failing_.size() > 1U) {
            for (const auto& e : contacts()) if (e.load > 0.F) {
                const auto& section = sections_[section_of_[e.block * 2U + e.below]];
                if (section.peak == 0.F) continue;
                const bool forward = nodes_[e.a].way > nodes_[e.b].way;
                auto& from = nodes_[forward ? e.a : e.b];
                auto& to = nodes_[forward ? e.b : e.a];
                from.outgoing = std::max(from.outgoing, section.peak);
                to.incoming = std::max(to.incoming, section.peak);
            }
            for (const auto& e : contacts()) if (e.load > 0.F) {
                auto& section = sections_[section_of_[e.block * 2U + e.below]];
                if (section.peak == 0.F) continue;
                const bool forward = nodes_[e.a].way > nodes_[e.b].way;
                const auto& from = nodes_[forward ? e.a : e.b];
                const auto& to = nodes_[forward ? e.b : e.a];
                section.neighbour = std::max(section.neighbour, std::max(from.incoming, to.outgoing));
            }
        }
        for (const auto at : failing_) {
            const auto below = at % 2U, i = at / 2U;
            auto& side = sides_[below][i];
            const auto& section = sections_[section_of_[at]];
            // A weaker face is still at yield. If its load survives the break
            // it can go on the very next answer, with no new grace period.
            if (section.neighbour > section.peak) { side.spent = 1.F; continue; }
            side.spent = 0.F;
            const auto bx = static_cast<std::int64_t>(i % static_cast<std::uint32_t>(wide_)), by = static_cast<std::int64_t>(i / static_cast<std::uint32_t>(wide_));
            found_.push_back({x_ + bx * kBlock + (below ? 0 : kBlock - 1), y_ + by * kBlock + (below ? kBlock - 1 : 0), kBlock, below == 0U, side.feels});
        }
    }

    std::int64_t x_{}, y_{}; std::int32_t wide_{}, high_{};
    const StructuralPlan* structure_{};
    std::vector<Local> local_;
    std::vector<std::uint8_t> endpoints_;
    std::vector<TieLoad> ties_;
    std::size_t ordinary_{};
    std::uint64_t visits_{};
    bool reroute_{};
    std::vector<std::uint8_t> touching_;
    std::uint64_t rebuilds_{};
    std::vector<Block> blocks_; std::vector<std::uint8_t> dirty_; std::vector<std::uint32_t> queue_, order_, failing_;
    std::array<std::vector<Side>, 2> sides_; std::vector<Node> nodes_; std::vector<Edge> edges_;
    std::vector<float> above_, run_; std::vector<std::uint32_t> section_of_; std::vector<Section> sections_; std::array<std::vector<std::uint32_t>, 6> rings_;
    std::vector<Fracture> fractures_, found_;
    std::uint64_t answers_{}; float worst_{}, found_worst_{}; bool drawn_{}, yielding_{}, rebuild_{}; std::uint8_t stage_{}; std::uint32_t settling_{};
};

} // namespace cybersand::object_shard
