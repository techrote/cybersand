#include "cybersand/object_shard_native_contact.hpp"
#include <cstdio>

using namespace cybersand::object_shard;
namespace {
int checks=0,failures=0;
void check(bool value,const char* name) {++checks;if(!value){++failures;std::fprintf(stderr,"FAIL %s\n",name);}}
}
int main() {
    using native_contact::sweep;
    const std::array<Rect,1> square{{{0,0,1,1}}};
    std::uint32_t budget=10000;
    auto collision=sweep({0,0,0},{2,0,0},{.5,.5},square,{2.5,.5},budget);
    check(collision.valid&&collision.hit&&collision.fraction==.5&&collision.normal.x==1&&collision.normal.y==0,"exact translational first contact");
    auto clear=sweep({0,0,0},{0,2,0},{.5,.5},square,{2.5,.5},budget);
    check(clear.valid&&!clear.hit,"separated perpendicular path");
    auto penetrating=sweep({0,0,0},{1,0,0},{.5,.5},square,{.75,.5},budget);
    check(!penetrating.valid&&penetrating.initial_penetration,"preexisting penetration refuses");
    auto touching=sweep({0,0,0},{1,0,0},{.5,.5},square,{1.5,.5},budget);
    check(touching.valid&&touching.hit&&touching.fraction==0,"touching frontier kept without epsilon");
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
    std::printf("ObjectShard native contact: %d checks, %d failures; case0291 entry %.17g lower %.17g probes %u normal %.17g,%.17g\n",
        checks,failures,historical.fraction,historical.fraction_lower,historical.probes,historical.normal.x,historical.normal.y);
    return failures?1:0;
}
