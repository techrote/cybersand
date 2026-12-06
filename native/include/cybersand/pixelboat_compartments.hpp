#pragma once
#include <algorithm>
#include <array>
#include <cmath>
#include <cstddef>
#include <cstdint>
#include <numeric>

namespace cybersand::pixelboat {
// Integer-owned water in two bounded vessel-local compartments. No World
// pointer or engine object crosses this pure mass/redistribution contract.
inline constexpr std::size_t kCompartments = 2;
inline constexpr std::size_t kColumns = 14;
inline constexpr std::size_t kRows = 6;
inline constexpr std::size_t kCompartmentCells = kColumns * kRows;
inline constexpr std::size_t kCellCount = kCompartments * kCompartmentCells;

struct MassProperties { double mass = 0, x = 0, y = 0, inertia = 0; };

// The two watertight spaces are shared ballast/flood tanks. Target control
// moves existing external Water into these exact reservoirs; it neither
// changes their geometric capacity nor introduces a second Water inventory.
inline std::array<std::uint64_t,kCompartments> ballast_targets(
        double fill,double trim,std::uint16_t quantum) {
    std::array<std::uint64_t,kCompartments> out{};
    if (!quantum || !std::isfinite(fill) || !std::isfinite(trim) || fill<0 || fill>1 || trim< -1 || trim>1) return out;
    const auto capacity=kCompartmentCells*static_cast<std::uint64_t>(quantum);
    const auto total=static_cast<std::uint64_t>(std::llround(fill*2.*static_cast<double>(capacity)));
    const auto half=static_cast<double>(total)*.5;
    const auto room=std::min(half,static_cast<double>(capacity)-half);
    out[0]=static_cast<std::uint64_t>(std::llround(half-trim*room));
    out[1]=total-out[0];
    return out;
}

// A bounded orifice law in the game's cell units. The 32-cell/s ceiling is
// explicit numerical admission, not a calibrated discharge coefficient.
// Positive head admits Water; negative head permits real exterior discharge.
inline double breach_rate(double severity,double head) {
    if (!std::isfinite(severity) || !std::isfinite(head) || severity<=0) return 0;
    return std::copysign(32.*std::clamp(severity,0.,1.)*
        std::sqrt(std::min(16.,std::abs(head))/16.),head);
}

struct Compartments {
    std::array<std::uint16_t,kCellCount> cells{};

