#include "cybersand/world_generation.hpp"
#include "cybersand/strata_district_plan.hpp"

#include <algorithm>
#include <array>
#include <atomic>
#include <cmath>
#include <cstdint>
#include <functional>
#include <future>
#include <iostream>
#include <limits>
#include <memory>
#include <numeric>
#include <set>
#include <stdexcept>
#include <string>
#include <utility>
#include <vector>

namespace {
using cybersand::ChunkCoord;
using cybersand::Material;
using namespace cybersand::generation;

std::uint64_t assertions = 0;
void require(bool value, const std::string& message) {
    ++assertions;
    if (!value) throw std::runtime_error(message);
}

template<class Action>
void rejects(Action&& action, const std::string& message) {
    bool rejected = false;
    try { action(); }
    catch (const std::exception&) { rejected = true; }
    require(rejected, message);
}

void same_cells(const ChunkResult& actual, const ChunkResult& expected,
                const std::string& message) {
    require(actual.state == ResultState::Ready && expected.state == ResultState::Ready,
            message + ": complete proposals");
    require(actual.chunk == expected.chunk && actual.chunk_size == expected.chunk_size &&
                actual.cells == expected.cells && actual.content_hash == expected.content_hash,
            message + ": exact cell identity");
}

Material cell(const ChunkResult& result, std::int32_t x, std::int32_t y) {
    return result.cells.at(static_cast<std::size_t>(y) *
                               static_cast<std::size_t>(result.chunk_size) +
                           static_cast<std::size_t>(x));
}

class Sampler final : public FeatureSampler {
public:
    using Callback = std::function<std::optional<Material>(const ModuleContext&, Material)>;
    explicit Sampler(Callback callback) : callback_(std::move(callback)) {}
    std::optional<Material> sample(const ModuleContext& context, Material previous) const override {
        return callback_(context, previous);
    }
private:
    Callback callback_;
};

void add_sampler(ModuleRegistry& registry, std::string id, Sampler::Callback callback,
                 std::uint32_t cost = 1) {
    ModuleFactory factory;
    factory.id = std::move(id);
    factory.operations_per_cell = cost;
    factory.prepare = [callback = std::move(callback)](const ModuleInstance&, std::uint64_t) {
        return std::make_shared<Sampler>(callback);
    };
    registry.add(std::move(factory));
}

ModuleInstance instance(std::string id, std::string module, cybersand::RectI64 bounds) {
    ModuleInstance result;
    result.id = std::move(id);
    result.module = std::move(module);
    result.bounds = bounds;
    return result;
}

Recipe decorated_recipe(Candidate candidate) {
    Recipe recipe;
    recipe.candidate = candidate;
    recipe.seed = UINT64_C(0x416cd08397ad0f23);
    recipe.themes.weights = {{"natural", 2.0}, {"built", 1.0}};
    BrushStroke stroke;
    stroke.id = "garden-ribbon";
    stroke.points = {{-100.0, -30.0}, {80.0, 100.0}};
    stroke.radius = 37.0;
    stroke.strength = 0.7;
    stroke.themes.weights = {{"garden", 1.0}};
    stroke.parameters = {{Parameter::Relief, 19.0}};
    recipe.strokes.push_back(stroke);
    GuidePath path;
    path.id = "crossing";
    path.points = {{-120.0, -64.0}, {0.0, -64.0}, {0.0, 120.0}};
    path.width = 7.0;
    recipe.paths.push_back(path);
    HardOverride override;
    override.id = "glass-inlay";
    override.bounds = {-9, -15, 23, 21};
    override.material = Material::StainedGlass;
    recipe.overrides.push_back(override);
    recipe.modules.push_back(instance("vault", "vault", {-96, -96, 192, 192}));
    return recipe;
}

void deterministic_order_and_partition() {
    constexpr std::array candidates{Candidate::Strata, Candidate::FlowNetwork,
                                    Candidate::DistrictGrammar};
    constexpr std::array chunks{ChunkCoord{-1, -1}, ChunkCoord{0, -1},
                               ChunkCoord{-1, 0}, ChunkCoord{0, 0}};
    for (const auto candidate : candidates) {
        const auto recipe = decorated_recipe(candidate);
        const auto generator = Generator::compile(recipe);
        std::array<ChunkResult, chunks.size()> reference;
        for (std::size_t i = 0; i < chunks.size(); ++i) {
            reference[i] = generator->generate(chunks[i]);
            require(reference[i].state == ResultState::Ready,
                    "decorated candidate must generate a complete reference");
        }
        const auto fresh = Generator::compile(recipe);
        for (std::size_t i = chunks.size(); i-- > 0;) {
            same_cells(fresh->generate(chunks[i]), reference[i],
                       "generation order and fresh compilation cannot change content");
        }
        for (const std::int32_t size : {32, 64}) {
            auto sliced_recipe = recipe;
            sliced_recipe.chunk_size = size;
            const auto sliced = Generator::compile(sliced_recipe);
            const std::int32_t ratio = recipe.chunk_size / size;
            for (std::size_t i = 0; i < chunks.size(); ++i) {
                for (std::int32_t sy = 0; sy < ratio; ++sy) {
                    for (std::int32_t sx = 0; sx < ratio; ++sx) {
                        const auto part = sliced->generate(
                            {chunks[i].x * ratio + sx, chunks[i].y * ratio + sy});
                        require(part.state == ResultState::Ready,
                                "every partition must complete");
                        for (std::int32_t y = 0; y < size; ++y) {
                            for (std::int32_t x = 0; x < size; ++x) {
                                require(cell(part, x, y) == cell(reference[i], sx * size + x,
                                                              sy * size + y),
                                        "chunk size and negative-coordinate partition cannot change a cell");
                            }
                        }
                    }
                }
            }
        }
    }
}

void candidates_seeds_and_compiled_ownership() {
    Recipe recipe;
    recipe.chunk_size = 64;
    const auto first = Generator::compile(recipe);
    const auto before = first->generate({0, 2});
    const auto fingerprint = first->fingerprint();
    recipe.seed = 93041;
    recipe.parameters.surface_y = -300.0;
    require(first->recipe().seed == 1 && first->recipe().parameters.surface_y == 96.0 &&
                first->fingerprint() == fingerprint,
            "compiled generator owns its recipe independently of caller edits");
    same_cells(first->generate({0, 2}), before, "caller mutation cannot alter compiled content");

    std::set<std::vector<Material>> distinct_candidates;
    for (const auto candidate : {Candidate::Strata, Candidate::FlowNetwork,
                                 Candidate::DistrictGrammar}) {
        Recipe selected;
        selected.chunk_size = 64;
        selected.candidate = candidate;
        const auto generator = Generator::compile(selected);
        std::vector<Material> signature;
        for (const auto chunk : {ChunkCoord{0, 2}, ChunkCoord{1, 3}, ChunkCoord{-2, 4}}) {
            const auto result = generator->generate(chunk);
            require(result.state == ResultState::Ready, "candidate fixture completes");
            signature.insert(signature.end(), result.cells.begin(), result.cells.end());
        }
        distinct_candidates.insert(std::move(signature));
    }
    require(distinct_candidates.size() == 3, "three candidates must have distinct generated behavior");
    Recipe alternate;
    alternate.chunk_size = 64;
    alternate.seed = 932474;
    const auto changed_seed = Generator::compile(alternate);
    require(changed_seed->fingerprint() != fingerprint,
            "seed changes compile identity");
    require(changed_seed->generate({0, 2}).cells != before.cells,
            "seed changes content in a terrain fixture");
}

Recipe small_catalogue_recipe() {
    Recipe recipe;
    recipe.chunk_size = 32;
    Theme root;
    root.id = "root";
    Theme natural;
    natural.id = "nature";
    natural.parents = {"root"};
    Theme stone;
    stone.id = "stone";
    stone.parents = {"nature"};
    stone.concrete = true;
    stone.palette.rock = Material::Stone;
    Theme garden;
    garden.id = "garden";
    garden.parents = {"nature"};
    garden.concrete = true;
    garden.palette.rock = Material::MossyCobblestone;
    Theme metal;
    metal.id = "metal";
    metal.parents = {"root"};
    metal.concrete = true;
    metal.palette.rock = Material::SteelPlate;
    recipe.catalogue = {root, natural, stone, garden, metal};
    recipe.themes.weights = {{"root", 1.0}};
    return recipe;
}

double weight(const std::vector<ThemeWeight>& weights, const std::string& id) {
    for (const auto& item : weights) if (item.id == id) return item.weight;
    return 0.0;
}

void normalized_themes_and_global_exclusions() {
    auto recipe = small_catalogue_recipe();
    const auto all = Generator::compile(recipe);
    const auto all_weights = all->theme_weights_at(0, 0);
    require(all_weights.size() == 3, "a superset expands to each concrete descendant");
    double sum = 0.0;
    for (const auto& item : all_weights) {
        require(item.weight > 0.0 && std::isfinite(item.weight), "active theme weights are positive and finite");
        require(item.id != "root" && item.id != "nature", "groups are not emitted as material themes");
        sum += item.weight;
    }
    require(std::abs(sum - 1.0) < 1e-12, "resolved theme weights normalize to one");

    recipe.themes.weights = {{"nature", 3.0}, {"metal", 1.0}};
    const auto weighted_groups = Generator::compile(recipe)->theme_weights_at(0, 0);
    require(std::abs(weight(weighted_groups, "stone") - 0.375) < 1e-12 &&
                std::abs(weight(weighted_groups, "garden") - 0.375) < 1e-12 &&
                std::abs(weight(weighted_groups, "metal") - 0.25) < 1e-12,
            "a group's weight splits across descendants before the weighted union normalizes");
    recipe.themes.weights = {{"nature", 1.0}, {"stone", 1.0}};
    const auto overlapping = Generator::compile(recipe)->theme_weights_at(0, 0);
    require(overlapping.size() == 2 && std::abs(weight(overlapping, "stone") - 0.75) < 1e-12 &&
                std::abs(weight(overlapping, "garden") - 0.25) < 1e-12,
            "overlapping group and leaf selections accumulate mass without duplicate theme instances");

    recipe.themes.weights = {{"nature", 1.0}};
    const auto subset = Generator::compile(recipe)->theme_weights_at(0, 0);
    require(subset.size() == 2 && weight(subset, "metal") == 0.0,
            "selecting a subset excludes unrelated descendants");
    recipe.themes.weights = {{"root", 1.0}};
    recipe.themes.exclude = {"nature"};
    const auto without_nature = Generator::compile(recipe)->theme_weights_at(0, 0);
    require(without_nature.size() == 1 && weight(without_nature, "metal") == 1.0,
            "excluding a superset excludes its descendants");

    BrushStroke stroke;
    stroke.id = "cannot-reintroduce-excluded-descendants";
    stroke.points = {{0.0, 0.0}};
    stroke.radius = 30.0;
    stroke.themes.weights = {{"nature", 5.0}, {"metal", 1.0}};
    recipe.strokes.push_back(stroke);
    const auto brush = Generator::compile(recipe)->theme_weights_at(0, 0);
    require(brush.size() == 1 && weight(brush, "metal") == 1.0,
            "brushes cannot reintroduce a globally excluded theme");
}

void brush_falloff_and_parameter_precedence() {
    auto recipe = small_catalogue_recipe();
    recipe.themes.weights = {{"stone", 1.0}};
    BrushStroke stroke;
    stroke.id = "garden-brush";
    stroke.points = {{0.0, 0.0}};
    stroke.radius = 32.0;
    stroke.themes.weights = {{"garden", 1.0}};
    recipe.strokes.push_back(stroke);
    const auto generator = Generator::compile(recipe);
    const auto centre = generator->theme_weights_at(0, 0);
    const auto edge = generator->theme_weights_at(16, 0);
    const auto outside = generator->theme_weights_at(40, 0);
    require(weight(centre, "garden") == 1.0 && weight(centre, "stone") == 0.0,
            "full-strength brush centre selects its theme");
    require(weight(edge, "garden") > 0.0 && weight(edge, "garden") < 1.0 &&
                weight(edge, "stone") > 0.0,
            "brush falloff produces a blend, not a hard selection boundary");
    require(weight(outside, "stone") == 1.0 && weight(outside, "garden") == 0.0,
            "brush influence is limited to its radius");

    ModuleRegistry registry;
    add_sampler(registry, "parameter-probe", [](const ModuleContext& context, Material) {
        if (context.parameters.relief == 17.0) return Material::Metal;
        if (context.parameters.relief == 9.0) return Material::Water;
        return Material::Sand;
    });
    recipe.parameters.relief = 3.0;
    recipe.strokes[0].themes.weights.clear();
    recipe.strokes[0].parameters = {{Parameter::Relief, 9.0}};
    recipe.modules.push_back(instance("probe", "parameter-probe", {-64, -64, 128, 128}));
    HardOverride override;
    override.id = "precise-relief";
    override.bounds = {0, 0, 4, 4};
    override.parameters = {{Parameter::Relief, 17.0}};
    recipe.overrides.push_back(override);
    const auto parameters = Generator::compile(recipe, registry);
    require(parameters->sample(0, 0) == Material::Metal,
            "hard parameter override wins over broad parameter brush before module sampling");
    require(parameters->sample(0, -1) != Material::Metal && parameters->sample(40, 0) == Material::Sand,
            "hard parameter bounds and brush radius do not leak into surrounding cells");
    recipe.overrides.clear();
    require(Generator::compile(recipe, registry)->sample(0, 0) == Material::Water,
            "parameter-only brush updates the module's effective parameters");
}

void unchanged_theme_parameters_remain_exact() {
    Recipe recipe;
    recipe.chunk_size = 32;
    recipe.parameters.wall_thickness = 1.0;
    recipe.parameters.room_size = 12.0;
    recipe.parameters.feature_scale = 8.0;
    recipe.parameters.strata_period = 2.0;
    Theme root;
    root.id = "root";
    recipe.catalogue.push_back(root);
    for (int i = 0; i < 7; ++i) {
        Theme leaf;
        leaf.id = "leaf" + std::to_string(i);
        leaf.parents = {"root"};
        leaf.concrete = true;
        recipe.catalogue.push_back(leaf);
    }
    recipe.themes.weights = {{"root", 1.0}};
    ModuleRegistry registry;
    add_sampler(registry, "minimum-parameter-probe", [](const ModuleContext& context, Material) {
        return context.parameters.wall_thickness == 1.0 && context.parameters.room_size == 12.0 &&
                       context.parameters.feature_scale == 8.0 && context.parameters.strata_period == 2.0
                   ? Material::Metal : Material::Lava;
    });
    recipe.modules.push_back(instance("probe", "minimum-parameter-probe", {0, 0, 32, 32}));
    const auto generator = Generator::compile(recipe, registry);
    require(generator->sample(0, 0) == Material::Metal,
            "blending seven identical parameter sets preserves exact minima instead of rounding one-cell walls to zero");

    Recipe precise;
    precise.chunk_size = 32;
    precise.parameters.surface_y = 1'000'000.0;
    ModuleRegistry exact_registry;
    add_sampler(exact_registry, "exact-target-probe", [](const ModuleContext& context, Material) {
        return context.parameters.surface_y == 0.1 ? Material::Glass : Material::Lava;
    });
    precise.modules.push_back(instance("probe", "exact-target-probe", {0, 0, 32, 32}));
    HardOverride hard;
    hard.id = "exact-fractional-target";
    hard.bounds = {0, 0, 32, 32};
    hard.parameters = {{Parameter::SurfaceY, 0.1}};
    precise.overrides.push_back(hard);
    require(Generator::compile(precise, exact_registry)->sample(0, 0) == Material::Glass,
            "hard parameter target survives large-to-small interpolation cancellation exactly");
    precise.overrides.clear();
    BrushStroke brush;
    brush.id = "exact-full-strength-centre";
    brush.points = {{0.0, 0.0}};
    brush.parameters = {{Parameter::SurfaceY, 0.1}};
    precise.strokes.push_back(brush);
    require(Generator::compile(precise, exact_registry)->sample(0, 0) == Material::Glass,
            "full-strength parameter brush centre preserves its declared fractional target exactly");
}

void canonical_controls_and_hard_material_precedence() {
    ModuleRegistry registry;
    add_sampler(registry, "fill", [](const ModuleContext&, Material) { return Material::Lava; });
    Recipe recipe;
    recipe.chunk_size = 32;
    recipe.modules.push_back(instance("fill", "fill", {-32, -32, 96, 96}));
    GuidePath path;
    path.id = "cut";
    path.points = {{-20.0, 8.0}, {50.0, 8.0}};
    recipe.paths.push_back(path);
    HardOverride a;
    a.id = "a";
    a.bounds = {4, 4, 8, 8};
    a.material = Material::Glass;
    a.priority = 2;
    auto b = a;
    b.id = "b";
    b.material = Material::Metal;
    auto low = a;
    low.id = "z-lower-priority";
    low.priority = 1;
    low.material = Material::Water;
    recipe.overrides = {b, low, a};
    const auto first = Generator::compile(recipe, registry);
    require(first->sample(8, 8) == Material::Metal,
            "highest priority then lexical ID hard material wins over guides and modules");
    require(first->sample(15, 15) == Material::Lava,
            "hard material does not leak outside its half-open rectangle");
    std::reverse(recipe.overrides.begin(), recipe.overrides.end());
    const auto reordered = Generator::compile(recipe, registry);
    require(reordered->fingerprint() == first->fingerprint(),
            "canonical hard-override order gives the same recipe identity");
    same_cells(reordered->generate({0, 0}), first->generate({0, 0}),
               "declaration order does not replace declared hard-override priority");

    Recipe brushed;
    brushed.chunk_size = 32;
    brushed.themes.weights = {{"dry_cavern", 1.0}};
    BrushStroke early;
    early.id = "a";
    early.points = {{8.0, 8.0}};
    early.parameters = {{Parameter::Relief, 4.0}};
    BrushStroke late = early;
    late.id = "b";
    late.parameters = {{Parameter::Relief, 17.0}};
    brushed.strokes = {late, early};
    ModuleRegistry probes;
    add_sampler(probes, "probe", [](const ModuleContext& context, Material) {
        return context.parameters.relief == 17.0 ? Material::Glass : Material::Stone;
    });
    brushed.modules.push_back(instance("probe", "probe", {0, 0, 32, 32}));
    const auto brush_first = Generator::compile(brushed, probes);
    require(brush_first->sample(8, 8) == Material::Glass,
            "lexical tie ordering also governs full-strength parameter brushes");
    std::reverse(brushed.strokes.begin(), brushed.strokes.end());
    const auto brush_second = Generator::compile(brushed, probes);
    require(brush_first->fingerprint() == brush_second->fingerprint(),
            "canonical brush order gives the same recipe identity");
    same_cells(brush_first->generate({0, 0}), brush_second->generate({0, 0}),
               "brush list order cannot change material proposals");
}

void connected_guides_and_candidate_overrides() {
    for (const auto candidate : {Candidate::Strata, Candidate::FlowNetwork,
                                 Candidate::DistrictGrammar}) {
        Recipe recipe;
        recipe.chunk_size = 32;
        recipe.candidate = candidate;
        GuidePath path;
        path.id = "connected-elbow";
        path.points = {{-60.0, -1.0}, {17.0, -1.0}, {17.0, 63.0}};
        path.width = 5.0;
        recipe.paths.push_back(path);
        const auto generator = Generator::compile(recipe);
        for (std::int64_t x = -60; x <= 17; ++x) {
            require(generator->sample(x, -1) == Material::Empty,
                    "authored horizontal guide stays open through negative and zero chunk seams");
        }
        for (std::int64_t y = -1; y <= 63; ++y) {
            require(generator->sample(17, y) == Material::Empty,
                    "connected guide elbow stays open through vertical chunk seams");
        }
        const auto left = generator->generate({-1, -1});
        const auto right = generator->generate({0, -1});
        require(left.state == ResultState::Ready && right.state == ResultState::Ready &&
                    cell(left, 31, 31) == Material::Empty && cell(right, 0, 31) == Material::Empty,
                "independently generated chunks preserve the authored shared entrance");
    }

    Recipe base;
    base.chunk_size = 32;
    base.themes.weights = {{"industrial", 1.0}};
    const auto untouched = Generator::compile(base);
    auto replacement = base;
    replacement.candidate = Candidate::DistrictGrammar;
    const auto expected = Generator::compile(replacement);
    HardOverride selected;
    selected.id = "structured-subset";
    selected.bounds = {-10, 120, 45, 32};
    selected.candidate = Candidate::DistrictGrammar;
    base.overrides.push_back(selected);
    const auto mixed = Generator::compile(base);
    for (std::int64_t y = 120; y < 152; y += 3) {
        for (std::int64_t x = -10; x < 35; x += 3) {
            require(mixed->sample(x, y) == expected->sample(x, y),
                    "hard candidate selection uses the selected algorithm at the same world coordinate");
        }
    }
    require(mixed->sample(-11, 120) == untouched->sample(-11, 120) &&
                mixed->sample(35, 120) == untouched->sample(35, 120),
            "hard candidate bounds do not affect neighboring regions");
}

void module_order_domain_and_preparation() {
    ModuleRegistry registry;
    add_sampler(registry, "first", [](const ModuleContext&, Material) { return Material::Metal; });
    add_sampler(registry, "second", [](const ModuleContext&, Material previous) {
        return previous == Material::Metal ? Material::Glass : Material::Lava;
    });
    Recipe recipe;
    recipe.chunk_size = 32;
    auto first = instance("z-source", "first", {-4, -4, 12, 12});
    first.priority = 10;
    auto second = instance("a-dependent", "second", {-4, -4, 12, 12});
    second.priority = -10;
    second.after = {"z-source"};
    recipe.modules = {second, first};
    const auto generator = Generator::compile(recipe, registry);
    require(generator->sample(0, 0) == Material::Glass,
            "explicit module dependency order takes precedence over priority and lexical order");
    std::reverse(recipe.modules.begin(), recipe.modules.end());
    const auto reordered = Generator::compile(recipe, registry);
    require(generator->fingerprint() == reordered->fingerprint(),
            "canonical dependency order gives the same module recipe identity");
    same_cells(generator->generate({0, 0}), reordered->generate({0, 0}),
               "module input-list order cannot change compiled feature behavior");

    auto calls = std::make_shared<std::atomic<std::size_t>>(0);
    auto preparations = std::make_shared<std::atomic<std::size_t>>(0);
    ModuleRegistry clipped;
    ModuleFactory factory;
    factory.id = "clipped";
    factory.operations_per_cell = 1;
    factory.prepare = [calls, preparations](const ModuleInstance&, std::uint64_t) {
        ++*preparations;
        return std::make_shared<Sampler>([calls](const ModuleContext& context, Material) {
            require(context.x >= 5 && context.x < 9 && context.y >= 7 && context.y < 10,
                    "module sampler must not observe cells outside its declared domain");
            ++*calls;
            return Material::Copper;
        });
    };
    clipped.add(std::move(factory));
    Recipe bounded;
    bounded.chunk_size = 32;
    bounded.modules.push_back(instance("only-twelve-cells", "clipped", {5, 7, 4, 3}));
    const auto prepared = Generator::compile(bounded, clipped);
    require(*preparations == 1 && *calls == 0, "modules prepare once without sampling during compile");
    const auto result = prepared->generate({0, 0});
    require(result.state == ResultState::Ready && *preparations == 1 && *calls == 12,
            "only cells in a module's clipped domain invoke its prepared sampler");
    require(cell(result, 5, 7) == Material::Copper && cell(result, 8, 9) == Material::Copper,
            "prepared sampler output reaches both ends of its half-open domain");
    require(prepared->generate({1, 1}).state == ResultState::Ready && *calls == 12,
            "disjoint chunks never invoke the module or prepare it again");
}

void macro_routes_survive_structure_modules() {
    ModuleRegistry registry;
    add_sampler(registry, "solid-fill", [](const ModuleContext&, Material) { return Material::Metal; });
    constexpr std::int32_t size = 128;
    constexpr std::int32_t origin = -64;
    for (const auto candidate : {Candidate::FlowNetwork, Candidate::DistrictGrammar}) {
        Recipe recipe;
        recipe.chunk_size = 32;
        recipe.candidate = candidate;
        recipe.parameters.district_size = 64.0;
        recipe.parameters.corridor_width = 5.0;
        recipe.modules.push_back(instance("solid", "solid-fill", {origin, origin, size, size}));
        const auto generator = Generator::compile(recipe, registry);
        std::vector<Material> cells(static_cast<std::size_t>(size * size), Material::Metal);
        for (std::int32_t cy = -2; cy < 2; ++cy) {
            for (std::int32_t cx = -2; cx < 2; ++cx) {
                const auto chunk = generator->generate({cx, cy});
                require(chunk.state == ResultState::Ready, "macro route fixture completes");
                for (std::int32_t y = 0; y < 32; ++y) {
                    for (std::int32_t x = 0; x < 32; ++x) {
                        const auto rx = cx * 32 + x - origin;
                        const auto ry = cy * 32 + y - origin;
                        cells[static_cast<std::size_t>(ry * size + rx)] = cell(chunk, x, y);
                    }
                }
            }
        }
        std::vector<bool> visited(cells.size(), false);
        std::vector<std::size_t> queue;
        bool connected_all_sides = false;
        for (std::size_t seed = 0; seed < cells.size() && !connected_all_sides; ++seed) {
            if (visited[seed] || cells[seed] != Material::Empty) continue;
            unsigned edges = 0;
            queue.clear();
            queue.push_back(seed);
            visited[seed] = true;
            for (std::size_t head = 0; head < queue.size(); ++head) {
                const auto index = queue[head];
                const auto x = static_cast<std::int32_t>(index % size);
                const auto y = static_cast<std::int32_t>(index / size);
                if (x == 0) edges |= 1U;
                if (x == size - 1) edges |= 2U;
                if (y == 0) edges |= 4U;
                if (y == size - 1) edges |= 8U;
                for (const auto& delta : std::array<std::pair<int, int>, 4>{
                         std::pair{-1, 0}, std::pair{1, 0}, std::pair{0, -1}, std::pair{0, 1}}) {
                    const auto nx = x + delta.first;
                    const auto ny = y + delta.second;
                    if (nx < 0 || nx >= size || ny < 0 || ny >= size) continue;
                    const auto neighbor = static_cast<std::size_t>(ny * size + nx);
                    if (visited[neighbor] || cells[neighbor] != Material::Empty) continue;
                    visited[neighbor] = true;
                    queue.push_back(neighbor);
                }
            }
            connected_all_sides = edges == 15U;
        }
        require(connected_all_sides,
                "one four-neighbor open route connects all sides of a 2x2 macroregion after solid module fill");
    }
}

void incremental_jobs_lifetimes_and_stale_results() {
    Recipe recipe;
    recipe.chunk_size = 32;
    auto generator = Generator::compile(recipe);
    const auto expected = generator->generate({-1, 3});
    require(expected.state == ResultState::Ready && generator->accepts(expected),
            "fresh complete proposal is accepted by its compiled identity");
    auto job = generator->begin({-1, 3});
    require(job->state() == ResultState::Pending && job->completed_cells() == 0,
            "new job has no completed cells");
    rejects([&] { (void)job->result(); }, "pending job cannot expose a partial proposal");
    require(job->advance(0) == ResultState::Pending && job->completed_cells() == 0,
            "zero work budget is an exact no-op");
    require(job->advance(7) == ResultState::Pending && job->completed_cells() == 7,
            "incremental job respects a small exact cell budget");
    rejects([&] { (void)job->result(); }, "partially generated cells remain private");
    for (const std::size_t budget : {std::size_t{1}, std::size_t{13}, std::size_t{63}}) {
        const auto before = job->completed_cells();
        require(job->advance(budget) == ResultState::Pending &&
                    job->completed_cells() - before <= budget,
                "varying cell budgets remain bounded and keep partial data private");
    }
    generator.reset();
    while (job->state() == ResultState::Pending) (void)job->advance(31);
    same_cells(job->result(), expected, "job owns generator lifetime and matches synchronous generation");
    require(job->advance(32) == ResultState::Ready, "a completed job does not start generating again");

    generator = Generator::compile(recipe);
    auto cancelled = generator->begin({0, 0});
    (void)cancelled->advance(19);
    cancelled->cancel();
    require(cancelled->state() == ResultState::Cancelled && cancelled->result().cells.empty(),
            "cancelling discards a partially generated payload");
    require(cancelled->advance(10000) == ResultState::Cancelled &&
                !generator->accepts(cancelled->result()),
            "cancelled work cannot resume or be accepted");

    auto wrong_identity = expected;
    ++wrong_identity.fingerprint;
    require(!generator->accepts(wrong_identity), "mismatched recipe fingerprint is rejected");
    wrong_identity = expected;
    ++wrong_identity.revision;
    require(!generator->accepts(wrong_identity), "mismatched recipe revision is rejected");
    wrong_identity = expected;
    ++wrong_identity.chunk.x;
    require(!generator->accepts(wrong_identity),
            "a result from one coordinate cannot authorize another destination after a slot mixup");
    wrong_identity = expected;
    ++wrong_identity.content_hash;
    require(!generator->accepts(wrong_identity), "corrupted content digest is rejected");
    wrong_identity = expected;
    wrong_identity.cells[0] = static_cast<Material>(10);
    require(!generator->accepts(wrong_identity), "corrupted material data is rejected");
    wrong_identity = expected;
    wrong_identity.cells.pop_back();
    require(!generator->accepts(wrong_identity), "incomplete payload shape is rejected");
    auto next_revision = recipe;
    ++next_revision.revision;
    require(!Generator::compile(next_revision)->accepts(expected),
            "a completed old job cannot be installed after a revision change");
    auto changed_same_revision = recipe;
    changed_same_revision.parameters.relief += 1.0;
    require(!Generator::compile(changed_same_revision)->accepts(expected),
            "same revision cannot authorize a result from a different recipe");

    auto parallel_a = std::async(std::launch::async, [generator] { return generator->generate({-1, 3}); });
    auto parallel_b = std::async(std::launch::async, [generator] { return generator->generate({-1, 3}); });
    same_cells(parallel_a.get(), expected, "concurrent immutable generation A");
    same_cells(parallel_b.get(), expected, "concurrent immutable generation B");
}

void module_failures_and_work_budget() {
    for (const bool throws : {false, true}) {
        ModuleRegistry registry;
        add_sampler(registry, "bad", [throws](const ModuleContext& context, Material) -> std::optional<Material> {
            if (context.x < 8) return Material::Metal;
            if (throws) throw std::runtime_error("intentional module failure");
            return static_cast<Material>(10); // reserved/invalid catalogue slot
        });
        Recipe recipe;
        recipe.chunk_size = 32;
        recipe.modules.push_back(instance("failure", "bad", {0, 0, 32, 32}));
        const auto generator = Generator::compile(recipe, registry);
        auto job = generator->begin({0, 0});
        require(job->advance(4) == ResultState::Pending && job->completed_cells() == 4,
                "negative-control module first produces a valid partial prefix");
        require(job->advance(20) == ResultState::Failed, "bad module output fails the whole proposal");
        const auto& result = job->result();
        require(result.cells.empty() && !result.error.empty() && !generator->accepts(result),
                "module failure retains an explicit error and discards every partial cell");
        require(job->advance(100) == ResultState::Failed,
                "failed generation does not retry partial output");
    }

    ModuleRegistry expensive;
    add_sampler(expensive, "expensive", [](const ModuleContext&, Material) { return Material::Metal; }, 1000);
    Recipe enough;
    enough.chunk_size = 32;
    enough.modules.push_back(instance("cost", "expensive", {0, 0, 32, 32}));
    const auto accepted = Generator::compile(enough, expensive)->generate({0, 0});
    require(accepted.state == ResultState::Ready && accepted.operations >= 1'024'000,
            "declared module work is charged to generation accounting");
    auto limited = enough;
    limited.limits.max_operations_per_chunk = accepted.operations - 1;
    const auto generator = Generator::compile(limited, expensive);
    const auto refused = generator->generate({0, 0});
    require(refused.state == ResultState::Failed && refused.cells.empty() &&
                !refused.error.empty() && refused.operations <= limited.limits.max_operations_per_chunk,
            "exhausted logical work budget never publishes a clipped or partial chunk");
}

void validation_rejects_invalid_recipes_and_graphs() {
    const auto invalid = [](const std::function<void(Recipe&)>& mutate, const std::string& reason) {
        Recipe recipe;
        mutate(recipe);
        rejects([&] { (void)Generator::compile(recipe); }, reason);
    };
    invalid([](Recipe& r) { r.schema = kPlacesSchemaVersion + 1; }, "unknown schema rejected");
    invalid([](Recipe& r) { r.revision = 0; }, "zero revision rejected");
    invalid([](Recipe& r) { r.chunk_size = 0; }, "zero chunk size rejected");
    invalid([](Recipe& r) { r.chunk_size = -1; }, "negative chunk size rejected");
    invalid([](Recipe& r) { r.chunk_size = 1 << 20; }, "unbounded chunk allocation rejected");
    invalid([](Recipe& r) { r.candidate = static_cast<Candidate>(255); }, "unknown candidate rejected");
    invalid([](Recipe& r) { r.parameters.relief = std::numeric_limits<double>::quiet_NaN(); },
            "NaN parameter rejected");
    invalid([](Recipe& r) { r.parameters.surface_y = std::numeric_limits<double>::infinity(); },
            "infinite parameter rejected");
    invalid([](Recipe& r) { r.parameters.feature_scale = 0.0; }, "zero feature scale rejected");
    invalid([](Recipe& r) { r.parameters.cave_threshold = -0.01; }, "negative cave threshold rejected");
    invalid([](Recipe& r) { r.parameters.cave_threshold = 1.01; }, "excess cave threshold rejected");
    invalid([](Recipe& r) { r.parameters.strata_period = 0.0; }, "zero strata period rejected");
    invalid([](Recipe& r) { r.parameters.detail = 1.01; }, "excess detail fraction rejected");
    invalid([](Recipe& r) { r.parameters.corridor_width = -1.0; }, "negative corridor width rejected");
    invalid([](Recipe& r) { r.themes.weights = {{"does-not-exist", 1.0}}; }, "unknown theme rejected");
    invalid([](Recipe& r) { r.themes.weights = {{"natural", 0.0}}; }, "empty total theme weight rejected");
    invalid([](Recipe& r) { r.themes.weights = {{"natural", -1.0}}; }, "negative theme weight rejected");
    invalid([](Recipe& r) { r.themes.weights = {{"natural", std::numeric_limits<double>::quiet_NaN()}}; },
            "nonfinite theme weight rejected");
    invalid([](Recipe& r) { r.themes.exclude = {"does-not-exist"}; }, "unknown exclusion rejected");
    invalid([](Recipe& r) { r.themes.exclude = {"world"}; }, "selection with every theme excluded rejected");
    invalid([](Recipe& r) { r.limits.max_operations_per_chunk = 0; }, "zero operation capacity rejected");

    auto catalogue = small_catalogue_recipe();
    catalogue.catalogue.push_back(catalogue.catalogue.back());
    rejects([&] { (void)Generator::compile(catalogue); }, "duplicate theme identity rejected");
    catalogue = small_catalogue_recipe();
    catalogue.catalogue[0].parents = {"stone"};
    rejects([&] { (void)Generator::compile(catalogue); }, "theme ancestry cycle rejected");
    catalogue = small_catalogue_recipe();
    catalogue.catalogue.back().parents = {"missing"};
    rejects([&] { (void)Generator::compile(catalogue); }, "unknown theme parent rejected");
    catalogue = small_catalogue_recipe();
    catalogue.catalogue.back().palette.rock = static_cast<Material>(10);
    rejects([&] { (void)Generator::compile(catalogue); }, "reserved material in a theme palette rejected");
    catalogue = small_catalogue_recipe();
    catalogue.limits.max_themes = catalogue.catalogue.size() - 1;
    rejects([&] { (void)Generator::compile(catalogue); }, "theme catalogue capacity cannot truncate definitions");

    auto decorated = decorated_recipe(Candidate::Strata);
    decorated.strokes.push_back(decorated.strokes.front());
    rejects([&] { (void)Generator::compile(decorated); }, "duplicate brush identity rejected");
    decorated = decorated_recipe(Candidate::Strata);
    decorated.paths.push_back(decorated.paths.front());
    rejects([&] { (void)Generator::compile(decorated); }, "duplicate path identity rejected");
    decorated = decorated_recipe(Candidate::Strata);
    decorated.overrides.push_back(decorated.overrides.front());
    rejects([&] { (void)Generator::compile(decorated); }, "duplicate override identity rejected");
    decorated = decorated_recipe(Candidate::Strata);
    decorated.strokes.front().points.front().x = std::numeric_limits<double>::infinity();
    rejects([&] { (void)Generator::compile(decorated); }, "nonfinite brush point rejected");
    decorated = decorated_recipe(Candidate::Strata);
    decorated.strokes.front().radius = 0.0;
    rejects([&] { (void)Generator::compile(decorated); }, "zero brush radius rejected");
    decorated = decorated_recipe(Candidate::Strata);
    // Exercise both sides of the byte boundary on the guide, outside the glass inlay.
    for (auto material : {Material::SandCast, Material::BoilerScale}) {
        decorated.paths.front().material = material;
        require(Generator::compile(decorated)->sample(-32, -64) == material,
                "guide preserves the authored material across the byte boundary");
    }
    decorated.paths.front().material = static_cast<Material>(cybersand::kMaterialDefinitions.size());
    rejects([&] { (void)Generator::compile(decorated); }, "invalid guide material rejected");
    decorated = decorated_recipe(Candidate::Strata);
    decorated.overrides.front().bounds.width = 0;
    rejects([&] { (void)Generator::compile(decorated); }, "empty hard override bounds rejected");
    decorated = decorated_recipe(Candidate::Strata);
    decorated.overrides.front().parameters = {{static_cast<Parameter>(255), 0.0}};
    rejects([&] { (void)Generator::compile(decorated); }, "unknown parameter hook rejected");
    decorated = decorated_recipe(Candidate::Strata);
    decorated.overrides.front().parameters = {{Parameter::DistrictSize, 64.0}};
    rejects([&] { (void)Generator::compile(decorated); },
            "spatial hard overrides cannot change the shared global route-grid topology");
    decorated = decorated_recipe(Candidate::Strata);
    decorated.strokes.front().parameters = {{Parameter::DistrictSize, 64.0}};
    rejects([&] { (void)Generator::compile(decorated); },
            "brushes cannot change the shared global route-grid topology");
    catalogue = small_catalogue_recipe();
    catalogue.catalogue.back().parameters = {{Parameter::DistrictSize, 64.0}};
    rejects([&] { (void)Generator::compile(catalogue); },
            "themes cannot change the shared global route-grid topology");

    constexpr std::array<std::size_t Limits::*, 5> limits{
        &Limits::max_strokes, &Limits::max_paths, &Limits::max_overrides,
        &Limits::max_modules, &Limits::max_points_per_path};
    for (const auto member : limits) {
        decorated = decorated_recipe(Candidate::Strata);
        decorated.limits.*member = member == &Limits::max_points_per_path ? 1U : 0U;
        rejects([&] { (void)Generator::compile(decorated); }, "authoring capacity cannot silently truncate inputs");
    }

    Recipe modules;
    modules.modules = {instance("first", "vault", {0, 0, 32, 32}),
                       instance("second", "vault", {0, 0, 32, 32})};
    modules.modules[0].after = {"second"};
    modules.modules[1].after = {"first"};
    rejects([&] { (void)Generator::compile(modules); }, "module dependency cycle rejected");
    modules.modules[0].after.clear();
    modules.modules[1].after = {"missing"};
    rejects([&] { (void)Generator::compile(modules); }, "unknown module dependency rejected");
    modules.modules[1].after.clear();
    modules.modules[1].id = "first";
    rejects([&] { (void)Generator::compile(modules); }, "duplicate module instance rejected");
    modules.modules.resize(1);
    modules.modules[0].module = "missing";
    rejects([&] { (void)Generator::compile(modules); }, "unavailable module rejected");
    modules.modules[0].module = "vault";
    modules.modules[0].version = 400;
    rejects([&] { (void)Generator::compile(modules); }, "unsupported module version rejected");
}

void registry_refusals_and_coordinate_domain() {
    ModuleRegistry registry;
    add_sampler(registry, "once", [](const ModuleContext&, Material) { return Material::Metal; });
    rejects([&] { add_sampler(registry, "once", [](const ModuleContext&, Material) { return Material::Glass; }); },
            "duplicate module factories rejected");
    rejects([&] { (void)registry.find("missing", 1); }, "missing module lookup rejected");
    rejects([&] { (void)registry.find("once", 2); }, "module version mismatch rejected");
    ModuleFactory no_factory;
    no_factory.id = "missing-prepare";
    rejects([&] { registry.add(no_factory); }, "empty module factory rejected");
    rejects([&] { add_sampler(registry, "", [](const ModuleContext&, Material) { return Material::Metal; }); },
            "empty module identity rejected");
    rejects([&] { add_sampler(registry, "free", [](const ModuleContext&, Material) { return Material::Metal; }, 0); },
            "zero declared module cost rejected");

    ModuleFactory null_factory;
    null_factory.id = "null";
    null_factory.prepare = [](const ModuleInstance&, std::uint64_t) -> std::shared_ptr<const FeatureSampler> {
        return {};
    };
    registry.add(std::move(null_factory));
    Recipe bad;
    bad.modules.push_back(instance("null-instance", "null", {0, 0, 32, 32}));
    rejects([&] { (void)Generator::compile(bad, registry); }, "null prepared sampler rejected");

    Recipe recipe;
    recipe.chunk_size = 32;
    const auto generator = Generator::compile(recipe);
    rejects([&] { (void)generator->sample(kCoordinateLimit + 1, 0); },
            "unsupported large positive coordinate fails explicitly");
    rejects([&] { (void)generator->sample(-kCoordinateLimit - 1, 0); },
            "unsupported large negative coordinate fails explicitly");
    rejects([&] { (void)generator->begin({std::numeric_limits<std::int64_t>::max(), 0}); },
            "overflowing chunk origin is rejected before arithmetic or allocation");
    rejects([&] { (void)generator->begin({std::numeric_limits<std::int64_t>::min(), 0}); },
            "negative overflowing chunk origin is rejected before arithmetic or allocation");
    const auto negative_edge = generator->generate({-kCoordinateLimit / 32, 0});
    const auto positive_edge = generator->generate({kCoordinateLimit / 32 - 1, 0});
    require(negative_edge.state == ResultState::Ready && positive_edge.state == ResultState::Ready,
            "complete chunks within the documented exact geometry domain remain supported");
    Recipe outside;
    HardOverride override;
    override.id = "out-of-range";
    override.bounds = {kCoordinateLimit, 0, 2, 2};
    override.material = Material::Metal;
    outside.overrides.push_back(override);
    rejects([&] { (void)Generator::compile(outside); }, "out-of-range authored rectangle rejected");
}

void architectural_legacy_receipts() {
    // Captured from accepted ac0d9fb944cb5a81369d03c0c3bc5eab50ab6742 before
    // editing native sources, on Linux x86_64/libstdc++ with its C++11 ABI.
    // All material hashes and schema-1 fingerprints are portable oracles.
    // Existing schema-2/3 SpatialGraph fingerprints include sizeof-derived
    // preparation bytes; their literals therefore belong to the captured ABI.
    // Other ABIs require the architecture workflow's strict comparison against
    // an independently built, immutable baseline on that same platform. Never
    // replace those receipt checks with a cross-platform material-only test.
#if defined(__linux__) && defined(__GLIBCXX__) && defined(__x86_64__) && \
    defined(_GLIBCXX_USE_CXX11_ABI) && _GLIBCXX_USE_CXX11_ABI == 1
    constexpr bool captured_receipt_abi = sizeof(void*) == 8;
#else
    constexpr bool captured_receipt_abi = false;
#endif
    constexpr std::array<std::array<std::uint64_t, 2>, 3> fingerprints{{
        {{UINT64_C(0xe172f9ab15c2613f), UINT64_C(0xcd58e7db5c96e158)}},
        {{UINT64_C(0x43644f82d5207e65), UINT64_C(0xd7a067a6fd8a82ca)}},
        {{UINT64_C(0xd8e300cab007581b), UINT64_C(0xe86dd96298d0c7ac)}}
    }};
    constexpr std::array<std::array<std::uint64_t, 4>, 2> materials{{
        {{UINT64_C(0x8c156fab4401f727), UINT64_C(0x82f477b9a18ffd6f), UINT64_C(0xace786d140321e3b), UINT64_C(0x1c12a376053439df)}},
        {{UINT64_C(0xf22216e99aab7376), UINT64_C(0x1e87c43a5b43c2db), UINT64_C(0xd12088c2f3e4117b), UINT64_C(0xf2e7764351482c24)}}
    }};
    constexpr std::array names{"arcology", "vault"};
    constexpr std::array chunks{ChunkCoord{-1, -1}, ChunkCoord{0, -1}, ChunkCoord{-1, 0}, ChunkCoord{0, 0}};
    for (std::uint32_t schema = 1; schema <= 3; ++schema) for (std::size_t m = 0; m < names.size(); ++m) {
        Recipe recipe;
        recipe.schema = schema; recipe.seed = 123456; recipe.chunk_size = 64;
        recipe.candidate = Candidate::DistrictGrammar;
        recipe.parameters.room_size = 32; recipe.parameters.district_size = 128;
        recipe.modules.push_back(instance("legacy-building", names[m], {-96, -96, 192, 192}));
        const auto generator = Generator::compile(recipe);
        if (schema == kSchemaVersion || captured_receipt_abi)
            require(generator->fingerprint() == fingerprints[schema - 1][m],
                "legacy schema and v1 module fingerprint unchanged on the captured ABI");
        for (std::size_t c = 0; c < chunks.size(); ++c) {
            const auto result = generator->generate(chunks[c]);
            require(result.state == ResultState::Ready && result.content_hash == materials[m][c],
                "legacy schema and v1 module signed-chunk raster unchanged");
        }
    }
    if (!captured_receipt_abi)
        std::cout << "Legacy schema-2/3 receipt oracle: requires independent same-platform baseline; "
                     "Linux/libstdc++ literals do not apply to this ABI. All 24 material hashes and schema-1 receipts remain checked.\n";
    Recipe recipe;
    recipe.candidate = Candidate::DistrictGrammar; recipe.chunk_size = 64;
    const auto legacy = Generator::compile(recipe);
    recipe.schema = kArchitecturalSchemaVersion;
    const auto current = Generator::compile(recipe);
    require(recipe_algorithm_version(recipe.schema) == 5 && current->fingerprint() != legacy->fingerprint(),
        "explicit architectural algorithm has a separate receipt identity");
    same_cells(legacy->generate({-1, -1}), current->generate({-1, -1}),
        "schema 4 defaults preserve derived District openings and automatic tunnel raster");
}

Recipe architectural_recipe() {
    Recipe recipe;
    recipe.schema = kArchitecturalSchemaVersion;
    recipe.seed = 72; recipe.chunk_size = 64;
    recipe.candidate = Candidate::DistrictGrammar;
    recipe.parameters.district_size = 128;
    recipe.parameters.room_size = 32;
    recipe.parameters.wall_thickness = 3;
    recipe.architecture.automatic_tunnels = false;
    recipe.architecture.door_width = 7;
    recipe.themes.weights = {{"industrial", 1}};
    recipe.parameters.detail = 0;
    return recipe;
}

void architectural_tunnels_paths_and_context() {
    auto recipe = architectural_recipe();
    auto registry = ModuleRegistry::builtins();
    add_sampler(registry, "solid", [](const ModuleContext&, Material) { return Material::Metal; });
    recipe.modules.push_back(instance("solid-test-canvas", "solid", {-256, -256, 512, 512}));
    FieldNode route; route.id = "route-context"; route.kind = FieldKind::Context; route.context = "route";
    recipe.fields.push_back(route);
    const auto disabled = Generator::compile(recipe, registry);
    recipe.architecture.automatic_tunnels = true;
    const auto enabled = Generator::compile(recipe, registry);
    std::size_t removed = 0;
    constexpr std::array chunks{ChunkCoord{-1, -1}, ChunkCoord{0, -1}, ChunkCoord{-1, 0}, ChunkCoord{0, 0}};
    for (const auto chunk : chunks) {
        const auto off = disabled->generate(chunk, "field:route-context");
        const auto on = enabled->generate(chunk, "field:route-context");
        require(off.state == ResultState::Ready && on.state == ResultState::Ready, "architectural tunnel proposals complete");
        for (std::size_t cell_index = 0; cell_index < off.cells.size(); ++cell_index) {
            require(off.cells[cell_index] == Material::Metal && off.diagnostics[cell_index] == 0,
                "tunnel-off preserves module material and never advertises disabled route context");
            if (on.cells[cell_index] != off.cells[cell_index]) {
                ++removed;
                require(on.cells[cell_index] == Material::Empty && on.diagnostics[cell_index] == 1,
                    "only the automatic macro-network stage removes test-canvas material");
                const auto x = chunk.x * 64 + static_cast<std::int64_t>(cell_index % 64);
                const auto y = chunk.y * 64 + static_cast<std::int64_t>(cell_index / 64);
                const auto trace = enabled->explain(x, y);
                require(std::any_of(trace.contributions.begin(), trace.contributions.end(), [](const auto& c) {
                    return c.stage == "candidate_route" && c.id == "macro-network";
                }), "tunnel-on differences have actual native macro-network provenance");
                const auto off_trace = disabled->explain(x, y);
                require(std::none_of(off_trace.contributions.begin(), off_trace.contributions.end(), [](const auto& c) {
                    return c.stage == "candidate_route";
                }), "disabled network has no carving receipt");
            }
        }
    }
    require(removed > 200, "automatic tunnel control visibly affects a bounded signed-coordinate canvas");
    recipe.architecture.automatic_tunnels = false;
    GuidePath path; path.id = "authored-empty-route"; path.points = {{-120, -32}, {120, -32}}; path.width = 6;
    recipe.paths.push_back(path);
    GuidePath painted; painted.id = "authored-material-route"; painted.points = {{-32, -120}, {-32, 120}};
    painted.width = 4; painted.material = Material::Copper; painted.priority = 1; recipe.paths.push_back(painted);
    auto guided = Generator::compile(recipe, registry);
    require(guided->sample(-80, -32) == Material::Empty && guided->sample(-32, -80) == Material::Copper,
        "tunnel-off preserves both explicit carved and material guide paths");
    HardOverride block; block.id = "owner-block"; block.bounds = {-81, -33, 3, 3}; block.material = Material::StainedGlass;
    recipe.overrides.push_back(block);
    require(Generator::compile(recipe, registry)->sample(-80, -32) == Material::StainedGlass,
        "hard material authority remains later than explicit routes");
    recipe.candidate = Candidate::Strata;
    recipe.modules.clear(); recipe.paths.clear(); recipe.overrides.clear();
    recipe.parameters.surface_y = -256; recipe.parameters.relief = 0;
    recipe.parameters.feature_scale = 16; recipe.parameters.warp = 0;
    recipe.parameters.cave_threshold = .5; recipe.parameters.fluid_level = 1000000;
    const auto strata_off = Generator::compile(recipe, registry);
    recipe.architecture.automatic_tunnels = true;
    const auto strata_on = Generator::compile(recipe, registry);
    std::size_t cave_empty = 0, cave_solid = 0;
    for (const auto chunk : chunks) {
        const auto off = strata_off->generate(chunk), on = strata_on->generate(chunk);
        same_cells(off, on, "automatic network toggle does not modify real Strata cave generation");
        for (const auto material : off.cells) {
            if (material == Material::Empty) ++cave_empty;
            else ++cave_solid;
        }
    }
    require(cave_empty > 100 && cave_solid > 100,
        "Strata independence uses actual mixed cave output, without a masking replacement module");
}

void architectural_district_doors_and_validation() {
    auto recipe = architectural_recipe();
    const auto open = Generator::compile(recipe);
    recipe.architecture.automatic_doors = false;
    const auto closed = Generator::compile(recipe);
    std::size_t apertures = 0;
    for (std::int64_t y = 0; y < 32; ++y) {
        if (open->sample(0, y) == Material::Empty) ++apertures;
        require(closed->sample(0, y) != Material::Empty, "doors-off closes the entire District wall");
        require(open->sample(0, y) == open->sample(-32, y - 32), "District doorway has consistent signed world ownership");
    }
    require(apertures == 7, "District configured doorway is exactly seven cells wide");
    require(open->sample(10, 10) == closed->sample(10, 10), "door toggle preserves unrelated room interior");
    require(open->fingerprint() != closed->fingerprint() && !closed->accepts(open->generate({0, 0})),
        "door changes invalidate stale native proposal receipts");
    for (const auto width : {1U, 27U, 65U}) {
        auto bad = recipe; bad.architecture.door_width = width;
        rejects([&] { (void)Generator::compile(bad); }, "invalid District aperture geometry rejected");
    }
    auto bad = recipe; bad.architecture.version = 2;
    rejects([&] { (void)Generator::compile(bad); }, "unknown architectural controls version rejected");
    bad = recipe; bad.schema = kHierarchySchemaVersion;
    rejects([&] { (void)Generator::compile(bad); }, "legacy recipe cannot silently acquire new controls");
    bad = recipe; bad.parameters.room_size = 31.5;
    rejects([&] { (void)Generator::compile(bad); }, "new architectural fixed dimensions are integer cells");
    bad = recipe; bad.parameters.wall_thickness = 12; bad.parameters.room_size = 16;
    rejects([&] { (void)Generator::compile(bad); }, "walls cannot consume entire room interior");
    bad = recipe; HardOverride hard; hard.id = "torn-room"; hard.bounds = {0, 0, 64, 64};
    hard.parameters = {{Parameter::RoomSize, 24}}; bad.overrides.push_back(hard);
    rejects([&] { (void)Generator::compile(bad); }, "new geometry cannot change per cell through candidate overrides");
    recipe.architecture.automatic_doors = true; recipe.architecture.door_width = 26;
    require(Generator::compile(recipe)->sample(0, 3) == Material::Empty, "largest fitting aperture accepted");
}

void architectural_vault_controls() {
    auto recipe = architectural_recipe(); recipe.candidate = Candidate::Strata;
    auto module = instance("service", "vault", {-64, -64, 128, 128}); module.version = 2;
    module.parameters = {{"cell_size", 32}, {"wall", 2}, {"door_width", 7},
        {"wall_material", static_cast<double>(Material::SteelPlate)}, {"accent_material", static_cast<double>(Material::Copper)}};
    recipe.modules.push_back(module);
    const auto open = Generator::compile(recipe);
    recipe.architecture.automatic_doors = false;
    const auto closed = Generator::compile(recipe);
    require(closed->recipe().modules.front().parameters.at("automatic_doors") == 0,
        "Vault v2 inherits and records global door default");
    std::size_t opening = 0, changed = 0;
    for (std::int64_t y = -64; y < 64; ++y) {
        if (open->sample(-64, y) == Material::Empty) ++opening;
        require(closed->sample(-64, y) == Material::SteelPlate, "doors-off closes the exterior Vault maze entrance");
        for (std::int64_t x = -64; x < 64; ++x) {
            const auto a = open->sample(x, y), b = closed->sample(x, y);
            if (a != b) {
                ++changed;
                require(a == Material::Empty && b == Material::SteelPlate,
                    "Vault door change replaces only maze apertures with structural material");
            }
        }
    }
    require(opening == 7 && changed > 100, "Vault v2 produces exact seven-cell doors throughout its maze");
    recipe.modules[0].parameters["automatic_doors"] = 1;
    require(Generator::compile(recipe)->generate({0, 0}).cells == open->generate({0, 0}).cells,
        "explicit module door setting overrides inherited default");
    recipe.modules[0].parameters["door_width"] = 2;
    const auto narrow = Generator::compile(recipe);
    opening = 0;
    for (std::int64_t y = -64; y < 64; ++y) if (narrow->sample(-64, y) == Material::Empty) ++opening;
    require(opening == 2, "minimum Vault v2 opening is two cells rather than rounded away");
    for (const auto& [key, value] : std::map<std::string, double>{{"cell_size", 15}, {"door_width", 29},
            {"automatic_doors", .5}, {"wall_material", 0}}) {
        auto bad = recipe; bad.modules[0].parameters[key] = value;
        rejects([&] { (void)Generator::compile(bad); }, "invalid Vault dimension/control/static material rejected");
    }
    auto bad = recipe; bad.modules[0].version = 1;
    rejects([&] { (void)Generator::compile(bad); }, "Vault v1 rejects new parameters instead of reinterpreting them");
    bad = recipe; bad.schema = kHierarchySchemaVersion; bad.architecture = {};
    rejects([&] { (void)Generator::compile(bad); }, "Vault v2 requires explicit schema 4");
}

void architectural_arcology_apertures_and_jobs() {
    auto recipe = architectural_recipe(); recipe.candidate = Candidate::Strata;
    auto module = instance("habitation", "arcology", {-96, -64, 192, 128}); module.version = 2;
    module.parameters = {{"bay_width", 32}, {"floor_height", 48}, {"wall", 3}, {"shaft_width", 10}, {"door_width", 8}};
    recipe.modules.push_back(module);
    const auto open = Generator::compile(recipe);
    recipe.modules[0].parameters["automatic_windows"] = 0;
    const auto no_windows = Generator::compile(recipe);
    require(open->sample(-96, -54) == Material::DarkGlass && no_windows->sample(-96, -54) == Material::ReinforcedConcrete,
        "Arcology facade window glass becomes structural wall");
    require(open->sample(-96, -31) == Material::Empty && no_windows->sample(-96, -31) == Material::ReinforcedConcrete,
        "Arcology empty facade window apertures close with windows-off");
    require(open->sample(-64, -54) == Material::DarkGlass && no_windows->sample(-64, -54) == Material::IndustrialBrick,
        "repeating bay windows visibly close without relying on map perimeter");
    require(open->sample(-64, -26) == Material::Empty && no_windows->sample(-64, -26) == Material::Empty,
        "window toggle preserves independently enabled bay doorways");
    recipe.architecture.automatic_doors = false;
    const auto solid = Generator::compile(recipe);
    require(solid->sample(-64, -26) == Material::IndustrialBrick, "doors-off closes the separate bay doorway");
    for (std::int64_t y = -61; y < -16; ++y)
        require(solid->sample(-64, y) == Material::IndustrialBrick, "windows and doors off form a continuous bay wall");
    for (const auto& generator : {open, no_windows, solid}) {
        require(generator->sample(-5, -64) == Material::Empty && generator->sample(4, -64) == Material::Empty &&
            generator->sample(-6, -64) != Material::Empty && generator->sample(5, -64) != Material::Empty,
            "aperture controls preserve exact ten-cell service shaft independently");
        require(generator->sample(-70, -16) == Material::SteelGrating, "aperture controls preserve floor geometry");
    }
    recipe.modules[0].parameters["shaft_width"] = 0;
    require(Generator::compile(recipe)->sample(0, -64) == Material::SteelGrating,
        "zero shaft width explicitly closes service shaft independently");
    for (const auto& [key, value] : std::map<std::string, double>{{"bay_width", 12}, {"floor_height", 12},
            {"wall", 16}, {"shaft_width", 65}, {"door_width", 43}, {"automatic_windows", .5}, {"floor_material", 3}}) {
        auto bad = recipe; bad.modules[0].parameters[key] = value;
        if (key == "bay_width") bad.modules[0].parameters["wall"] = 6;
        rejects([&] { (void)Generator::compile(bad); }, "invalid Arcology dimension/control/static material rejected");
    }
    auto short_floor = recipe;
    short_floor.modules[0].parameters["floor_height"] = 20;
    require(Generator::compile(short_floor)->sample(-64, -54) == Material::IndustrialBrick,
        "short floors remain available with windows explicitly disabled");
    short_floor.modules[0].parameters["automatic_windows"] = 1;
    rejects([&] { (void)Generator::compile(short_floor); },
        "windows-on refuses a floor lacking visible window clearance instead of silently omitting windows");
    short_floor.modules[0].parameters["floor_height"] = 21;
    require(Generator::compile(short_floor)->sample(-64, -59) == Material::DarkGlass,
        "minimum fitting window band retains real glass and an independent aperture");
    const auto reference = open->generate({-1, -1});
    auto sliced = open->begin({-1, -1});
    while (sliced->state() == ResultState::Pending) (void)sliced->advance(17);
    require(sliced->result().receipt_hash == reference.receipt_hash, "versioned modules retain work-slice deterministic receipts");
    auto concurrent = std::async(std::launch::async, [open] { return open->generate({-1, -1}); });
    (void)open->generate({0, 0});
    require(concurrent.get().receipt_hash == reference.receipt_hash, "versioned modules retain worker/request-order determinism");
    auto cancelled = open->begin({0, 0}); (void)cancelled->advance(13); cancelled->cancel();
    require(cancelled->state() == ResultState::Cancelled && cancelled->result().cells.empty() && cancelled->result().receipt_hash == 0,
        "cancelled versioned generation publishes no partial raster");
    recipe.limits.max_operations_per_chunk = 1;
    auto exhausted = Generator::compile(recipe)->begin({0, 0});
    require(exhausted->state() == ResultState::Failed && exhausted->completed_cells() == 0 && exhausted->result().cells.empty(),
        "schema 4 rejects exhausted native work budget before raster publication");
}


void independent_architectural_algorithms() {
    std::set<std::vector<Material>> unique;
    for (const std::string id : {"terraced", "hex_hive", "arcade"}) {
        Recipe recipe;
        recipe.schema = kArchitecturalSchemaVersion;
        recipe.candidate = Candidate::Strata;
        recipe.parameters.surface_y = -100;
        recipe.chunk_size = 64;
        recipe.seed = 19177;
        auto module = instance("algorithm", id, {0, 0, 256, 256});
        module.version = 1;
        module.parameters = {{"bay_width", 64}, {"floor_height", 48}, {"wall", 3},
            {"door_width", 10}, {"shaft_width", 0}, {"automatic_doors", 1},
            {"automatic_windows", 1}, {"wall_material", 58}, {"floor_material", 70},
            {"window_material", 121}, {"accent_material", 66}};
        recipe.modules.push_back(module);
        const auto generator = Generator::compile(recipe);
        std::vector<Material> signature;
        for (const auto coord : {ChunkCoord{0, 0}, ChunkCoord{1, 0}, ChunkCoord{0, 1}}) {
            const auto ready = generator->generate(coord);
            require(ready.state == ResultState::Ready, id + " raster ready");
            signature.insert(signature.end(), ready.cells.begin(), ready.cells.end());
            auto job = generator->begin(coord);
            while (job->state() == ResultState::Pending) (void)job->advance(23);
            same_cells(job->result(), ready, id + " chunk slicing deterministic");
        }
        unique.insert(std::move(signature));
        auto off = recipe;
        off.modules[0].parameters["automatic_doors"] = 0;
        off.modules[0].parameters["automatic_windows"] = 0;
        const auto closed = Generator::compile(off);
        require(closed->generate({0, 0}).state == ResultState::Ready,
            id + " independent aperture switches remain valid");
        auto invalid = recipe; invalid.schema = kHierarchySchemaVersion;
        rejects([&] { (void)Generator::compile(invalid); },
            id + " requires explicit schema-4 opt-in");
        invalid = recipe; invalid.modules[0].parameters["wall_material"] = 3;
        rejects([&] { (void)Generator::compile(invalid); },
            id + " rejects non-structural wall materials");
    }
    require(unique.size() == 3,
        "terraced, hex_hive and arcade generate distinct native material geometry");
}


// A byte-order-defined digest of native material IDs, independent of C++ ABI.
void append_material_digest(std::uint64_t& hash, const std::vector<Material>& cells) {
    for (const auto material : cells) {
        const auto value = static_cast<std::uint16_t>(material);
        for (unsigned byte = 0; byte < 2; ++byte) {
            hash ^= (value >> (8 * byte)) & 255U;
            hash *= UINT64_C(1099511628211);
        }
    }
}

std::uint64_t material_digest(const std::vector<Material>& cells) {
    std::uint64_t hash = UINT64_C(14695981039346656037);
    append_material_digest(hash, cells);
    return hash;
}

void classic_architectural_genteks() {
    const std::array<std::string,80> ids{"trestle","stacked_arcade","flying_buttress","sawtooth_gallery","cantilever_spine","rib_vault",
        "nested_arcade","suspended_deck","bowstring_truss","diamond_truss","portal_frame","ladder_bridge",
        "stepped_aqueduct","split_pier","cable_gallery","clerestory_hall","mushroom_deck","zigzag_bridge",
        "scalloped_vault","lattice_tower","offset_arcade","bridgehouse","forked_gantry","buttress_wall",
        "fan_truss","pratt_truss","vierendeel_frame","suspension_pylon","harp_bridge","double_cantilever",
        "stepped_buttress","colonnade","basilica","crenellated_bridge","pointed_arcade","inverted_arch",
        "hourglass_pier","tripod_frame","chevron_hall","hanging_arcade","shelf_stack","staggered_balcony",
        "monopod_tower","wedge_gallery","crown_bridge","zigzag_pier","drum_vault","pyramidal_frame",
        "warren_truss","kingpost_frame","queenpost_frame","lenticular_bridge","radial_stay_bridge","twin_mast_bridge",
        "a_frame_hall","butterfly_hall","ziggurat_arcade","corbel_arcade","chain_vault","ring_pier",
        "folded_plate_hall","space_frame","crossbeam_stack","yoke_bridge","lantern_tower","spine_arcade",
        "cascade_terrace","inverted_trestle","cranked_beam","barrel_arcade","buttress_crown","triptych_arcade",
        "megatruss_station", "seeded_typology_megablock", "metabolist_spine", "interlaced_viaduct", "rosework_gatehouse", "interlock_brutalism", "suspended_arcology",
        "cathedral_megaframe"};
    std::set<std::vector<Material>> unique;
    std::uint64_t parent_materials = UINT64_C(14695981039346656037);
    std::size_t catalog_index = 0;
    for (const auto& id : ids) {
        Recipe recipe; recipe.schema=kArchitecturalSchemaVersion; recipe.candidate=Candidate::Strata;
        recipe.parameters.surface_y=-100; recipe.chunk_size=64; recipe.seed=271828;
        auto module=instance("classic",id,{0,0,256,256}); module.version=1;
        module.parameters={{"bay_width",96},{"floor_height",80},{"wall",3},{"door_width",10},
            {"shaft_width",0},{"automatic_doors",1},{"automatic_windows",1},
            {"wall_material",62},{"floor_material",66},{"window_material",121},{"accent_material",114}};
        recipe.modules.push_back(module);
        const auto generator=Generator::compile(recipe);
        std::vector<Material> signature; std::size_t occupied=0;
        for (const auto coord : {ChunkCoord{0,0},ChunkCoord{1,0},ChunkCoord{0,1},ChunkCoord{1,1}}) {
            const auto ready=generator->generate(coord);
            require(ready.state==ResultState::Ready,id+" classic raster ready");
            occupied+=static_cast<std::size_t>(std::count_if(ready.cells.begin(),ready.cells.end(),
                [](Material m){return m!=Material::Empty;}));
            signature.insert(signature.end(),ready.cells.begin(),ready.cells.end());
            auto job=generator->begin(coord); while(job->state()==ResultState::Pending)(void)job->advance(31);
            same_cells(job->result(),ready,id+" classic slicing deterministic");
            require(job->result().receipt_hash == ready.receipt_hash,
                id+" classic slicing preserves receipts");
            if (catalog_index < 72) append_material_digest(parent_materials, ready.cells);
        }
        require(occupied>512 && occupied<4*64*64-512,id+" has structure and negative space");
        unique.insert(std::move(signature));
        auto invalid=recipe; invalid.schema=kHierarchySchemaVersion;
        rejects([&]{(void)Generator::compile(invalid);},id+" requires schema 4");
        invalid=recipe; invalid.modules[0].version=2;
        rejects([&]{(void)Generator::compile(invalid);},id+" is v1 only");
        ++catalog_index;
    }
    require(unique.size()==ids.size(),"eighty classic and showcase Genteks produce distinct native geometry");
    // Independently captured before/after the six reviewed support/window repairs.
    // FNV-1a over the 72 material streams in catalogue/chunk order, uint16 LE.
    // Historical 615828b2 was 0x4a92810d575d9201; repaired #624 e27ff757 was
    // 0x05f6a65ee35bd721. Both retained receipts remain unchanged. The 66 other
    // CLASSIC streams still match e27 exactly; see classic-review-repair-oracle.json.
    require(parent_materials == UINT64_C(0xe0aec65cb4c2b5f1),
        "all seventy-two CLASSIC material fixtures match the reviewed repair oracle");
}

// Focused showcase contracts use the real Generator, never a second rasterizer.
Recipe cathedral_recipe() {
    Recipe recipe;
    recipe.schema = kArchitecturalSchemaVersion;
    recipe.candidate = Candidate::Strata;
    recipe.parameters.surface_y = -100;
    recipe.chunk_size = 64;
    recipe.seed = 271828;
    recipe.architecture.automatic_tunnels = false;
    auto module = instance("cathedral-showcase", "cathedral_megaframe", {0, 0, 512, 512});
    module.version = 1;
    module.parameters = {{"bay_width", 96}, {"floor_height", 80}, {"wall", 3},
        {"door_width", 10}, {"shaft_width", 0}, {"automatic_doors", 1},
        {"automatic_windows", 1}, {"wall_material", 62}, {"floor_material", 66},
        {"window_material", 121}, {"accent_material", 114}};
    recipe.modules.push_back(module);
    return recipe;
}

std::vector<Material> architectural_raster(const Recipe& recipe) {
    const auto generator = Generator::compile(recipe);
    const auto& bounds = recipe.modules[0].bounds;
    const auto width = static_cast<std::int32_t>(bounds.width);
    const auto height = static_cast<std::int32_t>(bounds.height);
    const auto size = recipe.chunk_size;
    require(bounds.x % size == 0 && bounds.y % size == 0 && width % size == 0 && height % size == 0,
        "test raster bounds are exact native chunk unions");
    std::vector<Material> raster(static_cast<std::size_t>(width) * static_cast<std::size_t>(height));
    for (std::int32_t cy = 0; cy < height / size; ++cy) {
        for (std::int32_t cx = 0; cx < width / size; ++cx) {
            const auto chunk = generator->generate({bounds.x / size + cx, bounds.y / size + cy});
            require(chunk.state == ResultState::Ready, "Cathedral native raster chunk completes");
            for (std::int32_t y = 0; y < size; ++y) {
                const auto source = chunk.cells.begin() + static_cast<std::ptrdiff_t>(y * size);
                const auto destination = raster.begin() + static_cast<std::ptrdiff_t>((cy * size + y) * width + cx * size);
                std::copy_n(source, size, destination);
            }
        }
    }
    return raster;
}

std::size_t material_difference(const std::vector<Material>& a, const std::vector<Material>& b) {
    require(a.size() == b.size(), "material comparison has equal extents");
    std::size_t changed = 0;
    for (std::size_t i = 0; i < a.size(); ++i) changed += a[i] != b[i] ? 1U : 0U;
    return changed;
}

// Four-neighbour flood fill of material readback, with a bounded inspection box.
// It deliberately knows no arch equation, seed bits or sampler predicates.
std::vector<std::uint8_t> architectural_component(const std::vector<Material>& raster,
        std::int32_t width, std::int32_t sx, std::int32_t sy,
        std::int32_t min_x, std::int32_t min_y, std::int32_t max_x, std::int32_t max_y,
        bool occupied) {
    std::vector<std::uint8_t> visited(raster.size());
    const auto admissible = [&](std::int32_t x, std::int32_t y) {
        return x >= min_x && x <= max_x && y >= min_y && y <= max_y &&
            (raster.at(static_cast<std::size_t>(y * width + x)) != Material::Empty) == occupied;
    };
    require(admissible(sx, sy), "architectural component starts on the requested material class");
    std::vector<std::pair<std::int32_t, std::int32_t>> pending{{sx, sy}};
    visited[static_cast<std::size_t>(sy * width + sx)] = 1;
    while (!pending.empty()) {
        const auto [x, y] = pending.back();
        pending.pop_back();
        for (const auto& [dx, dy] : std::array<std::pair<std::int32_t, std::int32_t>, 4>{{
                {-1, 0}, {1, 0}, {0, -1}, {0, 1}}}) {
            const auto nx = x + dx, ny = y + dy;
            if (!admissible(nx, ny)) continue;
            const auto at = static_cast<std::size_t>(ny * width + nx);
            if (visited[at]) continue;
            visited[at] = 1;
            pending.emplace_back(nx, ny);
        }
    }
    return visited;
}

std::vector<std::pair<std::int32_t, std::int32_t>> architectural_runs(
        const std::vector<Material>& raster, std::int32_t width,
        std::int32_t y, std::int32_t begin, std::int32_t end, bool occupied) {
    std::vector<std::pair<std::int32_t, std::int32_t>> runs;
    for (auto x = begin; x < end;) {
        if ((raster.at(static_cast<std::size_t>(y * width + x)) != Material::Empty) != occupied) {
            ++x;
            continue;
        }
        const auto start = x++;
        while (x < end && (raster.at(static_cast<std::size_t>(y * width + x)) != Material::Empty) == occupied) ++x;
        runs.emplace_back(start, x);
    }
    return runs;
}

void cathedral_megaframe_structure(const std::vector<Material>& raster) {
    constexpr std::int32_t width = 512, bay = 96, level = 80, wall = 3;
    constexpr std::int32_t span = 4 * bay, height = 3 * level;
    constexpr std::int32_t mass = 2 * wall + bay / 32;
    constexpr std::int32_t left_pier = bay / 2 + mass / 2, right_pier = span - left_pier;
    const auto at = [&](std::int32_t x, std::int32_t y) {
        return raster.at(static_cast<std::size_t>(y * width + x));
    };

    // Exclude the clerestory sill and bottom floor: neither can act as a
    // shortcut joining two otherwise disconnected halves of the primary arch.
    const auto frame = architectural_component(raster, width, left_pier, 7 * level / 4,
        bay / 2 - wall, level / 2 + 2, 7 * bay / 2 + wall, 7 * level / 4 + wall, true);
    require(frame[static_cast<std::size_t>(7 * level / 4 * width + right_pier)] != 0,
        "Cathedral principal arch itself joins both primary piers without the floor or clerestory sill");
    std::size_t vertical_seams = 0, horizontal_seams = 0;
    for (std::int32_t x = 64; x < span; x += 64) {
        bool crosses = false;
        for (std::int32_t y = level / 2 + 2; y <= 7 * level / 4 + wall; ++y)
            crosses |= frame[static_cast<std::size_t>(y * width + x - 1)] && frame[static_cast<std::size_t>(y * width + x)];
        vertical_seams += crosses ? 1U : 0U;
    }
    for (std::int32_t y = 64; y < 7 * level / 4 + wall; y += 64) {
        bool crosses = false;
        for (std::int32_t x = bay / 2; x <= 7 * bay / 2; ++x)
            crosses |= frame[static_cast<std::size_t>((y - 1) * width + x)] && frame[static_cast<std::size_t>(y * width + x)];
        horizontal_seams += crosses ? 1U : 0U;
    }
    require(vertical_seams >= 4 && horizontal_seams >= 2,
        "Cathedral primary frame is materially continuous across native chunks in both axes");
    for (const auto x : {left_pier, right_pier}) {
        for (std::int32_t y = 0; y < 2 * height; ++y)
            require(at(x, y) != Material::Empty,
                "Cathedral primary pier retains a continuous load path across stacked supercells");
    }

    // The central protected nave contains a full empty rectangle as well as
    // a much larger connected empty chamber. This catches accidental slabs.
    std::size_t nave_rectangle = 0;
    for (std::int32_t y = 3 * level / 2; y < height - wall; ++y) {
        for (std::int32_t x = 7 * bay / 4; x < 9 * bay / 4; ++x) {
            require(at(x, y) == Material::Empty, "Cathedral central monumental nave remains empty");
            ++nave_rectangle;
        }
    }
    const auto nave = architectural_component(raster, width, 2 * bay, 5 * level / 2,
        0, 0, span - 1, height - 1, false);
    const auto nave_area = static_cast<std::size_t>(std::count(nave.begin(), nave.end(), std::uint8_t{1}));
    require(nave_area > static_cast<std::size_t>(2 * bay * level),
        "Cathedral central connected void occupies at least two base-bay/storey areas");

    // Inspect independent output rhythms: the large nave run, lower half-bay
    // openings, and short balustrade posts. These are measured pixel runs,
    // rather than assertions that merely recalculate the drawing equation.
    const auto primary_runs = architectural_runs(raster, width, 7 * level / 4, bay / 2, 7 * bay / 2, false);
    std::int32_t primary_opening = 0;
    for (const auto& [begin, end] : primary_runs)
        if (begin <= 2 * bay && end > 2 * bay) primary_opening = end - begin;
    auto secondary_runs = architectural_runs(raster, width, 11 * level / 4, bay / 2, 3 * bay / 2, false);
    // A narrow separation beside the intermediate rib is a slit, not an
    // arcade opening. The clearance threshold is fixed before measurement.
    std::erase_if(secondary_runs, [](const auto& run) { return run.second - run.first < bay / 6; });
    const auto tertiary_runs = architectural_runs(raster, width, 2 * level - level / 16, bay + wall, 3 * bay / 2 - wall, true);
    require(secondary_runs.size() == 2, "Cathedral side aisle contains two distinct subordinate arcade openings");
    require(tertiary_runs.size() >= 3, "Cathedral gallery has several independent tertiary posts within one side bay");
    std::int32_t secondary_opening = 0, tertiary_member = 0;
    for (const auto& [begin, end] : secondary_runs) secondary_opening = std::max(secondary_opening, end - begin);
    for (const auto& [begin, end] : tertiary_runs) tertiary_member = std::max(tertiary_member, end - begin);
    require(primary_opening >= 3 * secondary_opening && secondary_opening >= 4 * tertiary_member,
        "Cathedral output contains clearly separated monumental, arcade and tertiary structural scales");
    const auto secondary_pitch = (secondary_runs[1].first + secondary_runs[1].second -
        secondary_runs[0].first - secondary_runs[0].second) / 2;
    const auto tertiary_pitch = (tertiary_runs[1].first + tertiary_runs[1].second -
        tertiary_runs[0].first - tertiary_runs[0].second) / 2;
    require(secondary_pitch >= bay / 3 && secondary_pitch <= 2 * bay / 3 &&
            tertiary_pitch >= bay / 12 && tertiary_pitch <= bay / 6 && secondary_pitch >= 3 * tertiary_pitch,
        "Cathedral independently measured secondary and tertiary cadences differ from the four-bay superframe");
    std::cout << "Cathedral measured structure: nave=" << nave_area << " empty cells, protected rectangle="
              << nave_rectangle << "; spans=" << primary_opening << '/' << secondary_opening << '/' << tertiary_member
              << "; rhythms=" << span << '/' << secondary_pitch << '/' << tertiary_pitch
              << "; native seams=" << vertical_seams << '+' << horizontal_seams << '\n';
}

void cathedral_megaframe_extreme_aspects() {
    for (const auto& [bay, level] : std::array<std::pair<std::int32_t, std::int32_t>, 3>{{{22, 256}, {256, 22}, {256, 256}}}) {
        auto recipe = cathedral_recipe();
        recipe.modules[0].bounds = {0, 0, 1024, 1024};
        recipe.modules[0].parameters["bay_width"] = bay;
        recipe.modules[0].parameters["floor_height"] = level;
        recipe.modules[0].parameters["wall"] = 1;
        recipe.modules[0].parameters["door_width"] = 2;
        const auto generator = Generator::compile(recipe);
        const auto width = 4 * bay, spring = 7 * level / 4, mass = 2 + bay / 32;
        const auto left = bay / 2 + mass / 2, right = width - left;
        std::vector<Material> frame(static_cast<std::size_t>(width * (spring + 2)), Material::Empty);
        for (std::int32_t y = level / 2; y <= spring + 1; ++y) {
            for (std::int32_t x = bay / 2 - 1; x <= 7 * bay / 2 + 1; ++x) {
                const auto material = generator->sample(x, y);
                // The independent datum is deck material 66; removing it
                // prevents a clerestory sill from hiding a broken arch.
                if (material != static_cast<Material>(66)) frame[static_cast<std::size_t>(y * width + x)] = material;
            }
        }
        const auto connected = architectural_component(frame, width, left, spring,
            bay / 2 - 1, level / 2, 7 * bay / 2 + 1, spring + 1, true);
        require(connected[static_cast<std::size_t>(spring * width + right)] != 0,
            "Cathedral primary arch stays connected at extreme valid bay/floor aspect ratio " +
                std::to_string(bay) + "/" + std::to_string(level));
        require(connected[static_cast<std::size_t>((level / 2) * width + 2 * bay)] != 0,
            "Cathedral apex remains attached at extreme valid bay/floor aspect ratio");
    }
}

void cathedral_megaframe_contracts() {
    const auto initial_assertions = assertions;
    const auto recipe = cathedral_recipe();
    const auto reference = architectural_raster(recipe);
    cathedral_megaframe_structure(reference);
    cathedral_megaframe_extreme_aspects();
    const auto repeated = architectural_raster(recipe);
    require(reference == repeated, "Cathedral same seed replays every native material byte");
    require(material_digest(reference) == material_digest(repeated), "Cathedral repeated material hashes agree");

    std::set<std::uint64_t> seed_hashes;
    std::cout << "Cathedral seed material hashes:\n";
    for (const std::uint64_t seed : {UINT64_C(271828), UINT64_C(314159), UINT64_C(161803), UINT64_C(57721)}) {
        auto varied = recipe;
        varied.seed = seed;
        const auto raster = seed == recipe.seed ? reference : architectural_raster(varied);
        if (seed != recipe.seed) cathedral_megaframe_structure(raster);
        const auto hash = material_digest(raster);
        seed_hashes.insert(hash);
        std::cout << "  " << seed << "=0x" << std::hex << hash << std::dec << '\n';
    }
    std::cout << '\n';
    require(seed_hashes.size() >= 3, "Cathedral at least three selected seeds change native architectural geometry");

    auto no_windows = recipe;
    no_windows.modules[0].parameters["automatic_windows"] = 0;
    const auto opaque = architectural_raster(no_windows);
    const auto glazing = static_cast<Material>(121);
    std::size_t glazed_cells = 0;
    for (std::size_t i = 0; i < reference.size(); ++i) {
        if (reference[i] == glazing) {
            ++glazed_cells;
            require(opaque[i] != Material::Empty && opaque[i] != glazing,
                "Cathedral disabled clerestory glazing becomes solid architectural infill");
        } else {
            require(reference[i] == opaque[i], "Cathedral window toggle preserves every non-glazing cell");
        }
        require((reference[i] == Material::Empty) == (opaque[i] == Material::Empty),
            "Cathedral windows preserve structural occupancy and apertures");
    }
    require(glazed_cells > 64 && glazed_cells < reference.size() / 8,
        "Cathedral meaningful clerestory glazing stays a minority of the map");
    require(std::count(opaque.begin(), opaque.end(), glazing) == 0,
        "Cathedral windows-off removes all glazing cleanly");

    auto no_doors = recipe;
    no_doors.modules[0].parameters["automatic_doors"] = 0;
    const auto closed = architectural_raster(no_doors);
    std::size_t portal_cells = 0;
    for (std::size_t i = 0; i < reference.size(); ++i) {
        if (reference[i] != closed[i]) {
            ++portal_cells;
            require(reference[i] == Material::Empty && closed[i] != Material::Empty,
                "Cathedral portal control opens real empty passages in structural material");
        }
    }
    require(portal_cells > 32, "Cathedral portal control changes visible native openings");

    std::cout << "Cathedral control deltas: windows=" << glazed_cells << " doors=" << portal_cells;
    for (const auto& [control, value] : std::array<std::pair<const char*, double>, 2>{{
            {"bay_width", 64}, {"floor_height", 112}}}) {
        auto varied = recipe;
        varied.modules[0].parameters[control] = value;
        const auto raster = architectural_raster(varied);
        const auto changed = material_difference(reference, raster);
        require(changed > 1024, std::string("Cathedral ") + control + " changes substantial structural geometry");
        std::cout << ' ' << control << '=' << changed;
    }
    auto thin = recipe, heavy = recipe;
    thin.modules[0].parameters["wall"] = 1;
    heavy.modules[0].parameters["wall"] = 5;
    const auto thin_raster = architectural_raster(thin), heavy_raster = architectural_raster(heavy);
    const auto thin_empty = std::count(thin_raster.begin(), thin_raster.end(), Material::Empty);
    const auto heavy_empty = std::count(heavy_raster.begin(), heavy_raster.end(), Material::Empty);
    require(thin_empty > heavy_empty + 512, "Cathedral wall thickness visibly increases structural mass");
    require(heavy_empty > static_cast<std::ptrdiff_t>(heavy_raster.size() / 3),
        "Cathedral heavy structure retains substantial negative space");
    std::cout << " wall=" << material_difference(thin_raster, heavy_raster) << '\n';

    // A whole signed map crosses native chunk seams in both axes. A fresh
    // compiler receives the reverse request order and must preserve receipts.
    auto signed_recipe = recipe;
    signed_recipe.modules[0].bounds = {-512, -512, 512, 512};
    const auto signed_generator = Generator::compile(signed_recipe);
    const auto reverse_generator = Generator::compile(signed_recipe);
    std::vector<ChunkResult> signed_chunks;
    for (std::int64_t y = -8; y < 0; ++y) for (std::int64_t x = -8; x < 0; ++x)
        signed_chunks.push_back(signed_generator->generate({x, y}));
    for (std::size_t i = signed_chunks.size(); i-- > 0;) {
        const auto& expected = signed_chunks[i];
        const auto reversed = reverse_generator->generate(expected.chunk);
        same_cells(reversed, expected, "Cathedral negative-coordinate reverse chunk order");
        require(reversed.receipt_hash == expected.receipt_hash &&
                reversed.fingerprint == expected.fingerprint && reversed.operations == expected.operations,
            "Cathedral reversed chunk requests preserve content, work and receipt identity");
    }
    const auto translated = architectural_raster(signed_recipe);
    require(translated == reference, "Cathedral signed world origin preserves module-local architectural identity");
    for (const auto coord : {ChunkCoord{-8, -8}, ChunkCoord{-7, -6}, ChunkCoord{-3, -2}}) {
        const auto expected = signed_generator->generate(coord);
        for (const std::uint64_t slice : {UINT64_C(1), UINT64_C(17), UINT64_C(113)}) {
            auto job = signed_generator->begin(coord);
            while (job->state() == ResultState::Pending) (void)job->advance(slice);
            same_cells(job->result(), expected, "Cathedral tiny/uneven work slicing");
            require(job->result().receipt_hash == expected.receipt_hash,
                "Cathedral tiny/uneven work slices preserve native receipts");
        }
    }
    auto partitioned = signed_recipe;
    partitioned.chunk_size = 32;
    require(architectural_raster(partitioned) == translated,
        "Cathedral native chunk partition changes preserve every signed-origin cell");

    auto minimum = recipe;
    minimum.modules[0].parameters["bay_width"] = 46;
    minimum.modules[0].parameters["floor_height"] = 46;
    minimum.modules[0].parameters["wall"] = 5;
    const auto minimum_raster = architectural_raster(minimum);
    const auto minimum_empty = std::count(minimum_raster.begin(), minimum_raster.end(), Material::Empty);
    require(minimum_empty > static_cast<std::ptrdiff_t>(minimum_raster.size() / 4) &&
            minimum_empty < static_cast<std::ptrdiff_t>(3 * minimum_raster.size() / 4),
        "Cathedral exact minimum dimensions retain substantial structure and negative space");
    for (const auto key : {"bay_width", "floor_height"}) {
        auto too_small = minimum;
        too_small.modules[0].parameters[key] = 45;
        rejects([&] { (void)Generator::compile(too_small); },
            "Cathedral explicitly refuses dimensions below the architectural clearance limit");
    }

    for (const std::uint32_t schema : {1U, 2U, 3U}) {
        auto invalid = recipe;
        invalid.schema = schema;
        rejects([&] { (void)Generator::compile(invalid); }, "Cathedral requires schema 4 for every older schema");
    }
    for (const std::uint32_t version : {0U, 2U, 3U}) {
        auto invalid = recipe;
        invalid.modules[0].version = version;
        rejects([&] { (void)Generator::compile(invalid); }, "Cathedral rejects every unregistered version");
    }
    std::cout << "PASS Cathedral contracts: " << assertions - initial_assertions << " assertions\n";
}

void viaduct_parent_material_identity() {
    // Independent baseline captured from parent 615828b28337f85e4663e03ba479616db4ddf764.
    constexpr std::array<std::array<std::uint64_t, 4>, 2> expected{{
        {{UINT64_C(0x99d38c071ab1c5bd), UINT64_C(0x609c254385957a6f), UINT64_C(0x1f2696e040c72885), UINT64_C(0x8c7f930d8b33bfdf)}},
        {{UINT64_C(0xb2fece129d3a4da9), UINT64_C(0xde0437c86b5648bb), UINT64_C(0x06411fedeff25491), UINT64_C(0xf02bb9369d9fad5f)}}
    }};
    constexpr std::array coords{ChunkCoord{-2, -2}, ChunkCoord{-1, -2}, ChunkCoord{0, -1}, ChunkCoord{1, 0}};
    for (std::uint32_t version = 1; version <= 2; ++version) {
        Recipe recipe;
        recipe.schema = kArchitecturalSchemaVersion;
        recipe.candidate = Candidate::Strata;
        recipe.seed = 19177;
        recipe.chunk_size = 64;
        recipe.parameters.surface_y = -100;
        auto module = instance("algorithm", "arcade", {-128, -128, 256, 256});
        module.version = version;
        module.parameters = {{"bay_width", 64}, {"floor_height", 48}, {"wall", 3},
            {"door_width", 10}, {"shaft_width", 0}, {"automatic_doors", 1},
            {"automatic_windows", 1}, {"wall_material", 58}, {"floor_material", 70},
            {"window_material", 121}, {"accent_material", 66}};
        recipe.modules.push_back(module);
        const auto generator = Generator::compile(recipe);
        for (std::size_t c = 0; c < coords.size(); ++c) {
            const auto result = generator->generate(coords[c]);
            require(result.state == ResultState::Ready && result.content_hash == expected[version - 1][c],
                "Viaduct v1/v2 preserve parent signed-chunk material hashes");
        }
    }
}

Recipe classic_contact_recipe(const std::string& module, std::int64_t bay,
        std::int64_t floor, std::int64_t wall, std::int64_t x, std::int64_t y,
        bool windows = false) {
    Recipe recipe;
    recipe.schema = kArchitecturalSchemaVersion;
    recipe.seed = 271828;
    recipe.chunk_size = 64;
    recipe.parameters.surface_y = -100;
    recipe.architecture.automatic_tunnels = false;
    auto m = instance("contact", module, {x, y, 3 * bay, 3 * floor});
    m.parameters = {{"bay_width", static_cast<double>(bay)},
        {"floor_height", static_cast<double>(floor)}, {"wall", static_cast<double>(wall)},
        {"door_width", 2}, {"shaft_width", 0}, {"automatic_windows", windows ? 1 : 0},
        {"wall_material", static_cast<double>(Material::ReinforcedConcrete)},
        {"floor_material", static_cast<double>(Material::SteelGrating)},
        {"accent_material", static_cast<double>(Material::CeramicTile)},
        {"window_material", static_cast<double>(Material::FrostedGlass)}};
    recipe.modules.push_back(m);
    return recipe;
}

void classic_rib_vault_contacts() {
    struct Dimensions { std::int64_t bay, floor, wall; bool has_window_space; };
    constexpr std::array<Dimensions, 8> dimensions{{
        {32, 128, 1, true}, {33, 127, 1, true}, {16, 256, 1, true}, {35, 129, 2, true},
        {37, 131, 3, true}, {80, 80, 3, true}, {48, 160, 5, true},
        {16, 16, 5, false}}}; // Admitted low floor has base < apex and no glazing clearance.
    constexpr std::array<std::array<std::int64_t, 2>, 3> origins{{
        {0, 0}, {-137, 211}, {157, -193}}};
    for (const auto& [bay, floor, wall, has_window_space] : dimensions) {
        std::vector<Material> canonical;
        for (const auto& [ox, oy] : origins) {
            const auto recipe = classic_contact_recipe("rib_vault", bay, floor, wall, ox, oy);
            const auto generator = Generator::compile(recipe);
            auto glazed_recipe = recipe;
            glazed_recipe.modules[0].parameters["automatic_windows"] = 1;
            const auto glazed = Generator::compile(glazed_recipe);
            std::vector<Material> cells;
            bool repeats = true, window_control = true, valid_roles = true;
            std::size_t occupied = 0, ribs = 0, windows = 0;
            for (std::int64_t y = 0; y < floor; ++y) {
                for (std::int64_t x = 0; x < bay; ++x) {
                    const auto material = generator->sample(ox + x, oy + y);
                    cells.push_back(material);
                    occupied += material != Material::Empty;
                    ribs += material == Material::CeramicTile;
                    valid_roles = valid_roles && (material == Material::Empty ||
                        material == Material::ReinforcedConcrete ||
                        material == Material::SteelGrating || material == Material::CeramicTile);
                    for (const auto& [dx, dy] : {std::pair{bay, INT64_C(0)},
                            std::pair{INT64_C(0), floor}, std::pair{bay, floor}})
                        repeats = repeats && generator->sample(ox + x + dx, oy + y + dy) == material;
                    const auto with_window = glazed->sample(ox + x, oy + y);
                    windows += with_window == Material::FrostedGlass;
                    window_control = window_control && (with_window == material ||
                        (material == Material::Empty && with_window == Material::FrostedGlass));
                }
            }
            const auto context = "rib_vault " + std::to_string(bay) + "x" +
                std::to_string(floor) + " wall " + std::to_string(wall);
            require(occupied > 0 && occupied < cells.size() && ribs > 0 && valid_roles,
                context + " retains structural ribs and negative space without glazing");
            require(repeats, context + " repeats exactly across horizontal and vertical bay seams");
            require(window_control && (has_window_space ? windows > 0 : windows == 0),
                context + " windows preserve structural ribs and only glaze empty cells");
            if (canonical.empty()) canonical = cells;
            else require(cells == canonical, context + " is invariant under signed bounds translation");

            // Flood from the bottom deck using face contacts only. An isolated
            // three-cell rib fragment must fail even if its diagonal neighbours exist.
            const auto deck = static_cast<std::size_t>((floor - 1) * bay);
            require(cells[deck] == Material::SteelGrating, context + " has its complete lower deck");
            std::vector<bool> visited(cells.size(), false);
            std::vector<std::size_t> pending{deck};
            visited[deck] = true;
            std::size_t reached = 0;
            while (!pending.empty()) {
                const auto index = pending.back(); pending.pop_back(); ++reached;
                const auto x = static_cast<std::int64_t>(index) % bay;
                const auto y = static_cast<std::int64_t>(index) / bay;
                for (const auto& [dx, dy] : {std::pair{-1, 0}, std::pair{1, 0},
                        std::pair{0, -1}, std::pair{0, 1}}) {
                    const auto nx = x + dx, ny = y + dy;
                    if (nx < 0 || nx >= bay || ny < 0 || ny >= floor) continue;
                    const auto next = static_cast<std::size_t>(ny * bay + nx);
                    if (!visited[next] && cells[next] != Material::Empty) {
                        visited[next] = true; pending.push_back(next);
                    }
                }
            }
            require(reached == occupied,
                context + " joins every rib and both side supports to the deck by face contacts");
        }
    }

    // These byte-order-independent material hashes were captured from the
    // unchanged 615828b source before repairing steep-rib rasterization.
    constexpr std::array<std::uint64_t, 2> original_hashes{
        UINT64_C(5546347903326514805), UINT64_C(154095329138458469)};
    for (std::size_t windows = 0; windows < original_hashes.size(); ++windows) {
        const auto baseline = Generator::compile(classic_contact_recipe(
            "rib_vault", 80, 80, 3, 0, 0, windows != 0));
        std::uint64_t hash = UINT64_C(14695981039346656037);
        for (std::int64_t y = 0; y < 80; ++y) for (std::int64_t x = 0; x < 80; ++x) {
            const auto material = static_cast<std::uint16_t>(baseline->sample(x, y));
            hash = (hash ^ (material & 255U)) * UINT64_C(1099511628211);
            hash = (hash ^ (material >> 8U)) * UINT64_C(1099511628211);
        }
        require(hash == original_hashes[windows],
            "rib_vault shipped 80x80 wall-3 output is unchanged with windows off/on");
    }
    for (const bool windows : {false, true}) {
        auto recipe = classic_contact_recipe("rib_vault", 32, 128, 1, -137, 211, windows);
        const auto uncut = Generator::compile(recipe);
        recipe.modules[0].parameters["shaft_width"] = 8;
        const auto cut = Generator::compile(recipe);
        const auto bounds = recipe.modules[0].bounds;
        const auto left = bounds.width / 2 - 4;
        bool shaft_clear = true, outside_unchanged = true;
        for (std::int64_t y = 0; y < bounds.height; ++y)
            for (std::int64_t x = 0; x < bounds.width; ++x) {
                const auto actual = cut->sample(bounds.x + x, bounds.y + y);
                if (x >= left && x < left + 8) shaft_clear = shaft_clear && actual == Material::Empty;
                else outside_unchanged = outside_unchanged &&
                    actual == uncut->sample(bounds.x + x, bounds.y + y);
            }
        require(shaft_clear && outside_unchanged,
            "rib_vault service shaft cuts ribs/windows without changing its exterior");
    }
}

void classic_suspended_deck_contacts() {
    constexpr std::array<std::array<std::int64_t, 3>, 3> dimensions{{
        {96, 72, 3}, {33, 127, 1}, {48, 128, 5}}};
    for (const auto& [bay, floor, wall] : dimensions) {
        for (const auto& [ox, oy] : {std::pair{0, 0}, std::pair{-137, 211}, std::pair{157, -193}}) {
            const auto generator = Generator::compile(classic_contact_recipe(
                "suspended_deck", bay, floor, wall, ox, oy));
            bool joined = true, open_bay = true;
            for (const auto& [dx, dy] : {std::pair{INT64_C(0), INT64_C(0)},
                    std::pair{bay, floor}}) {
                for (const auto quarter : {bay / 4, 3 * bay / 4}) {
                    for (auto x = quarter - wall; x <= quarter + wall; ++x) {
                        joined = joined && generator->sample(ox + dx + x, oy + dy + wall - 1) == Material::SteelGrating;
                        joined = joined && generator->sample(ox + dx + x, oy + dy + wall) == Material::CeramicTile;
                        for (auto y = wall; y <= floor / 2; ++y)
                            joined = joined && generator->sample(ox + dx + x, oy + dy + y) != Material::Empty;
                    }
                }
                open_bay = open_bay && generator->sample(ox + dx + bay / 2, oy + dy + wall) == Material::Empty;
            }
            require(joined && open_bay,
                "suspended_deck joins both full-width hangers to their carrier and lower deck, preserving the open bay");
        }
    }
}

void classic_reviewed_support_contacts() {
    constexpr std::array<std::array<std::int64_t, 3>, 8> dimensions{{
        {96, 88, 3}, {48, 64, 2}, {112, 96, 4}, {32, 128, 1},
        {256, 16, 1}, {16, 256, 1}, {33, 127, 1}, {48, 160, 5}}};
    for (const std::string module : {"ring_pier", "tripod_frame", "cascade_terrace", "scalloped_vault"}) {
        for (const auto& [bay, floor, wall] : dimensions) {
            std::vector<Material> canonical;
            for (const auto& [ox, oy] : {std::pair{0, 0}, std::pair{-137, 211}}) {
                const auto generator = Generator::compile(classic_contact_recipe(module, bay, floor, wall, ox, oy));
                // Two complete vertical and horizontal repeats expose transfer
                // gaps that a connected single decorative motif would conceal.
                const auto width = 2 * bay, height = 2 * floor;
                std::vector<Material> cells;
                std::size_t occupied = 0;
                bool repeats = true;
                for (std::int64_t y = 0; y < height; ++y) for (std::int64_t x = 0; x < width; ++x) {
                    const auto value = generator->sample(ox + x, oy + y);
                    cells.push_back(value);
                    occupied += value != Material::Empty;
                    repeats = repeats && value == generator->sample(ox + x % bay, oy + y % floor);
                }
                const auto context = module + " " + std::to_string(bay) + "x" + std::to_string(floor) + " wall " + std::to_string(wall);
                require(repeats, context + " preserves exact repeated support geometry");
                if (canonical.empty()) canonical = cells;
                else require(cells == canonical, context + " preserves signed-origin translation");
                require(occupied > 0 && occupied < cells.size(), context + " retains both structure and open space");
                std::vector<bool> visited(cells.size(), false);
                const auto first = static_cast<std::size_t>(std::find_if(cells.begin(), cells.end(),
                    [](Material value) { return value != Material::Empty; }) - cells.begin());
                std::vector<std::size_t> pending{first};
                visited[first] = true;
                std::size_t reached = 0;
                while (!pending.empty()) {
                    const auto index = pending.back(); pending.pop_back(); ++reached;
                    const auto x = static_cast<std::int64_t>(index) % width, y = static_cast<std::int64_t>(index) / width;
                    for (const auto& [dx, dy] : {std::pair{-1, 0}, std::pair{1, 0}, std::pair{0, -1}, std::pair{0, 1}}) {
                        const auto nx = x + dx, ny = y + dy;
                        if (nx < 0 || nx >= width || ny < 0 || ny >= height) continue;
                        const auto next = static_cast<std::size_t>(ny * width + nx);
                        if (!visited[next] && cells[next] != Material::Empty) {
                            visited[next] = true; pending.push_back(next);
                        }
                    }
                }
                require(reached == occupied, context + " joins all supports and successive tiers by face contacts");
                if (module == "ring_pier") {
                    require(generator->sample(ox + bay / 2, oy + floor / 2) == Material::Empty,
                        context + " preserves the diamond's open central void");
                    require(generator->sample(ox + bay / 2, oy + wall) != Material::Empty &&
                        generator->sample(ox + bay / 2, oy + floor - wall - 1) != Material::Empty,
                        context + " bears on both decks");
                }
            }
        }
    }

    // Glass must occupy a framed opening without replacing a pre-existing
    // structural pixel. Every pane boundary must meet a solid jamb/header/sill.
    for (const std::string module : {"suspended_deck", "buttress_wall"}) {
        for (const auto& [bay, floor, wall] : {dimensions[0], dimensions[1], dimensions[2], dimensions[3]}) {
            auto recipe = classic_contact_recipe(module, bay, floor, wall, -137, 211);
            const auto unglazed = Generator::compile(recipe);
            recipe.modules[0].parameters["automatic_windows"] = 1;
            const auto glazed = Generator::compile(recipe);
            bool structure_unchanged = true, framed = true;
            std::size_t glass = 0;
            for (std::int64_t y = 0; y < floor; ++y) for (std::int64_t x = 0; x < bay; ++x) {
                const auto before = unglazed->sample(-137 + x, 211 + y), after = glazed->sample(-137 + x, 211 + y);
                structure_unchanged = structure_unchanged && (before == Material::Empty || after == before);
                if (after != Material::FrostedGlass) continue;
                ++glass;
                for (const auto& [dx, dy] : {std::pair{-1, 0}, std::pair{1, 0}, std::pair{0, -1}, std::pair{0, 1}})
                    framed = framed && glazed->sample(-137 + x + dx, 211 + y + dy) != Material::Empty;
            }
            require(glass > 0 && structure_unchanged && framed,
                module + " keeps full pane openings framed without overlaying structural pillars");
        }
    }
}

void refined_architectural_details() {
    const auto module_at = [](const std::string& id, std::uint32_t version) {
        Recipe recipe;
        recipe.schema = kArchitecturalSchemaVersion;
        recipe.candidate = Candidate::Strata;
        recipe.parameters.surface_y = -100;
        recipe.chunk_size = 64;
        recipe.seed = 19177;
        auto m = instance("geometry", id, {0, 0, 256, 256});
        m.version = version;
        m.parameters = {{"bay_width", 64}, {"floor_height", 48}, {"wall", 3},
            {"door_width", 10}, {"shaft_width", 0}, {"automatic_doors", 1},
            {"automatic_windows", 1}, {"wall_material", 58}, {"floor_material", 65},
            {"window_material", 121}, {"accent_material", 65}};
        recipe.modules.push_back(m);
        return Generator::compile(recipe);
    };
    const auto terrace_old = module_at("terraced", 1), terrace_new = module_at("terraced", 2);
    require(terrace_old->sample(13, 200) == Material::RustedSteel &&
        terrace_new->sample(13, 200) == Material::FrostedGlass,
        "terraces v2 glazing fills the inner wall lip while v1 remains stable");
    const auto hive_old = module_at("hex_hive", 1), hive_new = module_at("hex_hive", 2);
    require(hive_old->sample(64, 10) == Material::RustedSteel &&
        hive_new->sample(64, 10) == Material::ReinforcedConcrete,
        "hive v2 removes the straight vertical accent pillar while v1 remains stable");
    require(hive_old->sample(57, 32) == Material::ReinforcedConcrete &&
        hive_new->sample(57, 32) == Material::RustedSteel,
        "hive v2 reinforcing accent follows its diagonal hex wall");
    const auto arcade_old = module_at("arcade", 1), arcade_new = module_at("arcade", 2);
    require(arcade_old->sample(0, 40) == Material::Empty &&
        arcade_old->sample(63, 40) == Material::Empty,
        "arcade v1 keeps its archived empty pier ports for generated-start compatibility");
    require(arcade_new->sample(0, 40) == Material::SteelPlate &&
        arcade_new->sample(63, 40) == Material::SteelPlate,
        "arcade v2 symmetric load-bearing pier-foot metal inlays");
    for (const auto& selected : {terrace_new, hive_new, arcade_new}) {
        const auto entire = selected->generate({0, 0});
        require(entire.state == ResultState::Ready, "refined algorithm completes a native chunk");
        auto sliced = selected->begin({0, 0});
        while (sliced->state() == ResultState::Pending) (void)sliced->advance(29);
        same_cells(sliced->result(), entire, "refined architectural geometry is slicing invariant");
    }
}

void strata_district_sampler_contract() {
    namespace sd = cybersand::generation::strata_district;
    constexpr std::array<Material,6> roles{Material::Empty,Material::ReinforcedConcrete,
        Material::SteelGrating,Material::NeonAmber,Material::FrostedGlass,Material::SteelPlate};
    std::set<std::uint64_t> fingerprints;
    for (unsigned family=0; family<6; ++family) {
        Recipe recipe;
        recipe.schema=kArchitecturalSchemaVersion;
        recipe.candidate=Candidate::Strata;
        recipe.parameters.surface_y=-100;
        recipe.chunk_size=64;
        recipe.seed=42001;
        recipe.architecture.automatic_tunnels=false;
        auto module=instance("strata-hierarchy","strata_district",{-128,64,512,512});
        module.version=1;
        module.parameters={{"family",static_cast<double>(family)},{"bay_width",64},{"floor_height",64},
            {"wall",3},{"density",2},{"variation",1}};
        recipe.modules.push_back(module);
        const auto generator=Generator::compile(recipe);
        const sd::Plan expected({512,512,64,64,3,2,static_cast<sd::Family>(family),42001,true});
        bool matched=true;
        for(int y=0;y<512;++y) for(int x=0;x<512;++x)
            matched=matched && generator->sample(-128+x,64+y)==roles[static_cast<std::size_t>(expected.sample(x,y))];
        require(matched,"registered strata district maps every role to exact native material");
        // Whole native region stays equal across chunk visitation order, fresh
        // preparation and caller mutation after immutable compilation.
        std::vector<ChunkResult> forward;
        for (int cy=1;cy<9;++cy) for (int cx=-2;cx<6;++cx)
            forward.push_back(generator->generate({cx,cy}));
        auto changed_recipe=recipe;
        const auto caller_owned=Generator::compile(changed_recipe);
        changed_recipe.modules[0].parameters["family"]=(family+1)%6;
        const auto repeat=Generator::compile(recipe);
        for (std::size_t k=forward.size();k-- >0;)
            same_cells(repeat->generate(forward[k].chunk),forward[k],
                       "prepared hierarchy exact with reversed chunk traversal");
        require(generator->recipe().modules[0].parameters.at("family")==family,
                "compiled hierarchy owns immutable parameter and lot inputs");
        const auto one=generator->generate({-2,1});
        same_cells(caller_owned->generate({-2,1}),one,
                   "caller parameter mutation cannot alter a prepared district");
        auto incremental=generator->begin({-2,1});
        while(incremental->state()==ResultState::Pending) (void)incremental->advance(137);
        same_cells(incremental->result(),one,"district native chunk slicing invariant");
        require(fingerprints.insert(one.content_hash).second,"six distinct registered family chunks");
        auto invalid=recipe;invalid.modules[0].parameters["density"]=4;
        rejects([&]{(void)Generator::compile(invalid);},"district rejects unbounded density");
        invalid=recipe;invalid.modules[0].bounds.width=513;
        rejects([&]{(void)Generator::compile(invalid);},"district rejects partial bay bounds");
        invalid=recipe;invalid.modules[0].parameters["wall_material"]=3;
        rejects([&]{(void)Generator::compile(invalid);},"district rejects nonstatic structural material");
        for (const auto& key : {"family","bay_width","floor_height","wall","density","variation"}) {
            invalid=recipe;invalid.modules[0].parameters[key]+=0.25;
            rejects([&]{(void)Generator::compile(invalid);},
                    std::string("district rejects fractional discrete control: ")+key);
        }
        invalid=recipe;invalid.modules[0].parameters["family"]=6;
        rejects([&]{(void)Generator::compile(invalid);},"district rejects unknown family");
        invalid=recipe;invalid.modules[0].version=2;
        rejects([&]{(void)Generator::compile(invalid);},"district rejects unavailable version");
        invalid=recipe;invalid.modules[0].bounds.height=513;
        rejects([&]{(void)Generator::compile(invalid);},"district refuses partial floor lattice");
        invalid=recipe;invalid.modules[0].parameters["floor_height"]=128;
        const auto tall=Generator::compile(invalid);
        const sd::Plan tall_expected({512,512,64,128,3,2,static_cast<sd::Family>(family),42001,true});
        bool tall_matched=true;
        for(int y=0;y<512;++y) for(int x=0;x<512;++x)
            tall_matched=tall_matched && tall->sample(-128+x,64+y)==roles[static_cast<std::size_t>(tall_expected.sample(x,y))];
        require(tall_matched,"independent whole-floor and bay dimensions preserve exact role mapping");
        invalid=recipe;invalid.schema=kHierarchySchemaVersion;
        rejects([&]{(void)Generator::compile(invalid);},"district is opt-in schema four only");
    }
}


} // namespace

