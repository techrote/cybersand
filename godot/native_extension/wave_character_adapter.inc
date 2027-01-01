// WAVEFLOW RENAISSANCE II, included by cyber_native_cell_world.cpp in namespace godot.
// The Wave law of a running World: changed at once or by a ramp, shaped and blended,
// and what distance detail looks at. The World's owner calls all of it between ticks.

namespace {

// A whole law, read as Apply reads it. Throws with a readable reason.
[[nodiscard]] std::unique_ptr<cybersand::WorldConfig> read_wave_law(const Dictionary& options, bool ballistic) {
    if (!options.has("workbench_wave_flow") || options["workbench_wave_flow"].get_type() != Variant::BOOL)
        throw std::invalid_argument("a Wave law names every option, beginning with workbench_wave_flow");
    auto config = std::make_unique<cybersand::WorldConfig>();
    config->wave_flow.enabled = options["workbench_wave_flow"];
    config->ballistic_water.enabled = ballistic;
    apply_wave_options(options, true, *config);
    return config;
}

// `base` with its law replaced. Keys that are not part of a law stay as they were.
[[nodiscard]] Dictionary with_wave_law(const Dictionary& base, const cybersand::WaveFlowConfig& law) {
    Dictionary result = base.duplicate();
    for (const Variant& key : base.keys()) if (String(key).begins_with("workbench_wave_")) result.erase(key);
    const Dictionary written = wave_options_of(law);
    for (const Variant& key : written.keys()) result[key] = written[key];
    return result;
}

} // namespace

String CyberNativeCellWorld::retune_wave(const Dictionary& options) { return ramp_wave(options, 0); }

