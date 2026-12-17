#include "cybersand/object_shard_native_contact.hpp"
#include "../../tools/objectshard_m5/native_debris/owner_contact.hpp"
#include <cstdio>
#include <vector>
#include <cmath>
#include <limits>

using namespace cybersand::object_shard;
namespace {
int checks=0,failures=0;
void check(bool value,const char* name) {++checks;if(!value){++failures;std::fprintf(stderr,"FAIL %s\n",name);}}

// Independent long-double vertex projection. Production uses a binary64
// centre/radius SAT and its geometric advancement bound.
long double projected_gap(contact::Pose before,contact::Pose after,contact::Vec com,
        Rect rect,contact::Vec native,long double t) {
    const auto first_angle=static_cast<long double>(before.angle),last_angle=static_cast<long double>(after.angle);
    const auto first_x=before.x+std::cos(first_angle)*com.x-std::sin(first_angle)*com.y;
    const auto first_y=before.y+std::sin(first_angle)*com.x+std::cos(first_angle)*com.y;
    const auto last_x=after.x+std::cos(last_angle)*com.x-std::sin(last_angle)*com.y;
    const auto last_y=after.y+std::sin(last_angle)*com.x+std::cos(last_angle)*com.y;
    const auto angle=first_angle+(last_angle-first_angle)*t,c=std::cos(angle),s=std::sin(angle);
    struct Point {long double x,y;};std::array<Point,4> rigid{},carrier{};
    for(unsigned i=0;i<4;++i) {
        const auto x=static_cast<long double>(rect.x+(i&1?rect.width:0))-com.x;
        const auto y=static_cast<long double>(rect.y+(i&2?rect.height:0))-com.y;
        rigid[i]={first_x+(last_x-first_x)*t+c*x-s*y,first_y+(last_y-first_y)*t+s*x+c*y};
        carrier[i]={static_cast<long double>(native.x)+(i&1?.5L:-.5L),
                    static_cast<long double>(native.y)+(i&2?.5L:-.5L)};
    }
    long double gap=-std::numeric_limits<long double>::infinity();
    for(const auto axis:std::array<Point,4>{{{1,0},{0,1},{c,s},{-s,c}}}) {
        long double low_a=std::numeric_limits<long double>::infinity(),high_a=-low_a,low_b=low_a,high_b=high_a;
        for(unsigned i=0;i<4;++i) {
            const auto a=rigid[i].x*axis.x+rigid[i].y*axis.y;
            const auto b=carrier[i].x*axis.x+carrier[i].y*axis.y;
            low_a=std::min(low_a,a);high_a=std::max(high_a,a);
            low_b=std::min(low_b,b);high_b=std::max(high_b,b);
        }
        gap=std::max(gap,std::max(low_a-high_b,low_b-high_a));
    }
    return gap;
}

void owner_tower_physical_hit_precedes_raster_last_clear_cell() {
    // Foundation521cf16: tower2 compact + tower6 native; first failed interval
    //83, native serial37. The previous raster placement was183,172 although
    //exact physical contact occurred at centre y172.360 before that cell.
    const contact::Pose body{175.48583984375,170.6243133544922,.16129623353481293};
    const std::array<Rect,1> shapes{{{1,1,7,7}}};
    const contact::Vec com{4.5,4.5},start{183.5,171.5};
    std::uint32_t budget=65536;
    const auto hit=native_contact::sweep(body,{body.x,body.y-2,body.angle},com,shapes,start,budget);
    check(hit.valid&&hit.hit&&hit.fraction>.42&&hit.fraction<.44,"owner tower recorded first physical contact");
    check(projected_gap(body,body,com,shapes[0],{183.5,172.5},0)<0,"independent vertices reproduce penetrated raster destination");
    using m5_debris::Pos;
    const auto retained=m5_debris::world_v2::clear_owner_prefix({183,171},{183,172},[&](Pos candidate) {
        const auto path=native_contact::sweep(body,{body.x-(candidate.x-183),body.y-(candidate.y-171),body.angle},
            com,shapes,start,budget);
        return path.valid&&!path.hit;
    });
    check(retained&&*retained==Pos{183,171},"physical prefix keeps the exact last nonpenetrating carrier");
    check(projected_gap(body,body,com,shapes[0],{183.5,171.5},0)>0,"independent vertices certify retained placement");
    check(!m5_debris::world_v2::clear_owner_prefix({0,0},{100,0},[](Pos){return true;}),"prefix work cannot exceed native displacement capacity");
}

void rotating_translating_contact_advances_without_a_distance_epsilon() {
    // Exact actual binary32 endpoints, pinned beb6 translating fixture:
    // tick4 / interval4 / segment2 / physicsstep7. The old isotropic speed
    // bound exhausted128 iterations at positive gap2.58e-14 before true contact.
    const contact::Pose original_before{float(21.6943397521973),float(43.1210174560547),float(-.225078627467155)};
    const contact::Pose original_after{float(21.7657070159912),float(43.5424385070801),float(-.281353831291199)};
    const contact::Vec com{2.5,2.5};const std::array<Rect,1> rectangles{{{1,1,3,3}}};
    for(const double offset:{-900000.,-100.,0.,100.,900000.}) for(const int reflection:{1,-1}) {
        const auto transform=[&](contact::Pose source) {
            const auto centre=contact::to_world(contact::frame(source),com);
            const double angle=reflection*source.angle;
            return contact::Pose{reflection*centre.x+offset-std::cos(angle)*com.x+std::sin(angle)*com.y,
                centre.y+offset-std::sin(angle)*com.x-std::cos(angle)*com.y,angle};
        };
        const auto before=reflection==1&&offset==0?original_before:transform(original_before);
        const auto after=reflection==1&&offset==0?original_after:transform(original_after);
        const contact::Vec native{reflection*26.5+offset,43.5+offset};
        std::uint32_t budget=10000;
        const auto result=native_contact::sweep(before,after,com,rectangles,native,budget);
        check(result.valid&&result.hit&&!result.exhausted&&result.probes<128,"rotating closing contact completes within unchanged advancement capacity");
        check(result.fraction>0.011&&result.fraction<0.013&&result.fraction_lower<=result.fraction,
            "rotating contact is the original early frontier");
        const auto gap=projected_gap(before,after,com,rectangles[0],native,result.fraction);
        const long double coordinate_scale=std::abs(before.x)+std::abs(before.y)+std::abs(after.x)+
            std::abs(after.y)+std::abs(native.x)+std::abs(native.y)+16;
        const long double roundoff=128*std::numeric_limits<double>::epsilon()*coordinate_scale;
        check(std::abs(gap)<=roundoff,"independent vertex contact agrees within arithmetic forward error");
        for(unsigned sample=0;sample<64;++sample)
            check(projected_gap(before,after,com,rectangles[0],native,result.fraction*sample/64.L)>0,
                "independent preceding path remains separated");
        check(projected_gap(before,after,com,rectangles[0],native,1)<0,"actual endpoint has positive-area overlap");
        const auto missed=native_contact::sweep(before,after,com,rectangles,{native.x+reflection*2.,native.y},budget);
        check(missed.valid&&!missed.hit,"a separated rotating carrier remains a miss");
    }
}

void fixed_angle_relative_sweeps_use_linear_intervals() {
    // Actual G reverse-owner continuation endpoints, both admission orders and
    // 4/16 subdivisions. The two upper owners exhausted128 isotropic advances;
    // the lower owners are genuine misses for dx1 and later hits for dx2.
    const std::array<contact::Pose,4> fixtures{{
        {48.99483108520508,37.70341491699219,.22254906594753265},
        {50.48414993286133,40.13296127319336,-.6903485655784607},
        {49.0427360534668,37.6755256652832,.24999871850013733},
        {50.52566909790039,40.980979919433594,-1.0750945806503296}}};
    const std::array<Rect,1> square{{{1,1,1,1}}};const contact::Vec com{1.5,1.5},native{49.5,40.5};
    for(const auto pose:fixtures) {
        std::uint32_t budget=10000;
        const auto still=native_contact::sweep(pose,pose,com,square,native,budget);
        check(still.valid&&!still.hit&&still.probes==1,"unchanged separated fixed-angle poses remain misses");
    }
    for(std::size_t index=0;index<fixtures.size();++index) for(const double travel:{1.,2.}) {
        const auto before=fixtures[index];auto after=before;after.x-=travel;
        std::uint32_t budget=10000;
        const auto result=native_contact::sweep(before,after,com,square,native,budget);
        const bool expected_hit=index%2==0||travel==2;
        check(result.valid&&!result.exhausted&&result.hit==expected_hit,"actual fixed-angle sweep distinguishes early, later and missing owners");
        check(result.probes<=27,"fixed-angle sweep has bounded slab and bracket work");
        if(expected_hit) {
            check(result.fraction>=result.fraction_lower&&result.fraction-result.fraction_lower<=std::ldexp(1.,-24),
                "fixed-angle first-contact bracket retains the existing refinement precision");
            const long double scale=std::abs(before.x)+std::abs(before.y)+std::abs(after.x)+std::abs(after.y)+
                std::abs(native.x)+std::abs(native.y)+16;
            const auto error=128*std::numeric_limits<double>::epsilon()*scale;
            check(projected_gap(before,after,com,square[0],native,result.fraction_lower)>=-error&&
                projected_gap(before,after,com,square[0],native,result.fraction)<=error,
                "independent vertex oracle brackets the fixed-angle first contact");
            for(unsigned sample=0;sample<64;++sample)
                check(projected_gap(before,after,com,square[0],native,result.fraction_lower*sample/64.L)>0,
                    "fixed-angle path before the bracket is independently separated");
        }else for(unsigned sample=0;sample<=64;++sample)
            check(projected_gap(before,after,com,square[0],native,sample/64.L)>0,
                "fixed-angle miss is separated across the whole interval");
    }
    std::uint32_t budget=10000;
    const std::array<Rect,1> unit{{{0,0,1,1}}};
    const auto crossing=native_contact::sweep({0,0,.3},{5,0,.3},{.5,.5},unit,{3,.5},budget);
    check(crossing.valid&&crossing.hit&&crossing.fraction>0&&crossing.fraction<1,
        "fixed rotated rectangle detects a complete pass-through");
    check(native_contact::separation(contact::frame({0,0,.3}),unit[0],{3,.5}).gap>0&&
        native_contact::separation(contact::frame({5,0,.3}),unit[0],{3,.5}).gap>0,
        "fixed-angle pass-through has two genuinely clear endpoints");
    const auto tangent=native_contact::sweep({0,0,0},{3,0,0},{.5,.5},unit,{2.5,1.5},budget);
    check(tangent.valid&&!tangent.hit,"future sliding tangency does not manufacture a normal impulse");
    const std::array<Rect,2> disconnected{{{0,0,1,1},{0,1,1,1}}};
    const auto later=native_contact::sweep({0,0,0},{3,0,0},{.5,1},disconnected,{2.5,1.5},budget);
    check(later.valid&&later.hit&&later.shape_index==1,"a tangent-only rectangle cannot hide another rectangle's real contact");
    const auto graze=native_contact::sweep({0,0,0},{4,4,0},{.5,.5},unit,{2.5,.5},budget);
    check(graze.valid&&!graze.hit,"isolated future corner graze has no penetrating continuation");
    const auto endpoint=native_contact::sweep({0,0,0},{1,0,0},{.5,.5},unit,{2.5,.5},budget);
    check(endpoint.valid&&endpoint.hit&&endpoint.fraction==1,"final-endpoint first contact retains its actual frontier");
}

void same_owner_raster_corner_has_one_physical_contact() {
    // Actual retained-recut s4/w1 frontier17: two cells of raster owner4082
    // meet the snapped diagonal at equal lattice time, but the installed
    // rotated one-cell body has one unique later physical contact. The compact
    // body and remaining full source are independently separated throughout.
    struct Fixture {contact::Pose pose;contact::Vec com;Rect rect;bool hit;};
    const std::array<Fixture,3> owners{{
        {{21.,39.,0.},{2.5,2.5},{1,1,3,3},false},
        {{48.496177673339844,39.18867492675781,.04930751770734787},{3.5,3.5},{3,3,1,1},true},
        {{50.97478485107422,39.530860900878906,-.20809321105480194},{2.5,2.5},{1,1,3,3},false}}};
    const contact::Vec native{50.5,42.5};unsigned hits=0;
    native_contact::SweptContact selected{};
    for(const auto& owner:owners) {
        auto after=owner.pose;after.x-=1;after.y-=1;
        const std::array<Rect,1> rectangles{{owner.rect}};std::uint32_t budget=65536;
        const auto result=native_contact::sweep(owner.pose,after,owner.com,rectangles,native,budget);
        check(result.valid&&!result.initial_penetration&&result.hit==owner.hit,
            "same-owner raster corner is resolved against each actual physical owner");
        if(result.hit){++hits;selected=result;}
        const auto preceding=result.hit?result.fraction_lower:1.;
        for(unsigned sample=0;sample<64;++sample)
            check(projected_gap(owner.pose,after,owner.com,owner.rect,native,preceding*sample/64.L)>0,
                "independent vertex sweep certifies the actual separated owner paths");
    }
    check(hits==1&&selected.fraction_lower>0&&selected.fraction<1,
        "a raster corner cannot replace unique authenticated physical contact");
    // A genuinely coincident second physical owner has the same bracket and
    // therefore still fails the unchanged strict unique-owner predicate.
    const auto& target=owners[1];auto after=target.pose;after.x-=1;after.y-=1;
    const std::array<Rect,1> rectangle{{target.rect}};std::uint32_t budget=65536;
    const auto duplicate=native_contact::sweep(target.pose,after,target.com,rectangle,native,budget);
    check(duplicate.valid&&duplicate.hit&&!(selected.fraction<duplicate.fraction_lower)&&
        !(duplicate.fraction<selected.fraction_lower),"actual simultaneous physical owners remain ambiguous");
}
void owner_tower_contact_rounding_uses_an_admissible_neighbor() {
    // Actual authored mixed tower after the physical-prefix correction:
    // native tick83, selected Rapier step331, compact0 versus native183,166.
    // Retain the failed nearest result; the energy certificate must not change.
    const contact::Pose first{183.40835571289062,156.2842559814453,.44592878222465515};
    const contact::Pose last{183.40780639648438,156.90164184570312,.4451577961444855};
    const std::array<Rect,1> rectangles{{{1,1,7,7}}};
    const MassProperties mass{49,4.5,4.5,400.1666564941406};
    const contact::Vec center{183.5,166.5},local{4.5,4.5};
    const auto com=contact::to_world(contact::frame(last),local);
    std::uint32_t budget=65536;
    const auto hit=native_contact::sweep(first,last,local,rectangles,center,budget);
    check(hit.valid&&hit.hit&&hit.fraction>.92&&hit.fraction<.93,"tower next interval has authenticated oblique compact contact");
    const native_contact::Velocity body{.9821975827217102,147.9615020751953,-.18428190052509308};
    const std::array<int,7> qx{{-162,-20,-7,0,0,0,66}};
    std::array<contact::Vec,7> before{};
    for(std::size_t i=0;i<before.size();++i)before[i]={qx[i]*(60.0/256.0),8247.0/64.0};
    const auto response=native_contact::chain_response_axes(mass,body,com,center,hit.normal,{0,1},before);
    check(response.valid&&response.active_constraints==7&&response.energy_after<response.energy_before,
        "tower analytic unilateral response dissipates energy");
    const auto quantized=native_contact::quantize_chain_response(mass,body,com,center,hit.normal,{0,1},before,
        std::span(response.native_velocities.data(),before.size()));
    check(!quantized.nearest_energy.admissible&&
        quantized.nearest_energy.unrounded_after>quantized.nearest_energy.before+.5,
        "tower nearest lattice impulse still fails the original energy certificate");
    check(quantized.outcome==native_contact::QuantizationOutcome::Accepted&&
        quantized.selected_candidate==2&&quantized.candidates==5,
        "tower finite containing-cell alternatives choose admissible floor-x ceil-y");
    check(quantized.energy.admissible&&quantized.energy.unrounded_after<quantized.energy.before&&
        quantized.energy.after<=quantized.energy.before+quantized.energy.backend_rounding_bound+
            quantized.energy.numerical_bound,"tower admitted actual rounded contact retains the unchanged energy bound");
    double ix=0,iy=0;
    for(std::size_t i=0;i<before.size();++i) {
        const auto v=quantized.velocities[i];const auto encoded=quantized.encoded[i];
        ix+=v.x-before[i].x;iy+=v.y-before[i].y;
        check(v.y==8261.0/64.0&&v.x==encoded.x*(60.0/256.0)&&
            v.y==(15*encoded.y+encoded.residual)*(1.0/64.0),"tower chain keeps one actual representable axial velocity");
        check(v.x>=std::floor(response.native_velocities[i].x*(256.0/60.0))*(60.0/256.0)&&
            v.x<=std::ceil(response.native_velocities[i].x*(256.0/60.0))*(60.0/256.0)&&
            v.y>=std::floor(response.native_velocities[i].y*64.0)*(1.0/64.0)&&
            v.y<=std::ceil(response.native_velocities[i].y*64.0)*(1.0/64.0),
            "admissible native velocity stays within its original adjacent lattice cell");
    }
    const double unit=std::numeric_limits<double>::epsilon();
    check(std::abs(mass.mass*(quantized.unrounded.x-body.x)+ix)<=8*unit*(mass.mass*std::abs(body.x)+std::abs(ix))&&
        std::abs(mass.mass*(quantized.unrounded.y-body.y)+iy)<=8*unit*(mass.mass*std::abs(body.y)+std::abs(iy)),
        "admissible quantization exchanges its exact native linear impulse reciprocally");
    const double torque=(center.x-com.x)*iy-(center.y-com.y)*ix;
    check(std::abs(mass.inertia*(quantized.unrounded.angular-body.angular)+torque)<=
        8*unit*(mass.inertia*std::abs(body.angular)+std::abs(torque)),
        "admissible quantization exchanges native angular impulse at the contact center");

    const std::array<contact::Vec,1> zero{{{0,0}}},desired{{{5,0}}};
    const auto ordinary=native_contact::quantize_chain_response({1,0,0,1},{10,0,0},{0,0},{0,0},
        {1,0},{1,0},zero,desired);
    check(ordinary.outcome==native_contact::QuantizationOutcome::Accepted&&ordinary.selected_candidate==0&&
        ordinary.candidates==1,"already admissible nearest response remains unchanged");
    const std::array<contact::Vec,1> invented{{{.1,.1}}};
    const auto injection=native_contact::quantize_chain_response({1,0,0,1},{0,0,0},{0,0},{0,0},
        {1,0},{1,0},zero,invented);
    check(injection.outcome==native_contact::QuantizationOutcome::Energy&&injection.candidates==5,
        "all energy-adding adjacent velocities still refuse without an energy floor");
    const std::array<contact::Vec,2> pair{{{0,0},{0,0}}},tensile{{{0,0},{0,-.5}}};
    const auto tension=native_contact::quantize_chain_response({1,0,0,1},{0,0,0},{0,0},{0,0},
        {0,1},{0,1},pair,tensile);
    check(tension.outcome==native_contact::QuantizationOutcome::ChainTension,
        "neighbour rounding never admits a tensile chain");
    const std::array<contact::Vec,1> outside{{{481,0}}};
    const auto capacity=native_contact::quantize_chain_response({1,0,0,1},{1000,0,0},{0,0},{0,0},
        {1,0},{1,0},zero,outside);
    check(capacity.outcome==native_contact::QuantizationOutcome::Capacity&&capacity.candidates==0,
        "adjacent search retains the original persistent speed capacity");
}

// OBJECTSHARD-SPLIT-ROUNDING-001: momentum-exact split fallback.
struct SplitCase {
    MassProperties mass{};native_contact::Velocity body{};contact::Vec com{},center{},normal{},axis{};
    std::vector<contact::Vec> v;
};
struct SplitRun {
    native_contact::ChainAxesResponse response{};
    native_contact::QuantizedChainResponse incumbent{},fallback{};
};
SplitRun split_run(const SplitCase& c) {
    SplitRun r;
    r.response=native_contact::chain_response_axes(c.mass,c.body,c.com,c.center,c.normal,c.axis,c.v);
    if(!r.response.valid)return r;
    const auto desired=std::span<const contact::Vec>(r.response.native_velocities.data(),c.v.size());
    r.incumbent=native_contact::quantize_chain_response(c.mass,c.body,c.com,c.center,c.normal,c.axis,c.v,desired);
    r.fallback=native_contact::quantize_chain_response(c.mass,c.body,c.com,c.center,c.normal,c.axis,c.v,desired,false,
        std::span<const double>(r.response.impulses.data(),c.v.size()));
    return r;
}
bool same_quantization(const native_contact::QuantizedChainResponse& a,const native_contact::QuantizedChainResponse& b,std::size_t n) {
    if(a.outcome!=b.outcome||a.selected_candidate!=b.selected_candidate||a.candidates!=b.candidates)return false;
    for(std::size_t i=0;i<n;++i)
        if(a.encoded[i].x!=b.encoded[i].x||a.encoded[i].y!=b.encoded[i].y||a.encoded[i].residual!=b.encoded[i].residual)return false;
    return a.rigid.x==b.rigid.x&&a.rigid.y==b.rigid.y&&a.rigid.angular==b.rigid.angular;
}
// Exact axial momentum: internal blocks keep their quanta; the body's block
// exchanges exactly what the body receives (its reciprocal is computed from
// the same impulse). Check the integer bookkeeping along the chain axis.
int split_violation(const SplitCase& c,const SplitRun& r) {
    const auto& q=r.fallback;const bool x_axis=c.axis.x!=0;const double scale=x_axis?256.0/60.0:64.0;
    long long before_sum=0,after_sum=0;
    for(std::size_t i=0;i<c.v.size();++i){
        before_sum+=std::llround((x_axis?c.v[i].x:c.v[i].y)*scale);
        after_sum+=x_axis?q.encoded[i].x:15LL*q.encoded[i].y+q.encoded[i].residual;
        // Perpendicular components are untouched, except the first carrier's
        // when the body pushes along its oblique normal (nearest lattice value).
        const double perpendicular=x_axis?q.velocities[i].y-c.v[i].y:q.velocities[i].x-c.v[i].x;
        const double desired_perpendicular=x_axis?r.response.native_velocities[i].y:r.response.native_velocities[i].x;
        const double encoded_perpendicular=x_axis?q.velocities[i].y:q.velocities[i].x;
        if(i==0&&r.response.impulses[0]>0){
            if(std::abs((encoded_perpendicular-desired_perpendicular)*(x_axis?64.0:256.0/60.0))>.5)return 1;
        }else if(perpendicular!=0)return 2;
    }
    if(r.response.impulses[0]==0&&before_sum!=after_sum)return 3;
    // Neighbours never close in the chain direction within a block.
    const double sign=c.axis.x+c.axis.y;
    for(std::size_t i=1;i<c.v.size();++i)
        if(r.response.impulses[i]>0){
            const double rear=(x_axis?q.velocities[i-1].x:q.velocities[i-1].y)*sign;
            const double front=(x_axis?q.velocities[i].x:q.velocities[i].y)*sign;
            if(front<rear)return 4;
        }
    return q.energy.admissible&&q.selected_candidate==6?0:5;
}
bool split_invariants(const SplitCase& c,const SplitRun& r){return split_violation(c,r)==0;}
void split_rounding_fallback_contract() {
    // W1: Loaded Levers, two segments, native tick 203. A 56-unit body touches
    // the rear of an eight-carrier -x chain without pushing (impulse 0); the
    // rear carrier (-28 q) catches six at -22 q; the front one separates.
    SplitCase w;
    w.mass={56,12.5,5,527.33331298828125};w.body={-1.9088273048400879,0.54378104209899902,-0.24819536507129669};
    w.com={254.95513312994245,150.04250076593175};w.center={251.5,153.5};
    w.normal={-0.9795691253830171,0.20110775369525369};w.axis={-1,0};
    const int qx[8]{-28,-22,-22,-22,-22,-22,-22,-26};const int y15[8]{176,651,784,979,702,900,1229,1229};
    for(int i=0;i<8;++i)w.v.push_back({qx[i]*(60.0/256.0),y15[i]/64.0});
    const auto lever=split_run(w);
    check(lever.response.valid&&lever.response.impulses[0]==0,"W1 continuous chain: body not pushing");
    check(lever.incumbent.outcome==native_contact::QuantizationOutcome::Energy&&lever.incumbent.candidates==5,
        "W1 incumbent candidates refuse with Energy (contact_quantization_adds_energy)");
    const auto& f=lever.fallback;
    check(f.outcome==native_contact::QuantizationOutcome::Accepted&&f.selected_candidate==6&&f.candidates==6&&
        f.encoded[0].x==-22&&f.encoded[1].x==-23&&f.encoded[6].x==-23&&f.encoded[7].x==-26,
        "W1 split fallback: -22, -23 x6, -26");
    check(f.impulse.x==0&&f.impulse.y==0&&f.torque==0&&f.rigid.x==static_cast<float>(w.body.x)&&
        f.rigid.y==static_cast<float>(w.body.y),"W1 internal merge leaves the body exactly unchanged");
    check(f.energy.admissible&&f.energy.after<f.energy.before&&split_invariants(w,lever),"W1 dissipative and momentum exact");
    // W2: fallback absent without impulses (all incumbent callers unchanged).
    const auto desired=std::span<const contact::Vec>(lever.response.native_velocities.data(),8);
    const auto legacy=native_contact::quantize_chain_response(w.mass,w.body,w.com,w.center,w.normal,w.axis,w.v,desired,true);
    check(legacy.outcome==native_contact::QuantizationOutcome::Energy,"W2 no impulses: jam split alone still refuses");
    // W3: malformed impulses (negative, NaN, wrong length) never engage it.
    std::array<double,8> bad{};bad.fill(1.0);bad[3]=-1;
    check(native_contact::quantize_chain_response(w.mass,w.body,w.com,w.center,w.normal,w.axis,w.v,desired,false,bad).outcome!=
        native_contact::QuantizationOutcome::Accepted,"W3 negative impulse refuses fallback");
    bad[3]=std::numeric_limits<double>::quiet_NaN();
    check(native_contact::quantize_chain_response(w.mass,w.body,w.com,w.center,w.normal,w.axis,w.v,desired,false,bad).outcome!=
        native_contact::QuantizationOutcome::Accepted,"W3 NaN impulse refuses fallback");
    check(native_contact::quantize_chain_response(w.mass,w.body,w.com,w.center,w.normal,w.axis,w.v,desired,false,
        std::span<const double>(lever.response.impulses.data(),7)).outcome!=native_contact::QuantizationOutcome::Accepted,
        "W3 wrong-length impulses refuse fallback");
    // W4: an impulse claiming all members are one block must still pass the
    // unchanged energy gate; forging membership cannot invent energy.
    std::array<double,8> all{};all.fill(1.0);all[0]=0;
    const auto forged=native_contact::quantize_chain_response(w.mass,w.body,w.com,w.center,w.normal,w.axis,w.v,desired,false,all);
    check(forged.outcome!=native_contact::QuantizationOutcome::Accepted||forged.energy.admissible,"W4 forged block keeps energy gate");
    // W5: capacity refusals are untouched.
    const std::array<contact::Vec,1> zero{{{0,0}}},outside{{{481,0}}};const std::array<double,1> one{{0}};
    check(native_contact::quantize_chain_response({1,0,0,1},{1000,0,0},{0,0},{0,0},{1,0},{1,0},zero,outside,false,one).outcome==
        native_contact::QuantizationOutcome::Capacity,"W5 capacity refusal unchanged");
    // W6: no valid lattice response still refuses explicitly. An invented
    // perpendicular velocity has no momentum-exact, non-energy-adding form.
    const std::array<contact::Vec,1> invented{{{.1,.1}}};const std::array<double,1> none{{0}};
    const auto injection=native_contact::quantize_chain_response({1,0,0,1},{0,0,0},{0,0},{0,0},{1,0},{1,0},zero,invented,false,none);
    check(injection.outcome==native_contact::QuantizationOutcome::Energy,"W6 energy-adding target still refuses with Energy");
    // Deterministic fuzz: moving/spinning bodies, n 1-64, every axis.
    std::uint64_t state=20261217;
    const auto next=[&]{state^=state<<13;state^=state>>7;state^=state<<17;return state;};
    const auto unit=[&]{return static_cast<double>(next()>>11)*(2.0/9007199254740992.0)-1.0;};
    long cases=0,incumbent=0,rescued=0,changed=0,violations=0,refused=0;
    for(int k=0;k<100000;++k) {
        SplitCase c;const int pick=static_cast<int>(next()%4);
        c.axis=pick==0?contact::Vec{1,0}:pick==1?contact::Vec{-1,0}:pick==2?contact::Vec{0,1}:contact::Vec{0,-1};
        const double angle=std::atan2(c.axis.y,c.axis.x)+1.2*unit();c.normal={std::cos(angle),std::sin(angle)};
        c.mass={4+396*std::abs(unit()),0,0,0};c.mass.inertia=c.mass.mass*(4+60*std::abs(unit()));
        c.com={100+10*unit(),100+10*unit()};c.center={100+8*unit(),100+8*unit()};
        c.body={6*unit(),6*unit(),.6*unit()};
        const int n=1+static_cast<int>(next()%(k%10==0?64:24));
        const int dx=static_cast<int>(48*unit()),dy=static_cast<int>(1200*unit());
        for(int i=0;i<n;++i)c.v.push_back({(dx+static_cast<int>(6*unit()))*(60.0/256.0),(dy+static_cast<int>(90*unit()))/64.0});
        const auto r=split_run(c);if(!r.response.valid)continue;++cases;
        const bool before_ok=r.incumbent.outcome==native_contact::QuantizationOutcome::Accepted;
        incumbent+=before_ok;
        if(before_ok){changed+=!same_quantization(r.incumbent,r.fallback,c.v.size());continue;}
        if(r.fallback.outcome==native_contact::QuantizationOutcome::Accepted){
            ++rescued;const int why=split_violation(c,r);
            if(why){++violations;if(violations<=3)std::printf("{\"split_violation\":%d,\"n\":%zu,\"lambda0\":%.6g}\n",why,c.v.size(),r.response.impulses[0]);}
        }
        else ++refused;
    }
    check(changed==0,"fuzz: every incumbent acceptance is byte-identical with the fallback available");
    check(violations==0,"fuzz: every fallback acceptance is momentum exact, separating and energy admissible");
    check(rescued>0,"fuzz: fallback rescues incumbent refusals");
    std::printf("{\"split_rounding_fuzz\":{\"cases\":%ld,\"incumbent_accepted\":%ld,\"fallback_rescued\":%ld,"
        "\"still_refused\":%ld,\"changed_acceptances\":%ld,\"violations\":%ld}}\n",cases,incumbent,rescued,refused,changed,violations);
}
}
int main() {
    // Tower compact slot 1. Four segments at tick 1182, two at tick 922.
    const auto graze_case=[](contact::Pose a,contact::Pose b,contact::Vec center) {
        const contact::Vec com{4.5,4.5};
        const std::array<Rect,1> shapes{{{1,1,7,7}}};
        const auto run=[&](unsigned limit,std::uint32_t allowance) {
            auto budget=allowance;
            auto hit=native_contact::sweep(a,b,com,shapes,center,budget,0.,limit);
            check(allowance-budget==hit.probes,"every grazing probe is charged");
            return hit;
        };
        const auto old=run(128,2048);
        check(!old.valid&&old.exhausted&&old.last_gap>0,"old cap stops while separated");
        const auto limit=native_contact::strict_iterations(a.angle,b.angle);
        const auto exact=run(limit,2048),control=run(1024,2048);
        check(exact.valid&&exact.hit&&!exact.exhausted&&!exact.touch_admissions,
            "rotating graze reaches actual contact without a skin");
        check(control.valid&&control.hit&&control.fraction==exact.fraction&&
            control.fraction_lower==exact.fraction_lower&&control.probes==exact.probes,
            "identical first contact to higher cap");
        const auto short_run=run(limit,128);
        check(!short_run.valid&&short_run.exhausted,"shared cap still refuses");
    };
    graze_case({181.36912536621094,181.00074768066406,-7.2203212766908109e-05},
        {181.35256958007812,181.00151062011719,-0.00070308602880686522},{183.5,181.5});
    graze_case({174.46235656738281,173.84857177734375,0.020253246650099754},
        {174.35787963867188,173.96360778808594,0.0046057482250034809},{182.5,174.5});
    using native_contact::sweep;
    const std::array<Rect,1> square{{{0,0,1,1}}};
    std::uint32_t budget=10000;
    auto collision=sweep({0,0,0},{2,0,0},{.5,.5},square,{2.5,.5},budget);
    check(collision.valid&&collision.hit&&collision.fraction==.5&&collision.normal.x==1&&collision.normal.y==0,"exact translational first contact");
    check(collision.shape_index==0&&collision.fraction_lower>.4999999&&collision.fraction_lower<=collision.fraction,
        "linear contact has a bounded narrow first-contact bracket");
    auto crossing=sweep({0,0,0},{4,0,0},{.5,.5},square,{2.5,.5},budget);
    check(crossing.valid&&crossing.hit&&crossing.fraction==.25&&
        native_contact::separation(contact::frame({4,0,0}),square[0],{2.5,.5}).gap>0,
        "complete pass-through is detected despite clear endpoint");
    auto clear=sweep({0,0,0},{0,2,0},{.5,.5},square,{2.5,.5},budget);
    check(clear.valid&&!clear.hit,"separated perpendicular path");
    auto penetrating=sweep({0,0,0},{1,0,0},{.5,.5},square,{.75,.5},budget);
    check(!penetrating.valid&&penetrating.initial_penetration,"preexisting penetration refuses");
    auto touching=sweep({0,0,0},{1,0,0},{.5,.5},square,{1.5,.5},budget);
    check(touching.valid&&touching.hit&&touching.fraction==0,"touching frontier kept without epsilon");
    const std::array<Rect,2> disconnected{{{0,0,1,1},{3,1,1,1}}};
    const auto opening_then_contact=sweep({0,0,0},{-3,0,0},{2,1},disconnected,{1.5,1.5},budget);
    check(opening_then_contact.valid&&opening_then_contact.hit&&opening_then_contact.shape_index==1&&
        opening_then_contact.fraction==1.0/3&&opening_then_contact.normal.x==-1,
        "opening tangency cannot hide a later disconnected rectangle contact");
    const auto opening_only=sweep({0,0,0},{-3,0,0},{.5,.5},square,{1.5,.5},budget);
    check(opening_only.valid&&!opening_only.hit,"purely separating touching rectangle has no impact");
    const auto sliding_only=sweep({0,0,0},{0,-3,0},{.5,.5},square,{1.5,.5},budget);
    check(sliding_only.valid&&!sliding_only.hit,"pure translation along a supporting plane has no impact");
    std::uint32_t empty_budget=0;
    auto exhausted=sweep({0,0,0},{1,0,0},{.5,.5},square,{1.5,.5},empty_budget);
    check(!exhausted.valid&&exhausted.exhausted,"work exhaustion refuses");
    const std::array<Rect,2> original{{{1,1,23,1},{1,2,10,7}}};
    auto historical=sweep({39.930023193359375,87.06127166748047,-0.05001344531774521},
        {39.930030822753906,87.061279296875,-0.050012145191431046},
        {7.60752688172043,4.510752688172043},original,{64.5,87.5},budget);
    check(historical.valid&&historical.hit&&historical.fraction>0&&historical.fraction<1,"case0291 first segment contact");
    check(historical.normal.x==1&&historical.normal.y==0,"case0291 actual SAT contact normal");
    const std::array<contact::Vec,6> chain{{{0,4.21875},{0,4.21875},{0,4.21875},{0,4.21875},{0,4.21875},{0,4.21875}}};
    const MassProperties mass{93,7.60752688172043,4.510752688172043,2893.413978494623};
    const native_contact::Velocity before{3,.1,.2};
    const auto result=native_contact::chain_response(mass,before,{47.75,91.18},{64.5,87.5},{1,0},chain);
    check(result.valid&&result.energy_after<=result.energy_before,"inelastic chain never adds energy");
    check(std::abs(mass.mass*(result.rigid.x-before.x)+6*result.common_normal_velocity)<1e-12,"reciprocal chain linear momentum");
    check(std::abs(mass.inertia*(result.rigid.angular-before.angular)+(91.18-87.5)*result.impulse)<1e-12,"reciprocal chain angular impulse");
    const std::array<contact::Vec,2> heterogeneous{{{-10,0},{10,0}}};
    const auto unilateral=native_contact::chain_response({1,0,0,1},{1,0,0},{0,0},{0,0},{1,0},heterogeneous);
    check(unilateral.valid&&unilateral.rigid.x==-4.5&&unilateral.native_normal_velocities[0]==-4.5&&
        unilateral.native_normal_velocities[1]==10,"separating front particle receives no tensile impulse");
    const std::array<contact::Vec,3> separated{{{2,0},{3,0},{4,0}}};
    const auto unchanged=native_contact::chain_response({1,0,0,1},{1,0,0},{0,0},{0,0},{1,0},separated);
    check(unchanged.valid&&unchanged.impulse==0&&unchanged.rigid.x==1&&unchanged.native_normal_velocities[0]==2&&
        unchanged.native_normal_velocities[2]==4,"entire separating chain unchanged");
    const std::array<contact::Vec,1> zero{{{0,0}}},tiny{{{0,.001}}};
    auto adverse=native_contact::energy_check({1,0,0,1},{0,0,0},{0,0,0},{0,0,0},zero,tiny);
    check(!adverse.admissible&&adverse.numerical_bound<1e-18,"near-zero actual energy injection rejected without floor");
    const auto forged_rounding=native_contact::energy_check({1,0,0,1},{0,0,0},{0,0,0},{1000,0,0},zero,zero);
    check(!forged_rounding.admissible,"arbitrary solver value cannot masquerade as backend rounding");
    const native_contact::Velocity raw{1.0/3,1.0/7,1.0/11};
    const native_contact::Velocity rounded{static_cast<float>(raw.x),static_cast<float>(raw.y),static_cast<float>(raw.angular)};
    auto rounded_energy=native_contact::energy_check({1,0,0,1},raw,raw,rounded,zero,zero);
    check(rounded_energy.admissible,"correctly rounded backend energy bounded explicitly");
    auto fake=native_contact::energy_check({1,0,0,1},raw,{raw.x+.000001,raw.y,raw.angular},rounded,zero,zero);
    check(!fake.admissible,"genuine quantized impulse injection rejected despite rounded target");
    owner_tower_physical_hit_precedes_raster_last_clear_cell();
    rotating_translating_contact_advances_without_a_distance_epsilon();
    fixed_angle_relative_sweeps_use_linear_intervals();
    same_owner_raster_corner_has_one_physical_contact();
    owner_tower_contact_rounding_uses_an_admissible_neighbor();
    // Tick 89 of the four-segment Tower. Preserve the failed five-candidate
    // certificate and check both orientations of the equal-mass half step.
    for (double sign:{1.,-1.}) {
        const MassProperties tower_mass{49,4.5,4.5,0x1.902aaap+8};
        const native_contact::Velocity v{sign*0x1.422f18p+4,0x1.1adaacp+5,sign*0x1.d85c26p+2};
        const contact::Vec com{sign*0x1.6b13d08ab1a13p+7,0x1.64ef2dec3d903p+7};
        const contact::Vec hit{sign*0x1.75p+7,0x1.69p+7},axis{sign,0};
        const contact::Vec normal{sign*0x1.e977ef53e43f6p-2,0x1.c1b89fd9d48fep-1};
        const std::array<contact::Vec,3> cells{{{sign*0x1.d88p+3,0x1.686p+6},
            {sign*0x1.d1p+3,0x1.bcbp+6},{sign*0x1.464p+4,0x1.1e6p+7}}};
        const auto response=native_contact::chain_response_axes(tower_mass,v,com,hit,normal,axis,cells);
        check(response.valid,"tick 89 response is valid");
        const auto desired=std::span(response.native_velocities.data(),cells.size());
        const auto ref=native_contact::quantize_chain_response(tower_mass,v,com,hit,normal,axis,cells,desired);
        check(ref.outcome==native_contact::QuantizationOutcome::Energy&&ref.candidates==5,
              "default rounding retains tick 89 energy refusal");
        const auto split=native_contact::quantize_chain_response(tower_mass,v,com,hit,normal,axis,cells,desired,true);
        check(split.outcome==native_contact::QuantizationOutcome::Accepted&&split.selected_candidate==5&&
              split.encoded[0].x==sign*62&&split.encoded[1].x==sign*63&&split.encoded[2].x==sign*87,
              "tie split separates in chain direction");
        check(split.energy.admissible&&split.impulse.x==0&&split.impulse.y==0&&split.torque==0,
              "tick 89 split retains energy certificate and zero net impulse");
    }

    split_rounding_fallback_contract();
    std::printf("ObjectShard native contact: %d checks, %d failures; case0291 entry %.17g lower %.17g probes %u normal %.17g,%.17g\n",
        checks,failures,historical.fraction,historical.fraction_lower,historical.probes,historical.normal.x,historical.normal.y);
    return failures?1:0;
}
