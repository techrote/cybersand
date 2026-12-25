#include "cybersand/object_shard_contact.hpp"

#include <array>
#include <cmath>
#include <cstdio>
#include <limits>

namespace {
using namespace cybersand;
using namespace cybersand::object_shard;
using namespace cybersand::object_shard::contact;
std::uint64_t checks{}, failures{};
void check(bool pass, const char* description, int line) {
    ++checks;
    if (!pass) { ++failures; std::fprintf(stderr, "FAIL %d: %s\n", line, description); }
}
#define CHECK(expression) check((expression), #expression, __LINE__)

void portable_magnitude_matches_independent_reference() {
    const auto tiny = std::numeric_limits<double>::denorm_min();
    const auto normal_min = std::numeric_limits<double>::min();
    const std::array<double, 20> components{0.0, -0.0, tiny, -tiny, 3 * tiny,
        normal_min, -normal_min, std::nextafter(normal_min, 0.0), 1e-200, -1e-100,
        1e-9, -0.125, 1.0, -3.0, 4.0, 65'535.0,
        kCoordinateLimit, -kCoordinateLimit, 2 * kCoordinateLimit, -2 * kCoordinateLimit};
    // std::hypot is an independent test-only reference. Production contact
    // code intentionally avoids its build-host GLIBC_2.35 symbol dependency.
    for (double x : components) for (double y : components) {
        const auto expected = std::hypot(x, y);
        const auto actual = magnitude(x, y);
        const auto tolerance = 3 * std::numeric_limits<double>::epsilon() * expected + 2 * tiny;
        CHECK(std::isfinite(actual) && actual >= 0.0);
        CHECK(std::abs(actual - expected) <= tolerance);
        CHECK(actual == magnitude(y, x));
    }
    CHECK(magnitude(0.0, -0.0) == 0.0 && !std::signbit(magnitude(-0.0, -0.0)));
    CHECK(magnitude(tiny, 0.0) == tiny);
    CHECK(magnitude(0.0, -tiny) == tiny);
    CHECK(magnitude(tiny, tiny) != 0.0);
    CHECK(magnitude(3.0, 4.0) == 5.0);
    CHECK(magnitude(-3.0, -4.0) == 5.0);
}

void portable_magnitude_preserves_admitted_envelope_boundaries() {
    const Pose origin{};
    const auto below = std::nextafter(4.0, 0.0);
    const auto above = std::nextafter(4.0, std::numeric_limits<double>::infinity());
    CHECK(plan_sweep(origin, {below, 0, 0}, 1, 1).outcome == Outcome::Accepted);
    CHECK(plan_sweep(origin, {4, 0, 0}, 1, 1).outcome == Outcome::Accepted);
    CHECK(plan_sweep(origin, {above, 0, 0}, 1, 1).outcome == Outcome::Unsupported);
    CHECK(plan_sweep(origin, {-4, 0, 0}, 1, 1).outcome == Outcome::Accepted);
    CHECK(plan_sweep(origin, {-above, 0, 0}, 1, 1).outcome == Outcome::Unsupported);
    Envelope diagonal;
    diagonal.max_translation = 5.0; diagonal.max_corner_motion = 5.0;
    CHECK(plan_sweep(origin, {3, 4, 0}, 1, 1, diagonal).outcome == Outcome::Accepted);
    CHECK(plan_sweep(origin, {3, 4 + 1e-12, 0}, 1, 1, diagonal).outcome == Outcome::Unsupported);
    diagonal.max_samples = 9;
    CHECK(plan_sweep(origin, {4, 0, 0}, 1, 1, diagonal).outcome == Outcome::Accepted);
    CHECK(plan_sweep(origin, {above, 0, 0}, 1, 1, diagonal).outcome == Outcome::Capacity);
    Envelope rotating;
    rotating.max_corner_motion = 1.0;
    CHECK(plan_sweep(origin, {0, 0, .2}, 3, 4, rotating).outcome == Outcome::Accepted);
    CHECK(plan_sweep(origin, {0, 0, std::nextafter(.2, 0.0)}, 3, 4, rotating).outcome == Outcome::Accepted);
    CHECK(plan_sweep(origin, {0, 0, std::nextafter(.2, 1.0)}, 3, 4, rotating).outcome == Outcome::Unsupported);
    const auto tiny = std::numeric_limits<double>::denorm_min();
    const auto subnormal = plan_sweep(origin, {tiny, tiny, 0}, 1, 1);
    CHECK(subnormal.outcome == Outcome::Accepted && subnormal.translation > 0.0 && subnormal.samples == 2);
    const auto extent = plan_sweep({-kCoordinateLimit, -kCoordinateLimit, 0},
        {kCoordinateLimit, kCoordinateLimit, 0}, 65'535, 65'535);
    CHECK(extent.outcome == Outcome::Unsupported && std::isfinite(extent.translation));
}

void observed_principal_angle_crossings_preserve_the_existing_motion_envelope() {
    // Actual selected-engine endpoints from canonical run 47614736597, cases
    // 0010, 0085 and 0157. The bridge must retain continuous angle custody;
    // these modest negative rotations cross atan2's -pi/+pi branch cut.
    struct Case { Pose before, principal; Vec com; double width, height; };
    const std::array<Case,3> cases{{
        {{55.206809997558594,97.04170989990234,-3.0567054748535156},
         {55.29816436767578,96.92686462402344,3.1089534759521484},{1.5,1.5},3,3},
        {{51.7635612487793,95.38164520263672,-3.1342203617095947},
         {51.764739990234375,95.37776184082031,3.141226291656494},{1.75,2.25},4,5},
        {{61.74802017211914,96.97482299804688,-3.1360599994659424},
         {61.75568771362305,96.95470428466797,3.130683660507202},{3,2.5},6,5},
    }};
    constexpr double turn=6.28318530717958647692;
    for(const auto& value:cases) {
        const auto dx=std::max(value.com.x,value.width-value.com.x);
        const auto dy=std::max(value.com.y,value.height-value.com.y);
        const MotionDomain domain{value.com,std::hypot(dx,dy),std::hypot(value.width,value.height),true};
        const auto envelope=motion_envelope(domain);
        CHECK(plan_sweep(value.before,value.principal,domain,envelope).outcome==Outcome::Unsupported);
        auto continuous=value.principal;continuous.angle-=turn;
        const auto sweep=plan_sweep(value.before,continuous,domain,envelope);
        CHECK(sweep.outcome==Outcome::Accepted);
        CHECK(sweep.rotation<0.12 && sweep.translation<0.15 && sweep.corner_motion<0.5);
        CHECK(sweep.samples<=2);
        // This is a coordinate-branch correction, not a changed physical pose.
        const auto principal_frame=frame(value.principal),continuous_frame=frame(continuous);
        for(const Vec corner:{Vec{0,0},Vec{value.width,0},Vec{0,value.height},Vec{value.width,value.height}}) {
            const auto a=to_world(principal_frame,corner),b=to_world(continuous_frame,corner);
            CHECK(std::hypot(a.x-b.x,a.y-b.y)<3e-14);
        }
        // Native callers still cannot erase a requested full revolution or a
        // physical translation beyond the unchanged limits by modulo folding.
        auto extra_turn=continuous;extra_turn.angle-=turn;
        CHECK(plan_sweep(value.before,extra_turn,domain,envelope).outcome==Outcome::Unsupported);
        auto remote=continuous;remote.x+=8;
        CHECK(plan_sweep(value.before,remote,domain,envelope).outcome==Outcome::Unsupported);
        auto opposite_before=value.before;opposite_before.angle=-opposite_before.angle;
        auto opposite_after=continuous;opposite_after.angle=-opposite_after.angle;
        CHECK(plan_sweep(opposite_before,opposite_after,domain,envelope).outcome==Outcome::Accepted);
    }
}

void small_fragment_motion_preserves_geometric_and_work_limits() {
    const Pose before{20,30,0};
    const auto small=motion_envelope(3,3);
    CHECK(small.max_translation==4.0 && small.max_corner_motion==8.0);
    CHECK(small.sample_spacing==0.5 && small.max_samples==32);
    // Recorded owner values and an independent real-Rapier ledge-impact
    // witness. Both exceed the old .20 ceiling while moving little material.
    for (const Pose after : {Pose{20.804,30,0.274462},Pose{20.236560643,30,0.296369716}}) {
        Envelope old;old.max_rotation=.20;
        CHECK(plan_sweep(before,after,3,3,old).outcome==Outcome::Unsupported);
        const auto sweep=plan_sweep(before,after,3,3,small);
        CHECK(sweep.outcome==Outcome::Accepted);
        CHECK(sweep.samples>=2 && sweep.samples<=17);
        CHECK(sweep.corner_motion/(sweep.samples-1)<=.5);
        // Dense independent material-corner samples between every consecutive
        // sweep sample remain within the unchanged .5-cell sampling envelope.
        for (unsigned step=0;step+1<sweep.samples;++step) {
            const auto start=frame(interpolated_pose(before,after,
                static_cast<double>(step)/(sweep.samples-1)));
            for (unsigned piece=1;piece<=40;++piece) {
                const auto current=frame(interpolated_pose(before,after,
                    (static_cast<double>(step)+piece/40.0)/(sweep.samples-1)));
                for (const Vec corner : {Vec{0,0},Vec{3,0},Vec{0,3},Vec{3,3}}) {
                    const auto a=to_world(start,corner),b=to_world(current,corner);
                    CHECK(std::hypot(a.x-b.x,a.y-b.y)<=.5+1e-12);
                }
            }
        }
    }
    CHECK(segment_rotation_limit(20)==.20);
    CHECK(motion_envelope(20,1).max_rotation==.20);
    CHECK(plan_sweep(before,{20,30,.2000001},20,1,motion_envelope(20,1)).outcome==Outcome::Unsupported);
    CHECK(plan_sweep(before,{20,30,.1},100,1,motion_envelope(100,1)).outcome==Outcome::Unsupported);
    CHECK(plan_sweep(before,{24.0000001,30,0},3,3,small).outcome==Outcome::Unsupported);
    CHECK(plan_sweep(before,{20,30,small.max_rotation+1e-6},3,3,small).outcome==Outcome::Unsupported);
    CHECK(plan_sweep(before,{20,30,6.283185307179586},1,1,motion_envelope(1,1)).outcome==Outcome::Unsupported);
    CHECK(plan_sweep(before,{20,30,std::numeric_limits<double>::infinity()},3,3,small).outcome==Outcome::Invalid);
    CHECK(segment_rotation_limit(.1)==kMaximumObservedRotation);
    CHECK(segment_rotation_limit(0)==0 && segment_rotation_limit(-1)==0);
    CHECK(segment_rotation_limit(std::numeric_limits<double>::quiet_NaN())==0);
    CHECK(segment_rotation_limit(3,.3)==0);
}

// Independent Sutherland-Hodgman polygon clipping oracle. It uses vertices and
// area, rather than the tested SAT centre/projection implementation.
double clipped_area(Frame value, int local_x, int local_y, int world_x, int world_y) {
    std::array<Vec, 16> polygon{}, output{};
    polygon[0] = to_world(value, {static_cast<double>(local_x), static_cast<double>(local_y)});
    polygon[1] = to_world(value, {local_x + 1.0, static_cast<double>(local_y)});
    polygon[2] = to_world(value, {local_x + 1.0, local_y + 1.0});
    polygon[3] = to_world(value, {static_cast<double>(local_x), local_y + 1.0});
    std::size_t count = 4;
    for (int edge = 0; edge < 4 && count != 0; ++edge) {
        const bool vertical = edge < 2;
        const bool lower = edge % 2 == 0;
        const double bound = vertical ? world_x + (lower ? 0.0 : 1.0) : world_y + (lower ? 0.0 : 1.0);
        const auto component = [vertical](Vec point) { return vertical ? point.x : point.y; };
        const auto inside = [&](Vec point) { return lower ? component(point) >= bound : component(point) <= bound; };
        std::size_t used = 0;
        Vec previous = polygon[count - 1];
        for (std::size_t i = 0; i < count; ++i) {
            const Vec current = polygon[i];
            if (inside(previous) != inside(current)) {
                const auto t = (bound - component(previous)) / (component(current) - component(previous));
                output[used++] = {previous.x + (current.x - previous.x) * t,
                    previous.y + (current.y - previous.y) * t};
            }
            if (inside(current)) output[used++] = current;
            previous = current;
        }
        polygon = output; count = used;
    }
    double twice_area = 0.0;
    for (std::size_t i = 0; i < count; ++i) {
        const auto& a = polygon[i]; const auto& b = polygon[(i + 1) % count];
        twice_area += a.x * b.y - a.y * b.x;
    }
    return std::abs(twice_area) * 0.5;
}

void sat_matches_polygon_oracle() {
    constexpr std::array<double, 8> angles{0.0, 0.17, 0.51, 0.7853981633974483,
        1.5707963267948966, 2.37, 3.141592653589793, -2.73};
    for (double angle : angles) for (int local_y = 0; local_y < 3; ++local_y)
        for (int local_x = 0; local_x < 3; ++local_x) {
            const auto value = frame({-1.213, 2.397, angle});
            const auto aabb = transformed_cell_aabb(value, static_cast<std::uint16_t>(local_x),
                static_cast<std::uint16_t>(local_y));
            const auto candidates = grid_candidates(aabb);
            CHECK(candidates.valid);
            for (int world_y = -3; world_y < 9; ++world_y) for (int world_x = -8; world_x < 6; ++world_x) {
                const auto area = clipped_area(value, local_x, local_y, world_x, world_y);
                CHECK(cell_overlap(value, static_cast<std::uint16_t>(local_x),
                    static_cast<std::uint16_t>(local_y), world_x, world_y) == (area > 1e-10));
                if (area > 1e-10)
                    CHECK(world_x >= candidates.min_x && world_x <= candidates.max_x &&
                        world_y >= candidates.min_y && world_y <= candidates.max_y);
            }
            const auto original = Vec{local_x + 0.123, local_y + 0.987};
            const auto roundtrip = to_local(value, to_world(value, original));
            CHECK(std::abs(roundtrip.x - original.x) < 1e-12);
            CHECK(std::abs(roundtrip.y - original.y) < 1e-12);
        }
    CHECK(cell_overlap(frame({0, 0, 0}), 0, 0, 0, 0));
    CHECK(!cell_overlap(frame({0, 0, 0}), 0, 0, 1, 0));
    CHECK(cell_overlap(frame({0, 0, 0}), 0, 0, 1, 0, true));
    CHECK(!cell_overlap(frame({0, 0, 0}), 0, 0, 2, 0, true));
    CHECK(!cell_overlap(frame({std::numeric_limits<double>::quiet_NaN(), 0, 0}), 0, 0, 0, 0));
}

void occupancy_has_no_fixed_geometric_margin() {
    // Axis-aligned dyadic rectangles give an independent exact interval-area
    // oracle, including positive areas far below the former 1e-9 shrinkage.
    for (const int exponent : {34, 40, 44}) {
        const double delta=std::ldexp(1.,-exponent);
        for (const double separation : {-delta,0.,delta})
            for (const int sx : {-1,1}) for (const int sy : {-1,1})
                for (const int axes : {1,2,3}) {
                    const double x=(axes&1)?sx*(1.+separation):0.;
                    const double y=(axes&2)?sy*(1.+separation):0.;
                    const auto interval=[](double origin) {
                        return std::min(1.L,static_cast<long double>(origin)+1.L)-
                            std::max(0.L,static_cast<long double>(origin));
                    };
                    const auto width=interval(x),height=interval(y);
                    const auto positive=width>0&&height>0;
                    const auto touching=width>=0&&height>=0;
                    CHECK(cell_overlap(frame({x,y,0}),0,0,0,0)==positive);
                    CHECK(cell_overlap(frame({x,y,0}),0,0,0,0,true)==touching);
                    if(positive)CHECK(width*height>0.L);
                }
    }
}

Handle pocket(Registry& registry, unsigned opening_width = 1, unsigned left_padding = 0) {
    Handle handle;
    const auto width = static_cast<std::uint16_t>(opening_width + 6 + left_padding);
    CHECK(registry.prepare({-3, -4, width, 7}, 10, handle) == Outcome::Accepted);
    auto* shard = registry.find(handle);
    for (const auto x : {2U, 3U + opening_width})
        CHECK(shard->set_cell(static_cast<std::size_t>(3 * width + x + left_padding), {Material::Wood, 0, 0, 200},
            Role::Structural, 10) == Outcome::Accepted);
    for (unsigned x = 2; x <= 3 + opening_width; ++x)
        CHECK(shard->set_cell(static_cast<std::size_t>(4 * width + x + left_padding), {Material::Wood, 0, 0, 200},
            Role::Structural, 10) == Outcome::Accepted);
    CHECK(registry.finish_preparation(handle) == Outcome::Accepted);
    CHECK(registry.reserve_physics(handle) == Outcome::Accepted);
    CHECK(registry.commit(handle) == Outcome::Accepted);
    CHECK(registry.advance(handle, Phase::CommittedInactive, Phase::TerrainInstalled) == Outcome::Accepted);
    CHECK(registry.advance(handle, Phase::TerrainInstalled, Phase::MaskApplied) == Outcome::Accepted);
    CHECK(registry.advance(handle, Phase::MaskApplied, Phase::ReadyToActivate) == Outcome::Accepted);
    const auto& geometry = shard->geometry();
    CHECK(shard->acknowledge_geometry(geometry.revision, geometry.mask_digest, geometry.shape_digest) == Outcome::Accepted);
    CHECK(registry.advance(handle, Phase::ReadyToActivate, Phase::Active) == Outcome::Accepted);
    return handle;
}

void com_sweep_is_invariant_under_empty_storage_padding() {
    Registry registry;
    const auto tight=pocket(registry),padded=pocket(registry,1,25);
    const auto* a=registry.find(tight);const auto* b=registry.find(padded);
    const auto da=motion_domain(*a),db=motion_domain(*b);
    CHECK(da.valid && db.valid && da.radius==db.radius && da.rotation_radius==db.rotation_radius);
    CHECK(db.reference.x==da.reference.x+25 && db.reference.y==da.reference.y);
    const auto pose_at=[](Vec centre,double angle,Vec reference) {
        return Pose{centre.x-std::cos(angle)*reference.x+std::sin(angle)*reference.y,
            centre.y-std::sin(angle)*reference.x-std::cos(angle)*reference.y,angle};
    };
    const Vec initial{30.137,40.137},finished{30.437,40.337};
    const auto before_a=pose_at(initial,0,da.reference),after_a=pose_at(finished,.3,da.reference);
    const auto before_b=pose_at(initial,0,db.reference),after_b=pose_at(finished,.3,db.reference);
    const auto sa=plan_sweep(before_a,after_a,da,motion_envelope(da));
    const auto sb=plan_sweep(before_b,after_b,db,motion_envelope(db));
    CHECK(sa.outcome==Outcome::Accepted && sb.outcome==Outcome::Accepted && sa.samples==sb.samples);
    CHECK(std::abs(sa.translation-std::hypot(.3,.2))<1e-12);
    CHECK(std::abs(sa.corner_motion-sb.corner_motion)<1e-12 && sa.samples<=17);
    CHECK(plan_sweep(before_b,after_b,b->bounds().width,b->bounds().height,
        motion_envelope(b->bounds().width,b->bounds().height)).outcome==Outcome::Unsupported);
    // An independent physical oracle: COM follows its line; each material
    // point rotates around it. Empty padding must not bow or lengthen that path.
    for (unsigned sample=0;sample<=100;++sample) {
        const auto t=sample/100.0,angle=.3*t;
        const auto fa=frame(interpolated_pose(before_a,after_a,t,da.reference));
        const auto fb=frame(interpolated_pose(before_b,after_b,t,db.reference));
        for (const Vec point : {Vec{1,2},Vec{6,2},Vec{1,6},Vec{6,6}}) {
            const auto dx=point.x-da.reference.x,dy=point.y-da.reference.y;
            const Vec oracle{initial.x+.3*t+std::cos(angle)*dx-std::sin(angle)*dy,
                initial.y+.2*t+std::sin(angle)*dx+std::cos(angle)*dy};
            const auto x=to_world(fa,point),y=to_world(fb,{point.x+25,point.y});
            CHECK(std::hypot(x.x-oracle.x,x.y-oracle.y)<1e-11);
            CHECK(std::hypot(y.x-oracle.x,y.y-oracle.y)<1e-11);
        }
    }
    unsigned admitted=0,refused=0;
    for (int n=0;n<64;++n) {
        const auto angle=(n-32)*.012;
        const Pose after{10.137,20.137,angle};
        const auto grain=to_world(frame(after),{3.5,3.5});
        const Vec old_local{3.5+(n%8-3.5)*.35,2.5+(n%3)*.3};
        const Pose before{grain.x-old_local.x,grain.y-old_local.y,0};
        const Pose padded_before{before.x-25,before.y,0};
        const Pose padded_after{after.x-25*std::cos(angle),after.y-25*std::sin(angle),angle};
        const auto wa=sand_pocket_witness(*a,before,after,grain,motion_envelope(da),da);
        const auto wb=sand_pocket_witness(*b,padded_before,padded_after,grain,motion_envelope(db),db);
        CHECK(wa.outcome==wb.outcome);
        if (wa.outcome!=Outcome::Accepted) {++refused;continue;}
        ++admitted;
        CHECK(wb.slot/b->bounds().width==wa.slot/a->bounds().width);
        CHECK(wb.slot%b->bounds().width==wa.slot%a->bounds().width+25);
        CHECK(wa.incarnation==wb.incarnation && wa.sweep_samples==wb.sweep_samples);
        CHECK(std::hypot(wa.aperture_world.x-wb.aperture_world.x,
            wa.aperture_world.y-wb.aperture_world.y)<1e-11);
        // The revised chord bound must still forbid a curved path through a
        // real wall; dense independent samples inspect actual structural cells.
        for (unsigned sample=0;sample<=1000;++sample) {
            const auto point=to_local(frame(interpolated_pose(before,after,sample/1000.0,da.reference)),grain);
            if (point.x<0 || point.y<0 || point.x>=a->bounds().width || point.y>=a->bounds().height) continue;
            const auto slot=static_cast<std::size_t>(std::floor(point.y))*a->bounds().width+
                static_cast<std::size_t>(std::floor(point.x));
            CHECK(!a->structural(slot));
        }
    }
    CHECK(admitted>=8 && refused>=8);
    CHECK(plan_sweep(before_a,pose_at({initial.x+4.001,initial.y},0,da.reference),da,
        motion_envelope(da)).outcome==Outcome::Unsupported);
    CHECK(plan_sweep(before_a,pose_at(initial,1.6,da.reference),da,motion_envelope(da)).outcome==Outcome::Unsupported);
    // A retained Product outside the rigid cover participates in the bound.
    const auto radius=db.radius;
    CHECK(registry.find(padded)->set_cell(1,{Material::Fire,32,0,200},Role::Product,11)==Outcome::Accepted);
    CHECK(motion_domain(*b).radius>radius && motion_domain(*b).rotation_radius>db.rotation_radius);
}

void bounded_wide_aperture_and_rotated_world_carriers() {
    Registry registry;
    const auto handle = pocket(registry, 3);
    auto* shard = registry.find(handle);
    const Pose pose{10, 20, 0};
    for (std::size_t x = 3; x <= 5; ++x) {
        const auto opening = pocket_opening(*shard, 3 * 9 + x);
        CHECK(opening.outcome == Outcome::Accepted && opening.min_x == 3 && opening.max_x == 6 && opening.row == 3);
        const auto witness = sand_pocket_witness(*shard, pose, pose, {10 + x + .5, 23.5});
        CHECK(witness.outcome == Outcome::Accepted && witness.slot == 3 * 9 + x);
        CHECK(witness.aperture_world.x == 14.5 && witness.aperture_world.y == 23.0);
    }
    // Internal local-cell boundaries are deterministic slots, not artificial
    // side walls. A point on the outer opening boundary remains inadmissible.
    CHECK(sand_pocket_witness(*shard, pose, pose, {14.0, 23.5}).outcome == Outcome::Accepted);
    CHECK(sand_pocket_witness(*shard, pose, pose, {13.0, 23.5}).outcome == Outcome::DestinationUnavailable);
    CHECK(sand_pocket_witness(*shard, {11, 20, 0}, pose, {14.5, 23.5}).outcome == Outcome::Accepted);
    const auto diagonal_top = sand_pocket_witness(*shard, {12, 21, 0}, pose, {15.5, 23.5});
    CHECK(diagonal_top.outcome == Outcome::Accepted && !diagonal_top.already_inside && diagonal_top.slot == 32);
    CHECK(sand_pocket_witness(*shard, {13, 20, 0}, pose, {14.5, 23.5}).outcome == Outcome::DestinationUnavailable);
    CHECK(sand_pocket_witness(*shard, {7, 20, 0}, pose, {14.5, 23.5}).outcome == Outcome::DestinationUnavailable);
    CHECK(sand_pocket_witness(*shard, {10, 19, 0}, pose, {14.5, 23.5}).outcome == Outcome::DestinationUnavailable);
    CHECK(sand_pocket_witness(*shard, {11.4, 21, 0}, pose, {13.2, 23.8}).outcome == Outcome::DestinationUnavailable);

    // This is the actual World raster constraint that exposed the one-cell
    // channel: an admitted carrier must have no positive-area structural
    // overlap. Check real half-integer World centres, not only synthetic local
    // points. Keep the floor at a declared clear raster height; this does not
    // promise ingress at every subcell floor placement. The independent
    // polygon oracle validates every clear carrier.
    for (double angle : {-0.10, -0.01, 0.01, 0.10}) {
        const Pose tilted{10.13, 20.13 - 4.5 * std::sin(angle), angle};
        const auto value = frame(tilted);
        unsigned clear_carriers = 0;
        for (int wy = 21; wy <= 25; ++wy) for (int wx = 11; wx <= 17; ++wx) {
            const auto witness = sand_pocket_witness(*shard, tilted, tilted, {wx + .5, wy + .5});
            if (witness.outcome != Outcome::Accepted) continue;
            bool blocked = false;
            for (std::size_t at = 0; at < shard->area(); ++at) if (shard->structural(at))
                blocked = blocked || clipped_area(value, static_cast<int>(at % 9), static_cast<int>(at / 9), wx, wy) > 1e-10;
            if (blocked) continue;
            ++clear_carriers;
            CHECK(pocket_opening(*shard, witness.slot).outcome == Outcome::Accepted);
            CHECK(witness.already_inside);
        }
        CHECK(clear_carriers != 0);
    }
    const auto broad = pocket(registry, 4);
    CHECK(pocket_opening(*registry.find(broad), 3 * 10 + 4).outcome == Outcome::DestinationUnavailable);
    CHECK(pocket_opening(*shard, shard->area()).outcome == Outcome::Invalid);
    // One missing floor segment invalidates the complete pocket, even when the
    // selected slot itself still has support.
    CHECK(shard->set_cell(4 * 9 + 3, {Material::Empty, 0, 0, 200}, Role::Empty, 11) == Outcome::Accepted);
    CHECK(pocket_opening(*shard, 3 * 9 + 5).outcome == Outcome::DestinationUnavailable);
    CHECK(shard->set_cell(4 * 9 + 3, {Material::Wood, 0, 0, 200}, Role::Structural, 11) == Outcome::Accepted);
    CHECK(shard->set_cell(1 * 9 + 3, {Material::Fire, 32, 0, 200}, Role::Product, 11) == Outcome::Accepted);
    CHECK(pocket_opening(*shard, 3 * 9 + 5).outcome == Outcome::DestinationUnavailable);
    // Mechanical relocation must still see the physical aperture while it
    // contains real products/cargo. This geometry-only result cannot authorize
    // transfer into the occupied carrier or through an occupied column.
    CHECK(shard->set_cell(3 * 9 + 4, {Material::Sand, 1234, 7, 410}, Role::Cargo, 11) == Outcome::Accepted);
    for (std::size_t x = 3; x <= 5; ++x) {
        CHECK(pocket_opening(*shard, 3 * 9 + x).outcome == Outcome::DestinationUnavailable);
        const auto geometry_only = pocket_opening(*shard, 3 * 9 + x, false);
        CHECK(geometry_only.outcome == Outcome::Accepted && geometry_only.min_x == 3 &&
            geometry_only.max_x == 6 && geometry_only.row == 3);
    }
    CHECK(pocket_opening(*shard, 3 * 9 + 2, false).outcome == Outcome::DestinationUnavailable);
    CHECK(pocket_opening(*shard, shard->area(), false).outcome == Outcome::Invalid);
    CHECK(pocket_opening(*registry.find(broad), 3 * 10 + 4, false).outcome == Outcome::DestinationUnavailable);
    CHECK(shard->set_cell(0 * 9 + 5, {Material::Wood, 0, 0, 200}, Role::Structural, 12) == Outcome::Accepted);
    CHECK(pocket_opening(*shard, 3 * 9 + 4, false).outcome == Outcome::DestinationUnavailable);
    CHECK(shard->set_cell(0 * 9 + 5, {Material::Empty, 0, 0, 200}, Role::Empty, 12) == Outcome::Accepted);
    CHECK(shard->set_cell(4 * 9 + 3, {Material::Empty, 0, 0, 200}, Role::Empty, 12) == Outcome::Accepted);
    CHECK(pocket_opening(*shard, 3 * 9 + 4, false).outcome == Outcome::DestinationUnavailable);
}

void aperture_and_motion_contract() {
    Registry registry;
    const auto handle = pocket(registry);
    auto* shard = registry.find(handle);
    const Pose pose{10, 20, 0};
    const Vec grain{13.5, 23.5};
    const auto still = sand_pocket_witness(*shard, pose, pose, grain);
    CHECK(still.outcome == Outcome::Accepted && still.already_inside);
    CHECK(still.slot == 24);
    CHECK(still.incarnation == shard->schedule(24).incarnation);
    CHECK(still.geometry_revision == shard->geometry().revision);
    CHECK(still.aperture_world.x == 13.5 && still.aperture_world.y == 23.0);
    const auto top = sand_pocket_witness(*shard, {10, 21, 0}, pose, grain);
    CHECK(top.outcome == Outcome::Accepted && !top.already_inside);
    CHECK(sand_pocket_witness(*shard, {10, 23, 0}, pose, grain).outcome == Outcome::Accepted);
    CHECK(sand_pocket_witness(*shard, {11, 20, 0}, pose, grain).outcome == Outcome::DestinationUnavailable);
    CHECK(sand_pocket_witness(*shard, {9, 20, 0}, pose, grain).outcome == Outcome::DestinationUnavailable);
    CHECK(sand_pocket_witness(*shard, {10, 19, 0}, pose, grain).outcome == Outcome::DestinationUnavailable);
    // This diagonal starts above, but crosses the side wall instead of the
    // aperture. Merely finding a grain inside the final pocket is insufficient.
    CHECK(sand_pocket_witness(*shard, {9, 21, 0}, pose, grain).outcome == Outcome::DestinationUnavailable);
    CHECK(sand_pocket_witness(*shard, pose, pose, {12.5, 23.5}).outcome == Outcome::DestinationUnavailable);
    CHECK(sand_pocket_witness(*shard, pose, pose, {13.0, 23.5}).outcome == Outcome::DestinationUnavailable);
    CHECK(sand_pocket_witness(*shard, {10, 30, 0}, pose, grain).outcome == Outcome::Unsupported);
    Envelope sparse; sparse.max_samples = 2; sparse.sample_spacing = 0.1;
    CHECK(sand_pocket_witness(*shard, {10, 21, 0}, pose, grain, sparse).outcome == Outcome::Capacity);
    CHECK(plan_sweep(pose, {10, 20, 6.283185307179586}, 7, 7).outcome == Outcome::Unsupported);
    CHECK(plan_sweep(pose, {10, 20, std::numeric_limits<double>::infinity()}, 7, 7).outcome == Outcome::Invalid);

    // The capture volume rotates with the body. Opening direction is local-up,
    // while the coordinator leaves all World transport laws world-oriented.
    for (double angle : {0.23, 0.8, 1.5707963267948966, -1.4}) {
        const Pose tilted{30, -10, angle};
        const auto current = frame(tilted);
        const auto sand = to_world(current, {3.5, 3.5});
        CHECK(sand_pocket_witness(*shard, tilted, tilted, sand).outcome == Outcome::Accepted);
        const auto old_origin = to_world(current, {0, 1});
        CHECK(sand_pocket_witness(*shard, {old_origin.x, old_origin.y, angle}, tilted, sand).outcome == Outcome::Accepted);
        const auto side_origin = to_world(current, {1, 0});
        CHECK(sand_pocket_witness(*shard, {side_origin.x, side_origin.y, angle}, tilted, sand).outcome == Outcome::DestinationUnavailable);
    }
    CHECK(shard->set_cell(10, {Material::Wood, 0, 0, 200}, Role::Structural, 11) == Outcome::Accepted);
    CHECK(sand_pocket_witness(*shard, pose, pose, grain).outcome == Outcome::Stale);
    CHECK(registry.rebuild_geometry(handle, 11) == Outcome::Accepted);
    CHECK(sand_pocket_witness(*shard, pose, pose, grain).outcome == Outcome::Stale);
    const auto& geometry = shard->geometry();
    CHECK(shard->acknowledge_geometry(geometry.revision, geometry.mask_digest, geometry.shape_digest) == Outcome::Accepted);
    CHECK(sand_pocket_witness(*shard, pose, pose, grain).outcome == Outcome::DestinationUnavailable); // Lid blocks the open column.
}

void curved_trajectory_has_no_hidden_wall_crossing() {
    Registry registry;
    const auto handle = pocket(registry);
    const auto* shard = registry.find(handle);
    std::uint32_t admitted = 0;
    // A targeted numerical cross-check of the conservative curved-segment
    // bound: every admitted trajectory is independently sampled densely.
    for (int n = 0; n < 32; ++n) {
        const double angle = (n - 16) * 0.006;
        const Pose after{10, 20, angle};
        const auto grain = to_world(frame(after), {3.5, 3.5});
        const Vec old_local{3.5 + (n % 4 - 1.5) * 0.1, 2.5 + (n % 3) * 0.3};
        const Pose before{grain.x - old_local.x, grain.y - old_local.y, 0};
        const auto witness = sand_pocket_witness(*shard, before, after, grain);
        if (witness.outcome != Outcome::Accepted) continue;
        ++admitted;
        for (int sample = 0; sample <= 1'000; ++sample) {
            const auto point = to_local(frame(interpolated_pose(before, after, sample / 1000.0)), grain);
            if (point.x < 0 || point.y < 0 || point.x >= 7 || point.y >= 7) continue;
            const auto index = static_cast<std::size_t>(std::floor(point.y)) * 7 +
                static_cast<std::size_t>(std::floor(point.x));
            CHECK(!shard->structural(index));
        }
    }
    CHECK(admitted >= 16);
}
} // namespace

