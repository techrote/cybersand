"""Unique-anchor phase clocks in a research copy of the frozen native source."""


def instrument(source):
    start = source.index("Outcome Shard::rebuild_geometry(")
    end = source.index("\nOutcome Shard::acknowledge_geometry", start)
    method = source[start:end]
    def replace(old,new):
        nonlocal method
        if method.count(old) != 1:
            raise ValueError("nonunique native instrumentation anchor: " + old)
        method = method.replace(old,new)
    replace("    if (!geometry_dirty_) return Outcome::Accepted;", '''    if (!geometry_dirty_) return Outcome::Accepted;
    auto rr002_clock=std::chrono::steady_clock::now();
    const auto rr002_mark=[&](unsigned phase) {
        const auto now=std::chrono::steady_clock::now();
        ::rr002_phase(phase,static_cast<std::uint64_t>(std::chrono::duration_cast<std::chrono::nanoseconds>(now-rr002_clock).count()));
        rr002_clock=now;
    };''')
    replace("    const auto width = static_cast<std::size_t>(bounds_.width);",
            "    rr002_mark(0);\n    const auto width = static_cast<std::size_t>(bounds_.width);")
    replace("    MassProperties mass{};", "    rr002_mark(1);\n    MassProperties mass{};")
    replace("    std::uint64_t mask_hash = kHashOffset, shape_hash = kHashOffset;",
            "    rr002_mark(2);\n    std::uint64_t mask_hash = kHashOffset, shape_hash = kHashOffset;")
    replace("    // All potentially refusing work completed. Publish one coherent geometry.",
            "    rr002_mark(3);\n    // All potentially refusing work completed. Publish one coherent geometry.")
    replace("    geometry_dirty_tick_ = tick;\n    return Outcome::Accepted;",
            "    geometry_dirty_tick_ = tick;\n    rr002_mark(4);\n    return Outcome::Accepted;")
    result = source[:start]+method+source[end:]
    batch_anchor = "    if (timing) timing->geometry_ns=elapsed(cover_start);"
    if result.count(batch_anchor) != 1:
        raise ValueError("nonunique batch preflight timing anchor")
    result = result.replace(batch_anchor,batch_anchor+"\n    ::rr002_phase(5,elapsed(cover_start));")
    anchor = "namespace cybersand::object_shard {"
    if result.count(anchor) != 1:
        raise ValueError("nonunique native namespace anchor")
    return result.replace(anchor,"void rr002_phase(unsigned,std::uint64_t) noexcept;\n\n"+anchor)