String CyberNativeCellWorld::ramp_wave(const Dictionary& options, std::int64_t ticks) try {
    if (structures_in_flight_ || mechanical_mutation_fenced()) return "a turn of the World is under way";
    if (!world_ || world_->has_failed()) return "the World has stopped and takes no further changes";
    if (ticks < 0 || ticks > 36'000) return "a ramp takes 0 to 36000 ticks";
    const auto& running = world_->config();
    if (!running.wave_flow.enabled || (options.has("workbench_wave_flow") && !static_cast<bool>(options["workbench_wave_flow"])))
        return "turning Wave Flow on or off needs a rebuilt World";
    const auto wanted = read_wave_law(options, running.ballistic_water.enabled);
    const auto& target = wanted->wave_flow;
    if (wanted->ballistic_water.enabled != running.ballistic_water.enabled ||
        static_cast<bool>(options.get("workbench_ballistic", running.ballistic_water.enabled)) != running.ballistic_water.enabled)
        return "turning Ballistic Water on or off needs a rebuilt World";
    const auto present = running.wave_flow;
    if (ticks > 0) {
        // Only the World itself knows what it admits. A small one is asked now, so a law
        // that could never be reached is refused before the first step towards it.
        // What a running World refuses for another reason is left to it, below.
        if (!target.enabled || (target.hybrid.enabled != 0) != (present.hybrid.enabled != 0)) ticks = 0;
        else {
            auto trial = std::make_unique<cybersand::WorldConfig>(running);
            trial->wave_flow = target;
            trial->worker_threads = 1;
            trial->maximum_chunk_count = trial->active_chunk_capacity = 16;
            trial->initial_chunk_reserve = 1;
            (void)std::make_unique<cybersand::World>(*trial);
        }
    }
    if (ticks == 0) {
        std::string why;
        if (!world_->retune_wave(target, &why)) return String(why.c_str());
        wave_ramp_.left = wave_ramp_.total = 0;
    } else {
        wave_ramp_.from = present;
        wave_ramp_.to = target;
        wave_ramp_.left = wave_ramp_.total = static_cast<std::int32_t>(ticks);
    }
    if (wave_ramp_.generation != liquid_policy_session_generation_) wave_ramp_.changes = 0;
    wave_ramp_.generation = liquid_policy_session_generation_;
    wave_ramp_.refusal.clear();
    ++wave_ramp_.changes;
    return {};
} catch (const std::exception& error) {
    return String(error.what());
} catch (...) {
    return "the Wave law could not be read";
}

void CyberNativeCellWorld::wave_law_before_tick() {
    auto& ramp = wave_ramp_;
    if (ramp.left == 0) return;
    if (ramp.generation != liquid_policy_session_generation_ || !world_) { ramp.left = 0; return; }
    --ramp.left;
    const auto done = static_cast<std::int64_t>(ramp.total - ramp.left) * 1000 / ramp.total;
    std::string why;
    // Both ends are admitted, but a point between them may break a rule that ties two
    // values together. The law then stays where it was for this tick.
    if (!world_->retune_wave(cybersand::blend_waves(ramp.from, ramp.to, static_cast<std::int32_t>(done)), &why) && ramp.left == 0)
        ramp.refusal = why;
}

bool CyberNativeCellWorld::wave_detail() const {
    return world_ && !structures_in_flight_ && world_->wave_flow_enabled() && world_->config().wave_flow.lod != 0;
}

bool CyberNativeCellWorld::set_wave_view(const PackedInt64Array& rects) {
    if (!world_ || structures_in_flight_ || world_->has_failed() || rects.size() % 4 != 0 ||
        rects.size() > static_cast<std::int64_t>(4 * cybersand::World::kMaximumWaveInterests)) return false;
    std::array<cybersand::RectI64, cybersand::World::kMaximumWaveInterests> view{};
    const auto count = static_cast<std::size_t>(rects.size() / 4);
    for (std::size_t i = 0; i < count; ++i) {
        const auto at = static_cast<std::int64_t>(4 * i);
        view[i] = {rects[at], rects[at + 1], rects[at + 2], rects[at + 3]};
    }
    return world_->set_wave_interests({view.data(), count});
}

PackedInt32Array CyberNativeCellWorld::get_wave_tiers() const {
    PackedInt32Array out;
    if (!world_ || structures_in_flight_ || !world_->wave_flow_enabled()) return out;
    const auto size = world_->config().chunk_size;
    for (std::int32_t y = 0; y < extent_.y; y += size) for (std::int32_t x = 0; x < extent_.x; x += size)
        if (const auto tier = world_->wave_tier(x, y); tier >= 0) { out.push_back(x); out.push_back(y); out.push_back(tier); }
    return out;
}

Dictionary CyberNativeCellWorld::shape_wave_options(const Dictionary& base, const Dictionary& character) try {
    cybersand::WaveCharacter wanted{};
    struct Direction { const char* name; std::int32_t cybersand::WaveCharacter::*member; };
    static constexpr Direction directions[] = {{"life", &cybersand::WaveCharacter::life}, {"flow", &cybersand::WaveCharacter::flow},
        {"spray", &cybersand::WaveCharacter::spray}, {"glug", &cybersand::WaveCharacter::glug}, {"rest", &cybersand::WaveCharacter::rest}};
    for (const Variant& key : character.keys()) {
        const auto* found = std::find_if(std::begin(directions), std::end(directions), [&](const Direction& each) { return String(key) == each.name; });
        if (found == std::end(directions) || character[key].get_type() != Variant::INT ||
            std::abs(static_cast<std::int64_t>(character[key])) > 100)
            throw std::invalid_argument("a Water character has life, flow, spray, glug and rest, each a whole number from -100 to 100");
        wanted.*(found->member) = static_cast<std::int32_t>(static_cast<std::int64_t>(character[key]));
    }
    return with_wave_law(base, cybersand::shape_wave(read_wave_law(base, base.get("workbench_ballistic", false))->wave_flow, wanted));
} catch (const std::exception& error) {
    UtilityFunctions::push_error(String("shape_wave_options: ") + error.what());
    return {};
}

Dictionary CyberNativeCellWorld::blend_wave_options(const Dictionary& from, const Dictionary& to, std::int64_t thousandths) try {
    if (thousandths < 0 || thousandths > 1000) throw std::invalid_argument("a blend lies between 0 and 1000");
    return with_wave_law(from, cybersand::blend_waves(read_wave_law(from, from.get("workbench_ballistic", false))->wave_flow,
        read_wave_law(to, to.get("workbench_ballistic", false))->wave_flow, static_cast<std::int32_t>(thousandths)));
} catch (const std::exception& error) {
    UtilityFunctions::push_error(String("blend_wave_options: ") + error.what());
    return {};
}

// The law that runs, as options, and what it is doing with its tiers and its ripples.
void CyberNativeCellWorld::wave_law_status(Dictionary& out) const {
    if (!world_->wave_flow_enabled()) return;
    const auto& law = world_->config().wave_flow;
    const auto wave = world_->wave_flow_diagnostics();
    out["law"] = wave_options_of(law);
    const bool current = wave_ramp_.generation == liquid_policy_session_generation_;
    Dictionary ramp;
    ramp["left"] = current ? wave_ramp_.left : 0;
    ramp["ticks"] = current ? wave_ramp_.total : 0;
    ramp["changes"] = static_cast<std::int64_t>(current ? wave_ramp_.changes : 0);
    ramp["refusal"] = current ? String(wave_ramp_.refusal.c_str()) : String();
    out["ramp"] = ramp;
    Dictionary detail;
    detail["enabled"] = law.lod != 0;
    detail["near"] = static_cast<std::int64_t>(wave.last_tier_chunks[0]);
    detail["coarse"] = static_cast<std::int64_t>(wave.last_tier_chunks[1]);
    detail["far"] = static_cast<std::int64_t>(wave.last_tier_chunks[2]);
    detail["promotions"] = static_cast<std::int64_t>(wave.tier_promotions);
    detail["demotions"] = static_cast<std::int64_t>(wave.tier_demotions);
    detail["lost_cells"] = static_cast<std::int64_t>(wave.crumbs);
    detail["limit_units"] = static_cast<std::int64_t>(wave.crumb_limit);
    detail["lost_units"] = static_cast<std::int64_t>(wave.crumb_units);
    detail["chunk_size"] = static_cast<std::int64_t>(world_->config().chunk_size);
    out["detail"] = detail;
    out["hushed_chunks"] = static_cast<std::int64_t>(wave.last_hushed_chunks);
    out["column_flow"] = static_cast<std::int64_t>(wave.last_column_flow);
}
