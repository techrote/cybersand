"""engine_bench --hash-trace: add separate oracle channels after the physical hash (committed tooling)."""
from pathlib import Path
import sys

p = Path(sys.argv[1])
s = p.read_text()


def rep(old, new):
    global s
    assert s.count(old) == 1, old[:60]
    s = s.replace(old, new)


rep('#include "cybersand/world.hpp"\n', '#include "cybersand/world.hpp"\n#include "cybersand/liquid_comparison.hpp"\n')
rep("""        const auto after_tick = [&]() {
            ++tick_index;
            if (trace) std::fprintf(trace, "%lld %016llx\\n", tick_index,
                                    static_cast<unsigned long long>(world->physical_state_hash()));
        };""", """        // Channels: physical hash | state_hash | both liquid comparison projections |
        // Water quantity | body contact/impulse digest | render dirty-chunk digest |
        // activity (active chunks/blocks, scheduled cores, moved, visited).
        const auto fnv = [](std::uint64_t h, std::uint64_t v) {
            for (int i = 0; i < 8; ++i) { h ^= (v >> (8 * i)) & 0xffU; h *= 1099511628211ULL; }
            return h;
        };
        const auto projection = [&](LiquidStateProjection which) -> std::uint64_t {
            try { return world->liquid_comparison_hash(which); } catch (...) { return 0xdeadULL; }
        };
        const auto after_tick = [&](const TickStats& st) {
            ++tick_index;
            if (!trace) return;
            std::uint64_t bodies_digest = 14695981039346656037ULL;
            for (std::uint16_t b = 1; b <= 16; ++b) {
                bodies_digest = fnv(bodies_digest, world->transient_contact_count(b));
                bodies_digest = fnv(bodies_digest, static_cast<std::uint64_t>(world->transient_contact_impulse_x(b)));
                bodies_digest = fnv(bodies_digest, static_cast<std::uint64_t>(world->transient_contact_impulse_y(b)));
                bodies_digest = fnv(bodies_digest, static_cast<std::uint64_t>(world->transient_ballistic_impulse_x(b)));
                bodies_digest = fnv(bodies_digest, static_cast<std::uint64_t>(world->transient_ballistic_impulse_y(b)));
            }
            std::uint64_t dirty_digest = 14695981039346656037ULL;
            for (const auto& d : world->take_dirty_chunks()) {
                dirty_digest = fnv(dirty_digest, static_cast<std::uint64_t>(d.chunk.x));
                dirty_digest = fnv(dirty_digest, static_cast<std::uint64_t>(d.chunk.y));
                dirty_digest = fnv(dirty_digest, static_cast<std::uint64_t>(d.local_rect.x));
                dirty_digest = fnv(dirty_digest, static_cast<std::uint64_t>(d.local_rect.y));
                dirty_digest = fnv(dirty_digest, static_cast<std::uint64_t>(d.local_rect.width));
                dirty_digest = fnv(dirty_digest, static_cast<std::uint64_t>(d.local_rect.height));
            }
            std::fprintf(trace, "%lld %016llx %016llx %016llx %016llx %llu %016llx %016llx %llu/%llu/%llu/%llu/%llu\\n", tick_index,
                static_cast<unsigned long long>(world->physical_state_hash()),
                static_cast<unsigned long long>(world->state_hash()),
                static_cast<unsigned long long>(projection(LiquidStateProjection::PressureVariantEquivalenceV1)),
                static_cast<unsigned long long>(projection(LiquidStateProjection::QuiescentPhysicalContentV1)),
                static_cast<unsigned long long>(world->water_quantity({0, 0, side, side})),
                static_cast<unsigned long long>(bodies_digest), static_cast<unsigned long long>(dirty_digest),
                static_cast<unsigned long long>(st.active_chunks_after), static_cast<unsigned long long>(st.active_blocks_after),
                static_cast<unsigned long long>(st.scheduled_cores), static_cast<unsigned long long>(st.moved_cells),
                static_cast<unsigned long long>(st.visited_cells));
        };""")
rep("for (int i = 0; i < warmup; ++i) { move(); (void)world->tick(); after_tick(); }",
    "for (int i = 0; i < warmup; ++i) { move(); after_tick(world->tick()); }")
rep("""            durations.push_back(std::chrono::duration<double, std::milli>(b - a).count());""",
    """            durations.push_back(std::chrono::duration<double, std::milli>(b - a).count());
            after_tick(stats);""")
rep("""            const auto b = Clock::now();
            after_tick();""", """            const auto b = Clock::now();""")
p.write_text(s, newline="\n")
print("channels patched")
