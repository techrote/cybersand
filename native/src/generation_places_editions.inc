// A finite, designed site has a fixed arrangement in the landscape. The
// seed dresses it. Rectangle reads, including reads for the GEN brush,
// clip the same plan. Survey is independent of the cells visible to a read.
namespace editions {
struct Drawing {
    const char* name;
    int width, height;
    bool xl;
    void (*build)(Canvas&, uint64_t, bool);
    int (*grade)(int, bool);
};
const Drawing* drawing(const Settings& s) {
    if (s.edition.empty()) return nullptr;
    static constexpr Drawing sites[]{
        {"caldera-l", 3072, 1408, false, works, works_grade},
        {"caldera-xl", 4224, 1792, true, works, works_grade},
        {"bunker-l", 3008, 1280, false, refuge, refuge_grade},
        {"bunker-xl", 4288, 1728, true, refuge, refuge_grade},
        {"tower-l", 2496, 2048, false, research, research_grade},
        {"tower-xl", 4096, 2048, true, research, research_grade},
    };
    for (const auto& d : sites) if (s.edition == d.name) {
        if (s.sky != d.height - kDepth || !s.pins.empty() || !s.kinds.empty())
            throw std::invalid_argument("a surveyed site needs its original height and no district overrides");
        return &d;
    }
    throw std::invalid_argument("unknown GEN Places edition");
}
int grade(const Drawing& d, int x) {
    return x >= 0 && x < d.width ? d.grade(x, d.xl) + kDepth - d.height : kDepth;
}
}
