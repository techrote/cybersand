// Included in cyber_native_cell_world.cpp (CyberNativeCellWorld scope).
//
// Salva core cell coupling (2026-12-05). The particle liquids live in the
// Salva space; native cells only learn about them through this one bounded
// call, made by the World's owner thread between ticks with the latest
// completed particle observation. Each particle probes 8 cells just beyond its
// radius. Everything is a game-grade emulation with explicit budgets:
//   wet     Sand touched by particle Water becomes wet (Sand state_a 255):
//           it no longer slides sideways and is drawn darker.
//   erode   fast particle Water picks up the granular cell at its front and
//           drops it a few cells downstream (sediment transport).
//   absorb  native Water / Oil cells touching their particle liquid are
//           removed and reported per 2r bucket; the host turns every
//           cells_per_particle reported cells into one particle.
//   lava    particle Water touching Lava turns it to Stone, releases Steam and
//           reports the particle for removal.
//   fire    particle Water touching Fire puts it out (Steam).
//   ignite  particle Oil touching Fire or Lava is deposited back as native Oil
//           cells (with Fire) so native burning takes over; reported for removal.
namespace {
struct SalvaCouplingBudget {
    std::int64_t wet = 0, erode = 0, absorb = 0, lava = 0, fire = 0, ignite = 0;
};
constexpr std::uint16_t kSoaked = 255, kDamp = 160, kRewetBelow = 200;
constexpr std::array<std::array<int, 2>, 8> kSalvaProbe{{
    {{0, 1}}, {{1, 1}}, {{-1, 1}}, {{1, 0}}, {{-1, 0}}, {{0, -1}}, {{1, -1}}, {{-1, -1}}}};
}