// The outline is read from whole mask words; it must be the plain cell-by-cell
// one for every width, also where rows and words share no boundary.
void motion_domain_outline_matches_every_cell() {
    std::uint32_t random=24;const auto roll=[&](unsigned below) {random=random*1664525U+1013904223U;return (random>>9)%below;};
    for (const unsigned width:{1U,2U,31U,62U,63U,64U,65U,100U,127U,128U,129U,200U}) for (const unsigned height:{1U,2U,7U,20U}) for (int sample=0;sample<6;++sample) {
        Registry registry;Handle handle;
        CHECK(registry.prepare({0,0,static_cast<std::uint16_t>(width),static_cast<std::uint16_t>(height)},10,handle)==Outcome::Accepted);
        auto* shard=registry.find(handle);
        const auto x=roll(width),y=roll(height),right=x+roll(width-x),down=y+roll(height-y);
        for (auto i=x;i<=right;++i) CHECK(shard->set_cell(y*width+i,{Material::Wood,0,0,200},Role::Structural,10)==Outcome::Accepted);
        for (auto j=y;j<=down;++j) CHECK(shard->set_cell(j*width+x,{Material::Wood,0,0,200},Role::Structural,10)==Outcome::Accepted);
        CHECK(registry.finish_preparation(handle)==Outcome::Accepted && registry.reserve_physics(handle)==Outcome::Accepted && registry.commit(handle)==Outcome::Accepted);
        for (const auto next:{std::pair{Phase::CommittedInactive,Phase::TerrainInstalled},std::pair{Phase::TerrainInstalled,Phase::MaskApplied},std::pair{Phase::MaskApplied,Phase::ReadyToActivate}})
            CHECK(registry.advance(handle,next.first,next.second)==Outcome::Accepted);
        const auto& geometry=shard->geometry();
        CHECK(shard->acknowledge_geometry(geometry.revision,geometry.mask_digest,geometry.shape_digest)==Outcome::Accepted);
        CHECK(registry.advance(handle,Phase::ReadyToActivate,Phase::Active)==Outcome::Accepted);
        const auto loose=roll(height)*width+roll(width); // What burns off a piece counts, too.
        if (sample%2 && !shard->occupied(loose)) CHECK(shard->set_cell(loose,{Material::Fire,32,0,200},Role::Product,11)==Outcome::Accepted);
        unsigned min_x=width,min_y=height,max_x=0,max_y=0;
        for (unsigned at=0;at<width*height;++at) if (shard->occupied(at)) {
            min_x=std::min(min_x,at%width);max_x=std::max(max_x,at%width);min_y=std::min(min_y,at/width);max_y=std::max(max_y,at/width);
        }
        const double low_x=min_x ? min_x-1 : 0,low_y=min_y ? min_y-1 : 0,high_x=std::min(width,max_x+2),high_y=std::min(height,max_y+2);
        const auto domain=motion_domain(*shard);const auto& mass=shard->geometry().mass;
        CHECK(domain.valid && domain.reference.x==mass.com_x && domain.reference.y==mass.com_y);
        CHECK(domain.rotation_radius==magnitude(high_x-low_x,high_y-low_y));
        CHECK(domain.radius==magnitude(std::max(std::abs(low_x-mass.com_x),std::abs(high_x-mass.com_x)),std::max(std::abs(low_y-mass.com_y),std::abs(high_y-mass.com_y))));
    }
}

int main() {
    motion_domain_outline_matches_every_cell();
    portable_magnitude_matches_independent_reference();
    portable_magnitude_preserves_admitted_envelope_boundaries();
    observed_principal_angle_crossings_preserve_the_existing_motion_envelope();
    small_fragment_motion_preserves_geometric_and_work_limits();
    com_sweep_is_invariant_under_empty_storage_padding();
    sat_matches_polygon_oracle();
    occupancy_has_no_fixed_geometric_margin();
    aperture_and_motion_contract();
    bounded_wide_aperture_and_rotated_world_carriers();
    curved_trajectory_has_no_hidden_wall_crossing();
    std::printf("ObjectShard contact: %llu checks, %llu failures\n",
        static_cast<unsigned long long>(checks), static_cast<unsigned long long>(failures));
    return failures == 0 ? 0 : 1;
}
