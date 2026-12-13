#pragma once
#include <algorithm>
#include <cstdint>

namespace m5_debris {
// q256 velocity / 15 and q256 position / 1920. The denominators
// represent 60 cells/s^2 at 60 Hz and the exact capped ballistic integral.
struct RationalMotionResidual {
    std::int8_t velocity{};
    std::int16_t position{};
};
struct RationalVerticalStep { int accelerated, velocity, displacement; };
constexpr int rational_round(int n,int d) noexcept {
    return n>=0 ? (n+d/2)/d : -((-n+d/2)/d);
}
// Precondition: valid q256 velocity and cap <= 2048, with residuals
// produced by this function (or zero at admission/contact).
constexpr RationalVerticalStep rational_vertical_step(int velocity,int cap,
        RationalMotionResidual& residual) noexcept {
    constexpr int vd=15, pd=1920, acceleration=64;
    const int old=velocity*vd+residual.velocity;
    const int accelerated=old+acceleration;
    const int next=std::min(accelerated,cap*vd);
    // Integrate the exact linear velocity, including time spent at the cap.
    const int remaining=cap*vd-old;
    const int displacement=accelerated<=cap*vd ? (old+next)*64 :
        cap*pd-remaining*remaining;
    const int accumulated=displacement+residual.position;
    const int rounded_v=rational_round(next,vd);
    const int rounded_p=rational_round(accumulated,pd);
    residual.velocity=static_cast<std::int8_t>(next-rounded_v*vd);
    residual.position=static_cast<std::int16_t>(accumulated-rounded_p*pd);
    return {rational_round(accelerated,vd),rounded_v,rounded_p};
}
} // namespace m5_debris