    static constexpr std::size_t index(std::size_t compartment, std::size_t x, std::size_t y) {
        return compartment * kCompartmentCells + y * kColumns + x;
    }
    static constexpr double local_x(std::size_t i) {
        return static_cast<double>((i / kCompartmentCells) * kColumns + i % kColumns) + .5 - kColumns;
    }
    static constexpr double local_y(std::size_t i) {
        return static_cast<double>((i % kCompartmentCells) / kColumns) + .5 - kRows * .5;
    }
    [[nodiscard]] std::uint64_t quantity(std::size_t compartment = kCompartments) const {
        if (compartment < kCompartments) {
            const auto first = cells.begin() + static_cast<std::ptrdiff_t>(compartment * kCompartmentCells);
            return std::accumulate(first,first + static_cast<std::ptrdiff_t>(kCompartmentCells),std::uint64_t{0});
        }
        return std::accumulate(cells.begin(),cells.end(),std::uint64_t{0});
    }
    [[nodiscard]] bool valid(std::uint16_t quantum) const {
        return quantum != 0 && std::all_of(cells.begin(),cells.end(),[quantum](auto q){return q<=quantum;});
    }
    [[nodiscard]] std::uint64_t room(std::size_t compartment,std::uint16_t quantum) const {
        return compartment < kCompartments && valid(quantum)
            ? kCompartmentCells * static_cast<std::uint64_t>(quantum) - quantity(compartment) : 0;
    }
    [[nodiscard]] double head_at(std::size_t compartment,double x,double y,
            double gx,double gy,std::uint16_t quantum) const {
        if (compartment>=kCompartments || !valid(quantum) || !std::isfinite(x) ||
            !std::isfinite(y) || !std::isfinite(gx) || !std::isfinite(gy)) return 0;
        double surface=INFINITY;
        const auto first=compartment*kCompartmentCells;
        const double cell_height=std::abs(gx)+std::abs(gy);
        for (std::size_t i=first;i<first+kCompartmentCells;++i) {
            if (!cells[i]) continue;
            // The occupied fraction lies at the lower potential side of the
            // unit cell. Relaxation owns redistribution; this getter is pure.
            const double fraction=static_cast<double>(cells[i])/quantum;
            surface=std::min(surface,gx*local_x(i)+gy*local_y(i)+(.5-fraction)*cell_height);
        }
        return std::isfinite(surface)?std::clamp(gx*x+gy*y-surface,0.,32.):0.;
    }
    // Intake enters at the outer bottom corner. A successful caller must first
    // remove exactly the returned quantity from its external Water authority.
    std::uint32_t receive(std::size_t compartment,std::uint32_t amount,std::uint16_t quantum) {
        if (compartment >= kCompartments || !valid(quantum)) return 0;
        const auto requested=amount;
        for (std::size_t row=kRows;row>0 && amount;--row) for (std::size_t col=0;col<kColumns && amount;++col) {
            const auto x=compartment==0 ? col : kColumns-1-col;
            auto& q=cells[index(compartment,x,row-1)];
            const auto moved=std::min<std::uint32_t>(amount,static_cast<std::uint32_t>(quantum-q));
            q=static_cast<std::uint16_t>(q+moved); amount-=moved;
        }
        return requested-amount;
    }
    // Distributed bilge pickup represents installed plumbing, not an invented
    // sink. Caller commits an external discharge before draining this amount.
    std::uint32_t drain(std::size_t compartment,std::uint32_t amount) {
        if (compartment>=kCompartments) return 0;
        const auto requested=amount;
        for (std::size_t row=kRows;row>0 && amount;--row) for (std::size_t col=0;col<kColumns && amount;++col) {
            auto& q=cells[index(compartment,col,row-1)];
            const auto moved=std::min<std::uint32_t>(amount,q);
            q=static_cast<std::uint16_t>(q-moved); amount-=moved;
        }
        return requested-amount;
    }
    // One finite internal pump moves existing custody between the exact two
    // reservoirs. Stage both sides; no World inventory or mass is introduced.
    std::uint32_t transfer(std::size_t source,std::size_t target,
            std::uint32_t limit,std::uint16_t quantum) {
        if (source>=kCompartments || target>=kCompartments || source==target || !valid(quantum)) return 0;
        const auto amount=static_cast<std::uint32_t>(std::min({static_cast<std::uint64_t>(limit),
            quantity(source),room(target,quantum)}));
        if (!amount) return 0;
        auto staged=*this;
        if (staged.drain(source,amount)!=amount || staged.receive(target,amount,quantum)!=amount) return 0;
        cells=staged.cells;
        return amount;
    }
    // Actuated, distributed internal equalization manifold. Transfer at most
    // the caller's integer budget toward equal quantities; no external cell or
    // ingress/discharge ledger is touched. Stage both sides atomically. This
    // is not an unvented pressure law or a resolved sloshing velocity field.
    std::uint32_t equalize(std::uint16_t quantum,std::uint32_t limit) {
        if (!limit || !valid(quantum)) return 0;
        const auto aft=quantity(0),fore=quantity(1);
        const auto difference=aft>fore ? aft-fore : fore-aft;
        const auto amount=static_cast<std::uint32_t>(std::min<std::uint64_t>(limit,difference/2U));
        if (!amount) return 0;
        const std::size_t source=aft>fore ? 0U : 1U;
        return transfer(source,1U-source,amount,quantum);
    }
    void relax(double gx,double gy,std::uint16_t quantum,std::uint64_t tick) {
        if (!valid(quantum) || !std::isfinite(gx) || !std::isfinite(gy)) return;
        // Bounded hydrostatic free-surface approximation. Order all 84 cells
        // by gravitational potential and move at most two cell volumes per
        // compartment per tick. This conserves integer quantity exactly and
        // permits trim-dependent COM changes; it is not momentum-resolved CFD.
        std::array<std::size_t,kCompartmentCells> order{};
        std::array<double,kCompartmentCells> potentials{};
        for (std::size_t compartment=0;compartment<kCompartments;++compartment) {
            // Empty and saturated isolated compartments are exact fixed points
            // of both redistribution and lateral levelling, at every attitude.
            const auto total=quantity(compartment);
            if (!total || total==kCompartmentCells*static_cast<std::uint64_t>(quantum)) continue;
            const auto first=compartment*kCompartmentCells;
            for (std::size_t i=0;i<kCompartmentCells;++i) {
                order[i]=first+i;
                potentials[i]=gx*local_x(first+i)+gy*local_y(first+i);
            }
            // Compute each potential once, preserving the original arithmetic,
            // global index tie-break, movement budget and sorted ordering.
            const auto potential=[&](std::size_t i){return potentials[i-first];};
            std::sort(order.begin(),order.end(),[&](std::size_t a,std::size_t b){
                const auto pa=potential(a),pb=potential(b);
                if (pa!=pb) return pa>pb;
                // Stable deterministic alternating tie preference avoids a
                // persistent left/right numerical bias at level attitude.
                return (tick&1U) ? a>b : a<b;
            });
            std::uint32_t budget=2U*quantum;
            std::size_t high=0,low=kCompartmentCells-1;
            while (high<low && budget) {
                auto& dst=cells[order[high]];
                auto& src=cells[order[low]];
                if (dst==quantum) {++high;continue;}
                if (!src) {--low;continue;}
                if (potential(order[high])-potential(order[low])<=.1) break;
                const auto moved=std::min({budget,static_cast<std::uint32_t>(src),
                    static_cast<std::uint32_t>(quantum-dst)});
                dst=static_cast<std::uint16_t>(dst+moved);
                src=static_cast<std::uint16_t>(src-moved); budget-=moved;
            }
            // Equal-height lateral levelling is conservative and bounded.
            if (std::abs(gx)<.05 && gy>.5) for (std::size_t y=0;y<kRows;++y)
                for (std::size_t n=1;n<kColumns;++n) {
                    const auto x=(tick&1U) ? kColumns-n : n;
                    auto& a=cells[index(compartment,x-1,y)]; auto& b=cells[index(compartment,x,y)];
                    const auto total=static_cast<std::uint32_t>(a)+b;
                    a=static_cast<std::uint16_t>(total/2U);
                    b=static_cast<std::uint16_t>(total-a);
                }
        }
    }
    [[nodiscard]] MassProperties mass_properties(std::uint16_t quantum,double density) const {
        MassProperties out;
        if (!valid(quantum) || !std::isfinite(density) || density<0) return out;
        for (std::size_t i=0;i<kCellCount;++i) {
            const double mass=static_cast<double>(cells[i])*density/quantum;
            out.mass+=mass; out.x+=mass*local_x(i); out.y+=mass*local_y(i);
        }
        if (!(out.mass>0)) return out;
        out.x/=out.mass; out.y/=out.mass;
        for (std::size_t i=0;i<kCellCount;++i) {
            const double mass=static_cast<double>(cells[i])*density/quantum;
            const auto dx=local_x(i)-out.x,dy=local_y(i)-out.y;
            out.inertia+=mass*(dx*dx+dy*dy+1./6.);
        }
        return out;
    }
};
} // namespace cybersand::pixelboat
