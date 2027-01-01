#pragma once

#if !defined(__EMSCRIPTEN__) || defined(__EMSCRIPTEN_PTHREADS__)
#error The inline Beside executor is only for the single-threaded WASM target
#endif

#include <functional>

namespace cybersand {

// Platform implementation of native/include/cybersand/beside.hpp. A worker
// cannot exist on Compatibility Web. Finish each submitted job before start
// returns. The same owner still publishes its results at the original wait
// boundary. No strain work is discarded or exposed to a second authority.
class Beside {
public:
    Beside() = default;
    Beside(const Beside&) = delete;
    Beside& operator=(const Beside&) = delete;

    void start(std::function<void()> job) { job(); }
    void wait() noexcept {}
};

} // namespace cybersand