Dictionary CyberNativeCellWorld::apply_salva_coupling(const PackedVector2Array& water_points,
        const PackedVector2Array& water_velocities, const PackedVector2Array& oil_points,
        const PackedVector2Array& oil_velocities, double radius, const Dictionary& params) try {
    Dictionary result;
    if (has_failed() || world_ == nullptr || !std::isfinite(radius) || radius <= 0.0 || radius > 32.0) return result;
    if (water_points.size() != water_velocities.size() || oil_points.size() != oil_velocities.size())
        throw std::invalid_argument("Salva coupling arrays differ in size");
    // Convergence-003: only state/contact observations and nominal Sand
    // relocation may run here. The exclusive HybridWater journal owns every
    // native/particle Water transfer. Refuse the old lossy mutation protocol.
    result["ok"] = false;
    result["code"] = "conservative_contract_required";
    if (!static_cast<bool>(params.get("conservative_contact_v1", false)) ||
        static_cast<bool>(params.get("absorb", true)) ||
        static_cast<bool>(params.get("lava", true)) ||
        static_cast<bool>(params.get("fire", true)) ||
        static_cast<bool>(params.get("ignite", true))) return result;
    const PackedVector2Array forbidden_deposits = params.get("deposit_water", PackedVector2Array());
    if (!forbidden_deposits.is_empty()) return result;
    if (water_points.size() > 16448 || oil_points.size() > 8192) {
        result["code"] = "contact_population_capacity";
        return result;
    }
    const auto started = std::chrono::steady_clock::now();
    const auto flag = [&params](const char* key, bool fallback) {
        const Variant value = params.get(key, fallback);
        return value.get_type() == Variant::BOOL ? static_cast<bool>(value) : fallback;
    };
    const auto number = [&params](const char* key, double fallback) {
        const Variant value = params.get(key, fallback);
        if (value.get_type() != Variant::FLOAT && value.get_type() != Variant::INT) return fallback;
        const auto converted = static_cast<double>(value);
        return std::isfinite(converted) ? converted : fallback;
    };
    const bool wet = flag("wet", true), erode = flag("erode", true), absorb = flag("absorb", true);
    const bool lava = flag("lava", true), fire = flag("fire", true), ignite = flag("ignite", true);
    const double erode_speed = std::max(1.0, number("erode_speed", 45.0));
    SalvaCouplingBudget budget{
        static_cast<std::int64_t>(std::clamp(number("wet_budget", 4096), 0.0, 4096.0)),
        static_cast<std::int64_t>(std::clamp(number("erode_budget", 384), 0.0, 384.0)),
        static_cast<std::int64_t>(number("absorb_budget", 4096)), static_cast<std::int64_t>(number("lava_budget", 64)),
        static_cast<std::int64_t>(number("fire_budget", 256)), static_cast<std::int64_t>(number("ignite_budget", 16))};
    const std::int64_t ignite_cells = static_cast<std::int64_t>(number("ignite_cells", 24));
    const auto width = static_cast<std::int64_t>(extent_.x), height = static_cast<std::int64_t>(extent_.y);
    const auto inside = [width, height](std::int64_t x, std::int64_t y) {
        return x >= 1 && y >= 1 && x < width - 1 && y < height - 1;
    };
    const auto bucket_size = std::max<std::int64_t>(1, static_cast<std::int64_t>(std::llround(2.0 * radius)));
    std::unordered_map<std::int64_t, std::int32_t> absorbed_water, absorbed_oil;
    const auto bucket_key = [bucket_size](std::int64_t x, std::int64_t y) {
        return (y / bucket_size) * 65536 + (x / bucket_size);
    };
    PackedVector2Array quenched, ignited;
    std::int64_t erode_fast = 0, erode_front = 0;
    std::int64_t wetted = 0, eroded = 0, absorbed_cells = 0, lava_cells = 0, fires = 0;
    std::uint32_t random = static_cast<std::uint32_t>(world_->tick_index() * 2654435761ULL) | 1U;
    const auto next_random = [&random]() { random ^= random << 13U; random ^= random >> 17U; random ^= random << 5U; return random; };
    const auto granular_movable = [](cybersand::Material material) {
        return cybersand::MaterialRules::supports_granular_load(material) &&
            !cybersand::MaterialRules::is_hard_surface(material) && material != cybersand::Material::Stone;
    };
    // Fills up to count Empty cells in growing rings around (x, y).
    const auto deposit = [this, &inside](std::int64_t x, std::int64_t y, cybersand::Material material, std::int64_t count) {
        std::int64_t placed = 0;
        for (std::int64_t ring = 0; ring <= 6 && placed < count; ++ring)
            for (std::int64_t dy = -ring; dy <= ring && placed < count; ++dy)
                for (std::int64_t dx = -ring; dx <= ring && placed < count; ++dx) {
                    if (std::max(std::abs(dx), std::abs(dy)) != ring || !inside(x + dx, y + dy)) continue;
                    if (world_->get(x + dx, y + dy) != cybersand::Material::Empty) continue;
                    world_->set(x + dx, y + dy, material);
                    ++placed;
                }
        return placed;
    };
    // Drying first: wet tiles untouched for soaked_ticks become damp, then
    // dry after damp_ticks more; at most 4 tile passes per call.
    const auto tick = world_->tick_index();
    const auto soaked_ticks = static_cast<std::uint64_t>(std::clamp(number("soaked_ticks", 120.0), 1.0, 1.0e6));
    const auto damp_ticks = static_cast<std::uint64_t>(std::clamp(number("damp_ticks", 1800.0), 1.0, 1.0e7));
    const auto tile_columns = static_cast<std::size_t>(width / 64), tile_count = tile_columns * static_cast<std::size_t>(height / 64);
    if (salva_wet_tile_tick_.size() != tile_count || salva_wet_generation_ != liquid_policy_session_generation_) {
        salva_wet_tile_tick_.assign(tile_count, 0U);
        salva_wet_tile_stage_.assign(tile_count, 0U);
        salva_wet_cursor_ = 0;
        salva_wet_generation_ = liquid_policy_session_generation_;
        salva_wet_recovery_cursor_ = 0;
        salva_wet_recovery_remaining_ = tile_count;
    }
    std::int64_t dried = 0, wet_tiles = 0;
    std::array<std::uint8_t, 64 * 64> tile_cells{};
    // Reconstruct metadata for retained wet Sand after a new World identity.
    // At most four tiles per owner call; never inherit old tick ages.
    for (std::size_t pass = 0; pass < 4 && salva_wet_recovery_remaining_ > 0; ++pass) {
        const auto index = salva_wet_recovery_cursor_++;
        --salva_wet_recovery_remaining_;
        if (salva_wet_tile_stage_[index] != 0U) continue;
        const auto x0 = static_cast<std::int64_t>(index % tile_columns) * 64;
        const auto y0 = static_cast<std::int64_t>(index / tile_columns) * 64;
        world_->copy_material_cells({x0, y0, 64, 64}, std::span<std::uint8_t>{tile_cells.data(), tile_cells.size()}, 64);
        std::uint16_t wet_state = 0;
        for (std::size_t cell = 0; cell < tile_cells.size(); ++cell) {
            if (tile_cells[cell] != static_cast<std::uint8_t>(cybersand::Material::Sand)) continue;
            wet_state = std::max(wet_state, world_->stored_state_a(x0 + static_cast<std::int64_t>(cell % 64U),
                y0 + static_cast<std::int64_t>(cell / 64U)));
        }
        if (wet_state != 0U) {
            salva_wet_tile_tick_[index] = tick;
            salva_wet_tile_stage_[index] = 1U;
        }
    }
    for (std::size_t visited = 0, passes = 0; visited < tile_count && passes < 4; ++visited) {
        const auto index = salva_wet_cursor_;
        salva_wet_cursor_ = (salva_wet_cursor_ + 1) % tile_count;
        const auto stage = salva_wet_tile_stage_[index];
        if (stage == 0U) continue;
        const auto age = tick >= salva_wet_tile_tick_[index] ? tick - salva_wet_tile_tick_[index] : 0U;
        if ((stage == 1U && age < soaked_ticks) || (stage == 2U && age < soaked_ticks + damp_ticks)) continue;
        ++passes;
        const auto x0 = static_cast<std::int64_t>(index % tile_columns) * 64, y0 = static_cast<std::int64_t>(index / tile_columns) * 64;
        world_->copy_material_cells({x0, y0, 64, 64}, std::span<std::uint8_t>{tile_cells.data(), tile_cells.size()}, 64);
        const std::uint16_t target = stage == 1U ? kDamp : 0U;
        for (std::size_t cell = 0; cell < tile_cells.size(); ++cell) {
            if (tile_cells[cell] != static_cast<std::uint8_t>(cybersand::Material::Sand)) continue;
            const auto x = x0 + static_cast<std::int64_t>(cell % 64U), y = y0 + static_cast<std::int64_t>(cell / 64U);
            const auto state = world_->stored_state_a(x, y);
            if (state == 0U || state <= target) continue;
            if (world_->set_cell_state(x, y, cybersand::Material::Sand, target, 0U) && target == 0U) ++dried;
        }
        salva_wet_tile_stage_[index] = stage == 1U ? 2U : 0U;
    }
    const auto mark_wet = [this, tick, tile_columns](std::int64_t x, std::int64_t y) {
        const auto tile = static_cast<std::size_t>(y / 64) * tile_columns + static_cast<std::size_t>(x / 64);
        salva_wet_tile_tick_[tile] = tick;
        salva_wet_tile_stage_[tile] = 1U;
    };
    const auto soak = [this, &mark_wet](std::int64_t x, std::int64_t y) {
        if (world_->stored_state_a(x, y) >= kRewetBelow) {
            mark_wet(x, y); // Continued contact refreshes drying age.
            return false;
        }
        if (!world_->set_cell_state(x, y, cybersand::Material::Sand, kSoaked, 0U)) return false;
        mark_wet(x, y);
        return true;
    };
    // Settled handoff (2026-12-05): tiles the host has handed back to native
    // Water do not absorb it again until they wake; deposits place (2r)^2
    // native Water cells for each settled particle.
    const PackedByteArray settled_tiles = params.get("settled_tiles", PackedByteArray());
    const bool have_settled = static_cast<std::size_t>(settled_tiles.size()) == tile_count;
    const auto settled_at = [&settled_tiles, have_settled, tile_columns](std::int64_t x, std::int64_t y) {
        return have_settled && settled_tiles[static_cast<std::int64_t>(static_cast<std::size_t>(y / 64) * tile_columns + static_cast<std::size_t>(x / 64))] != 0U;
    };
    std::int64_t deposited = 0;
    const PackedVector2Array deposits = params.get("deposit_water", PackedVector2Array());
    const auto deposit_cells = static_cast<std::int64_t>(std::llround(4.0 * radius * radius));
    for (int index = 0; index < deposits.size(); ++index) {
        const Vector2 point = deposits[index];
        if (!point.is_finite()) continue;
        // Fill Empty cells in growing squares, lowest rows first within each
        // ring is not needed: native Water levels itself.
        std::int64_t placed = 0;
        const auto cx = static_cast<std::int64_t>(std::floor(point.x)), cy = static_cast<std::int64_t>(std::floor(point.y));
        const auto max_ring = static_cast<std::int64_t>(std::ceil(radius * 2.5)) + 2;
        for (std::int64_t ring = 0; ring <= max_ring && placed < deposit_cells; ++ring)
            for (std::int64_t dy = ring; dy >= -ring && placed < deposit_cells; --dy)
                for (std::int64_t dx = -ring; dx <= ring && placed < deposit_cells; ++dx) {
                    if (std::max(std::abs(dx), std::abs(dy)) != ring || !inside(cx + dx, cy + dy)) continue;
                    if (world_->get(cx + dx, cy + dy) != cybersand::Material::Empty) continue;
                    world_->set(cx + dx, cy + dy, cybersand::Material::Water);
                    ++placed;
                }
        deposited += placed;
    }
    const double reach = radius + 1.5;
    // Sand sits inside the coarse boundary blocks, up to a block beyond the
    // particles' reach: Sand probes look that much further.
    // Big particles rest about two radii off the boundary (radius 12 never
    // wetted at radius + 5.5), so the far probe scales with the size.
    const double sand_reach = std::max(reach, 2.2 * radius) + std::clamp(number("probe_extra", 4.0), 0.0, 16.0);
    // The coarse boundary mask (if built) says where solid blocks are: far Sand
    // probes run only into solid blocks (about 3x fewer World reads).
    const bool have_mask = number("boundary_mode", 0) == fluid_boundary_block_ &&
        fluid_boundary_hard_revision_ == static_cast<std::uint64_t>(world_->hard_surface_revision()) &&
        fluid_boundary_world_ == world_.get() && fluid_boundary_block_ > 0 &&
        fluid_boundary_masks_.size() == static_cast<std::size_t>((width / 64) * (height / 64)) &&
        fluid_boundary_interest_.size() == fluid_boundary_masks_.size();
    // OR of the interest bits of the tiles a particle's probes can reach.
    const auto interest_near = [this, have_mask, width, height](const Vector2& point, double distance) -> std::uint8_t {
        if (!have_mask) return 3U;
        const auto x0 = std::clamp<std::int64_t>(static_cast<std::int64_t>(std::floor(point.x - distance)), 0, width - 1) / 64;
        const auto x1 = std::clamp<std::int64_t>(static_cast<std::int64_t>(std::floor(point.x + distance)), 0, width - 1) / 64;
        const auto y0 = std::clamp<std::int64_t>(static_cast<std::int64_t>(std::floor(point.y - distance)), 0, height - 1) / 64;
        const auto y1 = std::clamp<std::int64_t>(static_cast<std::int64_t>(std::floor(point.y + distance)), 0, height - 1) / 64;
        std::uint8_t bits = 0U;
        for (auto ty = y0; ty <= y1; ++ty)
            for (auto tx = x0; tx <= x1; ++tx) {
                const auto index = static_cast<std::size_t>(ty * (width / 64) + tx);
                // Awake/unsettled tiles can have newly arrived materials that
                // were not present in their bounded previous scan.
                if (!fluid_boundary_settled_[index] || world_->chunk_awake_at(tx * 64 + 32, ty * 64 + 32)) return 3U;
                bits |= fluid_boundary_interest_[index];
            }
        return bits;
    };
    std::int64_t skipped = 0;
    PackedInt32Array water_contacts, oil_contacts, thermal_contacts;
    const auto contact = [](PackedInt32Array& out, std::int64_t x, std::int64_t y, cybersand::Material material) {
        constexpr int limit = 64 * 3;
        if (out.size() >= limit) return;
        for (int i = 0; i < out.size(); i += 3)
            if (out[i] == x && out[i + 1] == y && out[i + 2] == static_cast<int>(material)) return;
        out.push_back(static_cast<std::int32_t>(x));
        out.push_back(static_cast<std::int32_t>(y));
        out.push_back(static_cast<std::int32_t>(material));
    };
    const auto valid_point = [width,height](Vector2 point) {
        return point.is_finite() && point.x >= 0 && point.y >= 0 && point.x < width && point.y < height;
    };
    const auto solid_block = [this, have_mask, width](std::int64_t x, std::int64_t y) {
        if (!have_mask) return true;
        const auto tile = static_cast<std::size_t>((y / 64) * (width / 64) + x / 64);
        const auto side = 64 / fluid_boundary_block_;
        const auto b = static_cast<std::size_t>(((y % 64) / fluid_boundary_block_) * side + (x % 64) / fluid_boundary_block_);
        return ((fluid_boundary_masks_[tile][b >> 6U] >> (b & 63U)) & 1ULL) != 0ULL;
    };
    for (int index = 0; index < water_points.size(); ++index) {
        const Vector2 point = water_points[index];
        if (!valid_point(point)) continue;
        const auto interest = interest_near(point, sand_reach + 1.0);
        if (interest == 0U) { ++skipped; continue; }
        bool removed = false;
        // Sand work (far wetting, washing) only next to a solid block.
        bool near_solid = !have_mask;
        for (std::size_t probe = 0; (interest & 1U) != 0U && probe < kSalvaProbe.size() && !near_solid; ++probe) {
            const auto& offset = kSalvaProbe[probe];
            const double length = (offset[0] != 0 && offset[1] != 0) ? 0.7071 : 1.0;
            const auto sx = static_cast<std::int64_t>(std::floor(point.x + offset[0] * length * sand_reach));
            const auto sy = static_cast<std::int64_t>(std::floor(point.y + offset[1] * length * sand_reach));
            near_solid = inside(sx, sy) && solid_block(sx, sy);
        }
        for (const auto& offset : kSalvaProbe) {
            // Loose grains (no solid block) still get the near probes in
            // Sand tiles, so Sand falling through the liquid is soaked.
            if (!near_solid && interest == 0U) break;
            const double length = (offset[0] != 0 && offset[1] != 0) ? 0.7071 : 1.0;
            const auto x = static_cast<std::int64_t>(std::floor(point.x + offset[0] * length * reach));
            const auto y = static_cast<std::int64_t>(std::floor(point.y + offset[1] * length * reach));
            if (!inside(x, y)) continue;
            const auto material = world_->get(x, y);
            if (material == cybersand::Material::Empty && wet && budget.wet > 0 && near_solid) {
                const auto sx = static_cast<std::int64_t>(std::floor(point.x + offset[0] * length * sand_reach));
                const auto sy = static_cast<std::int64_t>(std::floor(point.y + offset[1] * length * sand_reach));
                if (inside(sx, sy) && solid_block(sx, sy) && world_->get(sx, sy) == cybersand::Material::Sand &&
                    soak(sx, sy)) { --budget.wet; ++wetted; }
            } else if (material == cybersand::Material::Sand) {
                if (wet && budget.wet > 0 && soak(x, y)) { --budget.wet; ++wetted; }
            } else if (material == cybersand::Material::Water) {
                contact(water_contacts, x, y, material);
                if (absorb && budget.absorb > 0 && !settled_at(x, y)) {
                    world_->set(x, y, cybersand::Material::Empty);
                    ++absorbed_water[bucket_key(x, y)];
                    --budget.absorb; ++absorbed_cells;
                }
            } else if (material == cybersand::Material::Lava) {
                contact(thermal_contacts, x, y, material);
                // One particle (about (2r)^2 cells of Water) quenches every
                // Lava cell it touches, then boils away.
                if (lava && budget.lava > 0) {
                    world_->set(x, y, cybersand::Material::Stone);
                    if (!removed) {
                        deposit(static_cast<std::int64_t>(point.x), static_cast<std::int64_t>(point.y) - 1, cybersand::Material::Steam, 4);
                        quenched.push_back(point);
                        removed = true;
                    }
                    --budget.lava; ++lava_cells;
                }
            } else if (material == cybersand::Material::Fire) {
                contact(thermal_contacts, x, y, material);
                if (fire && budget.fire > 0) { world_->set(x, y, cybersand::Material::Steam); --budget.fire; ++fires; }
            }
        }
        if (removed || !near_solid || !erode || budget.erode <= 0) continue;
        const Vector2 velocity = water_velocities[index];
        const double speed = velocity.length();
        if (!std::isfinite(speed) || speed < erode_speed) continue;
        // Faster water carries more often: certain at twice the threshold.
        if (static_cast<double>(next_random() & 1023U) > 1023.0 * (speed - erode_speed) / erode_speed) continue;
        ++erode_fast;
        const Vector2 direction = velocity / static_cast<real_t>(speed);
        // Shear: the first movable granular cell touching the particle on
        // any side (Sand usually lies along the stream, not ahead of it).
        std::int64_t fx = 0, fy = 0;
        auto front = cybersand::Material::Empty;
        bool found = false;
        for (std::size_t probe = 0; probe < kSalvaProbe.size() && !found; ++probe) {
            const auto& offset = kSalvaProbe[probe];
            const double length = (offset[0] != 0 && offset[1] != 0) ? 0.7071 : 1.0;
            for (double distance = reach - 1.0; distance <= sand_reach; distance += 1.0) {
                fx = static_cast<std::int64_t>(std::floor(point.x + offset[0] * length * distance));
                fy = static_cast<std::int64_t>(std::floor(point.y + offset[1] * length * distance));
                if (!inside(fx, fy)) break;
                if (!solid_block(fx, fy)) continue;
                front = world_->get(fx, fy);
                if (front == cybersand::Material::Empty) continue;
                found = granular_movable(front);
                break;
            }
        }
        if (!found) continue;
        ++erode_front;
        const auto state = world_->stored_state_a(fx, fy);
        const auto carry = 2 + static_cast<int>(std::min(6.0, speed / erode_speed * 2.0));
        // Carry it: first downstream and up (over the bank), else straight
        // up out of the surface, else splashed back; native gravity then
        // resettles it where the stream lets it fall.
        bool moved = false;
        for (int attempt = 0; attempt < 3 * carry && !moved; ++attempt) {
            const int step = 2 + attempt % carry;
            const int mode = attempt / carry;
            const double ax = mode == 0 ? direction.x * step : mode == 1 ? 0.0 : -direction.x * step;
            const double ay = mode == 0 ? direction.y * step - 2.0 : mode == 1 ? -static_cast<double>(step) : -direction.y * step - 1.0;
            const auto tx = fx + static_cast<std::int64_t>(std::llround(ax));
            const auto ty = fy + static_cast<std::int64_t>(std::llround(ay));
            if (!inside(tx, ty) || world_->get(tx, ty) != cybersand::Material::Empty) continue;
            // Commit the destination first and verify material identity.
            // A failed destination must leave the original Sand untouched.
            const auto b = world_->stored_state_b(fx, fy);
            if (!world_->set_cell_state(tx, ty, front, front == cybersand::Material::Sand ? state : 0U,
                    front == cybersand::Material::Sand ? b : 0U))
                world_->set(tx, ty, front);
            if (world_->get(tx, ty) != front) continue;
            world_->set(fx, fy, cybersand::Material::Empty);
            if (world_->stored_material(fx, fy) != cybersand::Material::Empty)
                throw std::runtime_error("Salva granular source retirement ambiguous");
            if (front == cybersand::Material::Sand && state != 0U) mark_wet(tx, ty);
            --budget.erode; ++eroded;
            moved = true;
        }
    }
    for (int index = 0; index < oil_points.size(); ++index) {
        const Vector2 point = oil_points[index];
        if (!valid_point(point)) continue;
        for (const auto& offset : kSalvaProbe) {
            const double length = (offset[0] != 0 && offset[1] != 0) ? 0.7071 : 1.0;
            const auto x = static_cast<std::int64_t>(std::floor(point.x + offset[0] * length * reach));
            const auto y = static_cast<std::int64_t>(std::floor(point.y + offset[1] * length * reach));
            if (!inside(x, y)) continue;
            const auto material = world_->get(x, y);
            if (material == cybersand::Material::Oil) {
                contact(oil_contacts, x, y, material);
                if (absorb && budget.absorb > 0) {
                    world_->set(x, y, cybersand::Material::Empty);
                    ++absorbed_oil[bucket_key(x, y)];
                    --budget.absorb; ++absorbed_cells;
                }
            } else if (material == cybersand::Material::Fire || material == cybersand::Material::Lava) {
                contact(thermal_contacts, x, y, material);
                if (!ignite || budget.ignite <= 0) continue;
                deposit(static_cast<std::int64_t>(point.x), static_cast<std::int64_t>(point.y), cybersand::Material::Oil, ignite_cells);
                deposit(static_cast<std::int64_t>(point.x), static_cast<std::int64_t>(point.y) - 2, cybersand::Material::Fire, 2);
                ignited.push_back(point);
                --budget.ignite;
                break;
            }
        }
    }
    const auto pack = [bucket_size](const std::unordered_map<std::int64_t, std::int32_t>& buckets) {
        PackedInt32Array packed;
        packed.resize(static_cast<std::int64_t>(buckets.size() * 3U));
        auto* out = packed.ptrw();
        std::size_t cursor = 0;
        for (const auto& [key, count] : buckets) {
            out[cursor++] = static_cast<std::int32_t>((key % 65536) * bucket_size + bucket_size / 2);
            out[cursor++] = static_cast<std::int32_t>((key / 65536) * bucket_size + bucket_size / 2);
            out[cursor++] = count;
        }
        return packed;
    };
    // Fastest particle speed, for the host's calm-water step reduction.
    double max_speed = 0.0;
    for (int index = 0; index < water_velocities.size(); ++index)
        max_speed = std::max(max_speed, static_cast<double>(water_velocities[index].length_squared()));
    for (int index = 0; index < oil_velocities.size(); ++index)
        max_speed = std::max(max_speed, static_cast<double>(oil_velocities[index].length_squared()));
    result["max_speed"] = std::sqrt(max_speed);
    // Per tile: the fastest Water particle (tile index, speed) for handoff.
    std::unordered_map<std::int64_t, float> tile_speed;
    for (int index = 0; index < water_points.size() && index < water_velocities.size(); ++index) {
        const Vector2 point = water_points[index];
        if (!point.is_finite() || !inside(static_cast<std::int64_t>(point.x), static_cast<std::int64_t>(point.y))) continue;
        const auto tile = static_cast<std::int64_t>(static_cast<std::size_t>(point.y / 64.0) * tile_columns + static_cast<std::size_t>(point.x / 64.0));
        auto& fastest = tile_speed[tile];
        fastest = std::max(fastest, water_velocities[index].length());
    }
    PackedFloat32Array speeds;
    speeds.resize(static_cast<std::int64_t>(tile_speed.size() * 2U));
    std::size_t cursor_speed = 0;
    for (const auto& [tile, speed] : tile_speed) {
        speeds[static_cast<std::int64_t>(cursor_speed++)] = static_cast<float>(tile);
        speeds[static_cast<std::int64_t>(cursor_speed++)] = speed;
    }
    result["tile_speeds"] = speeds;
    result["deposited"] = deposited;
    result["absorbed_water"] = pack(absorbed_water);
    result["absorbed_oil"] = pack(absorbed_oil);
    result["quenched"] = quenched;
    result["ignited"] = ignited;
    result["wetted"] = wetted;
    result["dried"] = dried;
    for (const auto stage : salva_wet_tile_stage_) wet_tiles += stage != 0U ? 1 : 0;
    result["wet_queue"] = wet_tiles;
    result["wet_recovery_tiles"] = static_cast<std::int64_t>(salva_wet_recovery_remaining_);
    result["water_contacts"] = water_contacts;
    result["oil_contacts"] = oil_contacts;
    result["thermal_contacts"] = thermal_contacts;
    result["ok"] = true;
    result["code"] = "conservative_contact_observed";
    result["eroded"] = eroded;
    result["erode_fast"] = erode_fast;
    result["erode_front"] = erode_front;
    result["skipped"] = skipped;
    result["absorbed_cells"] = absorbed_cells;
    result["lava_cells"] = lava_cells;
    result["fires"] = fires;
    result["usec"] = static_cast<std::int64_t>(std::chrono::duration_cast<std::chrono::microseconds>(
        std::chrono::steady_clock::now() - started).count());
    return result;
} catch (const std::exception& error) {
    record_native_failure("apply_salva_coupling", error.what());
    return {};
} catch (...) {
    record_native_failure("apply_salva_coupling", "unknown native exception");
    return {};
}
