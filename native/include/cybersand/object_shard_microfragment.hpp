#pragma once
// Experimental exact-geometry predicates. These values grant no material
// authority and never create, step, or retire a mechanical resource.
#include "cybersand/object_shard.hpp"
#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>

namespace cybersand::object_shard::microfragment_detail {
inline bool close(double a, double b) noexcept {
    return std::isfinite(a) && std::isfinite(b) &&
        std::abs(a-b) <= 1e-5 + 1e-6*std::max(std::abs(a),std::abs(b));
}
inline bool finite(const MicrofragmentObservation& p) noexcept {
    for (const auto value : {p.x,p.y,p.rotation,p.vx,p.vy,p.angular_velocity})
        if (!std::isfinite(value)) return false;
    return true;
}
inline bool same_mass(const MassProperties& a,const MassProperties& b) noexcept {
    return close(a.mass,b.mass) && close(a.com_x,b.com_x) &&
        close(a.com_y,b.com_y) && close(a.inertia,b.inertia);
}
inline bool eligible(const FragmentCapture& capture) noexcept {
    if (capture.atoms.empty() || capture.atoms.size()>kMicrofragmentAtoms ||
        !capture.bounds.width || !capture.bounds.height || !capture.component_digest)
        return false;
    for (const auto& atom : capture.atoms)
        if (atom.role!=Role::Structural || atom.payload.material!=Material::RedBrick ||
            atom.payload.state_a || atom.payload.state_b || atom.payload.temperature!=200 ||
            !atom.schedule.incarnation || atom.local_index>=capture.bounds.area())
            return false;
    return true;
}
// Coalesce the same exact row runs as the raw-RID helper. This discovers no
// components: it consumes the existing Registry's authenticated extraction.
inline Outcome row_run_cover(const FragmentCapture& capture,
        std::array<Rect,kMicrofragmentShapes>& result,std::uint32_t& count,
        bool transposed=false) noexcept {
    count=0;result={};
    if (!eligible(capture)) return Outcome::Unsupported;
    std::array<std::uint32_t,kMicrofragmentAtoms> occupied{};
    for (std::size_t i=0;i<capture.atoms.size();++i) {
        const auto local=capture.atoms[i].local_index;
        occupied[i]=transposed ? (local%capture.bounds.width)*capture.bounds.height+
            local/capture.bounds.width : local;
    }
    std::sort(occupied.begin(),occupied.begin()+static_cast<std::ptrdiff_t>(capture.atoms.size()));
    for (std::size_t i=1;i<capture.atoms.size();++i)
        if (occupied[i]==occupied[i-1]) return Outcome::Invalid;
    const auto width=static_cast<std::uint32_t>(transposed ? capture.bounds.height : capture.bounds.width);
    std::size_t cursor=0;
    while (cursor<capture.atoms.size()) {
        const auto y=occupied[cursor]/width;
        const auto x=occupied[cursor]%width;
        auto end=x+1; ++cursor;
        while (cursor<capture.atoms.size() && occupied[cursor]/width==y &&
               occupied[cursor]%width==end) {++end;++cursor;}
        std::uint32_t previous=count;
        for (std::uint32_t i=0;i<count;++i)
            if (result[i].x==x && result[i].width==end-x &&
                static_cast<std::uint32_t>(result[i].y)+result[i].height==y) {
                previous=i;break;
            }
        if (previous<count) {
            if (result[previous].height==UINT16_MAX) return Outcome::Capacity;
            ++result[previous].height;
        } else {
            if (count==kMicrofragmentShapes) return Outcome::Capacity;
            result[count++]={static_cast<std::uint16_t>(x),static_cast<std::uint16_t>(y),
                static_cast<std::uint16_t>(end-x),1};
        }
    }
    return Outcome::Accepted;
}
// Historical geometry-only alternate control. An exact occupied union does
// not qualify a different contact decomposition for coherent-body mechanics;
// production admission and installation use the canonical row-run cover.
inline Outcome cover(const FragmentCapture& capture,
        std::array<Rect,kMicrofragmentShapes>& result,std::uint32_t& count) noexcept {
    const auto original=row_run_cover(capture,result,count);
    if (original!=Outcome::Capacity) return original;
    std::array<Rect,kMicrofragmentShapes> alternate{};
    std::uint32_t alternate_count=0;
    if (row_run_cover(capture,alternate,alternate_count,true)!=Outcome::Accepted)
        return original;
    for (std::uint32_t i=0;i<alternate_count;++i) {
        const auto rectangle=alternate[i];
        alternate[i]={rectangle.y,rectangle.x,rectangle.height,rectangle.width};
    }
    result=alternate;count=alternate_count;
    return Outcome::Accepted;
}
// An alternate rectangle insertion order is allowed; phantom, missing, and
// duplicate covered cells are not. Each installed rectangle is bounded by the
// exact atom count before iteration, so hostile extents cannot amplify work.
inline bool exact_geometry(const FragmentCapture& capture,
        const MicrofragmentInstallation& installed) noexcept {
    if (!eligible(capture) || !installed.shape_count ||
        installed.shape_count>kMicrofragmentShapes ||
        !same_mass(capture.mass,installed.mass)) return false;
    std::array<bool,kMicrofragmentAtoms> covered{};
    std::uint32_t total=0;
    for (std::uint32_t i=0;i<installed.shape_count;++i) {
        const auto& rect=installed.shapes[i];
        const auto area=static_cast<std::uint32_t>(rect.width)*rect.height;
        if (!rect.width || !rect.height || area>capture.atoms.size() ||
            total>capture.atoms.size() || area>capture.atoms.size()-total ||
            static_cast<std::uint32_t>(rect.x)+rect.width>capture.bounds.width ||
            static_cast<std::uint32_t>(rect.y)+rect.height>capture.bounds.height)
            return false;
        for (std::uint32_t y=rect.y;y<static_cast<std::uint32_t>(rect.y)+rect.height;++y)
            for (std::uint32_t x=rect.x;x<static_cast<std::uint32_t>(rect.x)+rect.width;++x) {
                const auto local=y*capture.bounds.width+x;
                std::size_t atom=0;
                while (atom<capture.atoms.size() && capture.atoms[atom].local_index!=local) ++atom;
                if (atom==capture.atoms.size() || covered[atom]) return false;
                covered[atom]=true;++total;
            }
    }
    return total==capture.atoms.size();
}
inline bool canonical_geometry(const FragmentCapture& capture,
        const MicrofragmentInstallation& installed) noexcept {
    if (!exact_geometry(capture,installed)) return false;
    std::array<Rect,kMicrofragmentShapes> canonical{};
    std::uint32_t count{};
    if (row_run_cover(capture,canonical,count)!=Outcome::Accepted || count!=installed.shape_count)
        return false;
    // Collider boundaries and their insertion order determine the selected
    // solver's contact constraints, even when two covers occupy equal area.
    return std::equal(canonical.begin(),canonical.begin()+count,installed.shapes.begin());
}
inline bool same_installation(const MicrofragmentInstallation& a,
        const MicrofragmentInstallation& b) noexcept {
    return a.reservation==b.reservation && a.observation==b.observation &&
        a.mass.mass==b.mass.mass && a.mass.com_x==b.mass.com_x &&
        a.mass.com_y==b.mass.com_y && a.mass.inertia==b.mass.inertia &&
        a.shape_count==b.shape_count && a.shapes==b.shapes;
}
} // namespace cybersand::object_shard::microfragment_detail