int main() {
    try {
        deterministic_order_and_partition();
        candidates_seeds_and_compiled_ownership();
        normalized_themes_and_global_exclusions();
        brush_falloff_and_parameter_precedence();
        unchanged_theme_parameters_remain_exact();
        canonical_controls_and_hard_material_precedence();
        connected_guides_and_candidate_overrides();
        module_order_domain_and_preparation();
        macro_routes_survive_structure_modules();
        incremental_jobs_lifetimes_and_stale_results();
        module_failures_and_work_budget();
        validation_rejects_invalid_recipes_and_graphs();
        registry_refusals_and_coordinate_domain();
        architectural_legacy_receipts();
        architectural_tunnels_paths_and_context();
        architectural_district_doors_and_validation();
        architectural_vault_controls();
        architectural_arcology_apertures_and_jobs();
        independent_architectural_algorithms();
        classic_architectural_genteks();
        classic_rib_vault_contacts();
        classic_suspended_deck_contacts();
        classic_reviewed_support_contacts();
        cathedral_megaframe_contracts();
        viaduct_parent_material_identity();
        refined_architectural_details();
        strata_district_sampler_contract();
        std::cout << "PASS procedural generation: candidate/order/partition determinism, signed seams, "
                     "theme hierarchy/exclusions, broad/fine/hard controls, bounded modules, "
                     "incremental ownership/cancel/stale identity, invalid input and capacity controls; "
                     "schema4 architecture, independent tunnels/doors/windows, v1 receipts and v2 dimensions; "
                  << assertions << " assertions\n";
        return 0;
    } catch (const std::exception& error) {
        std::cerr << "FAIL procedural generation: " << error.what() << '\n';
        return 1;
    }
}
