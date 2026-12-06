#include "lab.hpp"
#include "track_contact_adapter.hpp"
#include "fleet.hpp"

#include <algorithm>
#include <array>
#include <cstdint>
#include <iostream>
#include <limits>
#include <map>
#include <memory>
#include <stdexcept>
#include <string>
#include <string_view>
#include <tuple>
#include <vector>

namespace terrain = cybersand::terramechanics;
using cybersand::Material;
using cybersand::RectI64;
using cybersand::World;
using cybersand::WorldConfig;

namespace {
void require(bool condition, std::string_view message) {
    if (!condition) throw std::runtime_error(std::string(message));
}

// TerrainLab owns a fixed history array of about 300 KiB. Test owners use
// construction-time heap allocation so paired checkpoint cases do not exhaust
// the default Windows thread stack; all per-contact allocation bounds remain.
WorldConfig world_config() {
    WorldConfig config;
    config.chunk_size = 64;
    config.activity_block_size = 16;
    config.scheduling_core_size = 32;
    config.initial_chunk_reserve = 16;
    config.maximum_chunk_count = 4096;
    config.active_chunk_capacity = 4096;
    // Largest prepared fixture is 8192x128: 1024 scheduling cores at size 32.
    // This 2048-core envelope retains headroom while reducing the native
    // per-core job reservation eightfold from the original 16384-core harness.
    config.active_core_capacity = 2048;
    config.worker_threads = 1;
    return config;
}

bool inside(RectI64 region, std::int64_t x, std::int64_t y) {
    return x >= region.x && y >= region.y &&
           x < region.x + region.width && y < region.y + region.height;
}

void seed_bed(World& world, const terrain::LabConfig& config,
              Material material = Material::Sand, bool diverse = false) {
    const auto& region = config.prepared_region;
    const auto top = region.y + 64;
    for (std::int64_t y = top; y < region.y + region.height; ++y) {
        for (std::int64_t x = region.x; x < region.x + region.width; ++x) {
            if (diverse) {
                auto selected = material;
                if (material == Material::Sand) {
                    switch ((x / 4) % 4) {
                    case 1: selected = Material::Paste; break;
                    case 2: selected = Material::RawClay; break;
                    case 3: selected = Material::PackedSnow; break;
                    default: break;
                    }
                }
                const auto a = static_cast<std::uint16_t>((x * 11 + y * 7) & 255);
                const auto b = static_cast<std::uint8_t>((x * 3 + y * 13) & 255);
                require(world.set_cell_state(x, y, selected, a, b), "seed complete soil tuple");
                world.set_temperature(x, y, static_cast<std::int16_t>(-100 + (x + y) % 700));
            } else {
                world.set(x, y, material);
            }
        }
    }
}

using Payload = std::tuple<std::uint8_t, std::uint16_t, std::uint8_t, std::int16_t>;
struct Inventory {
    std::array<std::uint64_t, 256> populations{};
    std::map<Payload, std::uint64_t> payloads;
    std::uint64_t water_quantity = 0;
    friend bool operator==(const Inventory&, const Inventory&) = default;
};

Inventory census(const World& world, RectI64 bounds) {
    Inventory result;
    for (auto y = bounds.y; y < bounds.y + bounds.height; ++y) {
        for (auto x = bounds.x; x < bounds.x + bounds.width; ++x) {
            const auto material = world.stored_material(x, y);
            if (material == Material::Empty) continue;
            ++result.populations[static_cast<std::uint8_t>(material)];
            ++result.payloads[{static_cast<std::uint8_t>(material),
                world.stored_state_a(x, y), world.stored_state_b(x, y),
                world.stored_temperature(x, y)}];
            if (material == Material::Water) result.water_quantity += world.stored_state_a(x, y);
        }
    }
    return result;
}

std::vector<Payload> positions(const World& world, RectI64 bounds) {
    std::vector<Payload> result;
    result.reserve(static_cast<std::size_t>(bounds.width * bounds.height));
    for (auto y = bounds.y; y < bounds.y + bounds.height; ++y)
        for (auto x = bounds.x; x < bounds.x + bounds.width; ++x)
            result.emplace_back(static_cast<std::uint8_t>(world.stored_material(x, y)),
                world.stored_state_a(x, y), world.stored_state_b(x, y),
                world.stored_temperature(x, y));
    return result;
}

void check_receipt(const terrain::Response& result, const terrain::LabConfig& config) {
    require(result.examined_cells <= config.examination_budget, "shared contact examination bound");
    require(result.move_count <= config.move_budget && result.move_count <= result.moves.size(),
            "shared contact movement bound");
    require(result.removed_cells == result.deposited_cells &&
            result.removed_cells == result.move_count,
            "receipt counts only committed conservative moves");
    require(result.lost_cells == 0 && result.transformed_cells == 0,
            "contact cannot silently destroy or transform material");
    require(result.pressure_moves + result.shear_moves == result.move_count,
            "pressure and shear partition actual displacement");
    for (std::uint32_t i = 0; i < result.move_count; ++i) {
        const auto& move = result.moves[i];
        require(inside(config.prepared_region, move.sx, move.sy) &&
                inside(config.prepared_region, move.dx, move.dy),
                "all mutation endpoints are in pre-reserved region");
        require(move.sx != move.dx || move.sy != move.dy, "each credited move changes location");
        require(move.material != Material::Empty && move.material != Material::Water,
                "soil work never moves Empty or consumes native Water");
    }
}

std::uint32_t maximum_depth(const World& world, const terrain::Contact& contact,
                            std::int64_t unloaded_y = 64) {
    std::uint32_t deepest = 0;
    for (auto x = contact.left; x < contact.left + contact.width; ++x) {
        auto y = unloaded_y;
        while (y < unloaded_y + 64 && world.stored_material(x, y) == Material::Empty) ++y;
        deepest = std::max(deepest, static_cast<std::uint32_t>(y - unloaded_y));
    }
    return deepest;
}

void complete_payload_conservation() {
    terrain::LabConfig config;
    World world(world_config());
    seed_bed(world, config, Material::Sand, true);
    for (std::int64_t y = 60; y < 70; ++y)
        for (std::int64_t x = 52; x < 58; ++x) {
            require(world.set_cell_state(x, y, Material::Water,
                static_cast<std::uint16_t>(31 + (x + y) % 180), 0), "seed partial Water");
            world.set_temperature(x, y, -37);
        }
    auto lab_owner = std::make_unique<terrain::TerrainLab>(world, config);
    auto& lab = *lab_owner;
    const auto before = census(world, config.prepared_region);
    const auto before_positions = positions(world, config.prepared_region);
    const auto ledger = world.quantity_ledger();
    const auto chunks = world.chunk_count();
    terrain::Contact contact;
    contact.left = 80;
    contact.width = 24;
    contact.normal_load = 8192;
    contact.slip_q8 = 1536;
    std::uint64_t moves = 0;
    for (int step = 0; step < 16; ++step) {
        contact.velocity_q8 = (step & 1) == 0 ? 256 : -256;
        contact.slip_q8 = (step & 1) == 0 ? 1536 : -1536;
        contact.pivot = step % 3 == 0;
        const auto result = lab.apply(contact);
        require(result.outcome == terrain::ContactOutcome::Applied, "mixed material contact admitted");
        check_receipt(result, config);
        moves += result.move_count;
    }
    require(moves > 0 && positions(world, config.prepared_region) != before_positions,
            "neutral fixture changes authoritative cell locations");
    require(census(world, config.prepared_region) == before,
            "all nonempty material/state/temperature tuples conserved");
    const auto after_ledger = world.quantity_ledger();
    require(after_ledger.material_cells == ledger.material_cells &&
            after_ledger.water_visible == ledger.water_visible &&
            after_ledger.water_overfill == ledger.water_overfill,
            "native material and Water quantity ledgers stay balanced");
    require(world.water_quantity(config.prepared_region) == before.water_quantity,
            "partial Water quantity remains unchanged");
    require(world.chunk_count() == chunks, "hot contact path never allocates new chunks");
}

void masks_and_barriers_preserve_authority() {
    terrain::LabConfig config;
    World world(world_config());
    seed_bed(world, config);
    auto lab_owner = std::make_unique<terrain::TerrainLab>(world, config);
    auto& lab = *lab_owner;
    world.configure_transient_obstacles(config.prepared_region);
    terrain::Contact contact;
    contact.width = 12;
    contact.normal_load = 8192;
    contact.slip_q8 = 2048;
    for (std::int64_t x = contact.left; x < contact.left + contact.width; ++x)
        for (std::int64_t y = 32; y <= 112; ++y)
            require(world.set_transient_obstacle(x, y, 1), "mask entire contact search column");
    const auto before = positions(world, config.prepared_region);
    const auto result = lab.apply(contact);
    require(result.move_count == 0 && positions(world, config.prepared_region) == before,
            "source masks block all soil mutation");
    check_receipt(result, config);
    world.clear_transient_obstacles();
    for (std::int64_t x = contact.left - config.berm_margin;
         x < contact.left + contact.width + config.berm_margin; ++x) {
        if (x >= contact.left && x < contact.left + contact.width) continue;
        for (std::int64_t y = 0; y < 128; ++y)
            require(world.set_transient_obstacle(x, y, 2), "mask destination columns");
    }
    const auto blocked = positions(world, config.prepared_region);
    const auto no_berth = lab.apply(contact);
    require(no_berth.move_count == 0 && positions(world, config.prepared_region) == blocked,
            "blocked destinations leave source material intact");
    check_receipt(no_berth, config);
}

void narrow_wide_and_repeated_passes() {
    terrain::LabConfig config;
    World narrow_world(world_config());
    World wide_world(world_config());
    seed_bed(narrow_world, config);
    seed_bed(wide_world, config);
    auto narrow_owner = std::make_unique<terrain::TerrainLab>(narrow_world, config);
    auto wide_owner = std::make_unique<terrain::TerrainLab>(wide_world, config);
    auto& narrow = *narrow_owner;
    auto& wide = *wide_owner;
    terrain::Contact wheel;
    wheel.left = 80;
    wheel.width = 4;
    wheel.normal_load = 1024;
    wheel.velocity_q8 = 0;
    terrain::Contact track = wheel;
    track.width = 32;
    const auto first_wheel = narrow.apply(wheel);
    const auto first_track = wide.apply(track);
    require(first_wheel.outcome == terrain::ContactOutcome::Applied &&
            first_track.outcome == terrain::ContactOutcome::Applied, "footprint contacts admitted");
    require(first_wheel.pressure_q8 > first_track.pressure_q8,
            "same load on narrower footprint creates greater pressure");
    auto last_wheel = first_wheel;
    auto last_track = first_track;
    for (int pass = 1; pass < 20; ++pass) {
        wheel.velocity_q8 = (pass & 1) == 0 ? 256 : -256;
        track.velocity_q8 = wheel.velocity_q8;
        last_wheel = narrow.apply(wheel);
        last_track = wide.apply(track);
        check_receipt(last_wheel, config);
        check_receipt(last_track, config);
    }
    require(maximum_depth(narrow_world, wheel) > maximum_depth(wide_world, track),
            "footprint difference is measured in actual native rut geometry");
    require(last_track.mean_compaction_q8 > first_track.mean_compaction_q8,
            "repeated forward/reverse passes retain compaction");
    require(last_track.support_q8 >= first_track.support_q8,
            "retained dry compaction does not reduce subsequent support");
    require(narrow.history_count() >= wheel.width && wide.history_count() >= track.width,
            "column history persists after load moves");
}

void compacted_bed_resists_repeated_shear() {
    terrain::LabConfig baseline_config, experimental_config;
    experimental_config.consolidated_shear=true;
    World old_world(world_config()), new_world(world_config());
    seed_bed(old_world,baseline_config,Material::PackedEarth);
    seed_bed(new_world,experimental_config,Material::PackedEarth);
    const auto before=census(old_world,baseline_config.prepared_region);
    auto old_owner=std::make_unique<terrain::TerrainLab>(old_world,baseline_config);
    auto new_owner=std::make_unique<terrain::TerrainLab>(new_world,experimental_config);
    terrain::Contact contact;
    contact.normal_load=256; contact.velocity_q8=0; contact.slip_q8=0;
    terrain::Response a,b;
    for (int i=0;i<200;++i) {
        a=old_owner->apply(contact); b=new_owner->apply(contact);
        check_receipt(a,baseline_config); check_receipt(b,experimental_config);
        require(a.removed_cells==0 && b.removed_cells==0,
                "below-bearing stationary compaction cannot invent soil motion");
    }
    require(a.mean_compaction_q8==b.mean_compaction_q8 && b.mean_compaction_q8==65280,
            "matched dry repeated loading reaches existing compaction limit");
    contact.slip_q8=64;
    std::uint32_t old_moves=0,new_moves=0;
    for (int i=0;i<4;++i) {
        a=old_owner->apply(contact); b=new_owner->apply(contact);
        check_receipt(a,baseline_config); check_receipt(b,experimental_config);
        old_moves+=a.shear_moves; new_moves+=b.shear_moves;
    }
    require(old_moves>0 && new_moves==0,
            "compaction reduces actual native slip excavation, not applied traction");
    const auto first_old=old_moves;
    for (int i=0;i<12;++i) {
        a=old_owner->apply(contact); b=new_owner->apply(contact);
        check_receipt(a,baseline_config); check_receipt(b,experimental_config);
        old_moves+=a.shear_moves; new_moves+=b.shear_moves;
    }
    require(new_moves>0 && new_moves<old_moves && old_moves>=first_old,
            "repeated slip still displaces cells at finite lower rate");
    require(census(old_world,baseline_config.prepared_region)==before &&
            census(new_world,experimental_config.prepared_region)==before,
            "both real native histories conserve material, state and temperature");
    std::string error;
    auto wrong=std::make_unique<terrain::TerrainLab>(new_world,baseline_config);
    require(!wrong->restore_state(new_owner->save_state(),error),
            "consolidation profile cannot restore into legacy constitutive owner");
    auto matching=std::make_unique<terrain::TerrainLab>(new_world,experimental_config);
    require(matching->restore_state(new_owner->save_state(),error) &&
            matching->state_hash()==new_owner->state_hash(),
            "opt-in native history restores with the same constitutive profile");
    std::cout<<"CONSOLIDATED_NATIVE "<<old_moves<<" "<<new_moves<<" "<<
        maximum_depth(old_world,contact)<<" "<<maximum_depth(new_world,contact)<<'\n';
}

void pressure_consolidation_rejects_impulse_excavation() {
    terrain::LabConfig legacy_cfg, candidate_cfg;
    candidate_cfg.pressure_consolidation=true;
    World legacy_world(world_config()), candidate_world(world_config());
    seed_bed(legacy_world,legacy_cfg,Material::PackedEarth);
    seed_bed(candidate_world,candidate_cfg,Material::PackedEarth);
    const auto inventory=census(legacy_world,legacy_cfg.prepared_region);
    auto legacy=std::make_unique<terrain::TerrainLab>(legacy_world,legacy_cfg);
    auto candidate=std::make_unique<terrain::TerrainLab>(candidate_world,candidate_cfg);
    terrain::Contact c;
    c.width=11; c.out_of_plane_width=6; c.normal_load=14387;
    c.velocity_q8=0; c.slip_q8=0;
    const auto first_legacy=legacy->apply(c), first_candidate=candidate->apply(c);
    check_receipt(first_legacy,legacy_cfg); check_receipt(first_candidate,candidate_cfg);
    require(first_legacy.pressure_q8==first_candidate.pressure_q8 &&
        first_legacy.support_q8==first_candidate.support_q8 &&
        first_legacy.mean_compaction_q8==first_candidate.mean_compaction_q8,
        "pressure-rate experiment changes neither pressure, bearing nor compaction at entry");
    require(first_legacy.pressure_moves>0 && first_candidate.pressure_moves==0 &&
        first_candidate.pressure_requested_cells==0,
        "single high load pulse cannot command instantaneous whole-cell excavation");
    std::uint32_t lm=first_legacy.pressure_moves, cm=first_candidate.pressure_moves;
    for (int t=1;t<4;++t) {
        const auto a=legacy->apply(c), b=candidate->apply(c);
        check_receipt(a,legacy_cfg); check_receipt(b,candidate_cfg);
        lm+=a.pressure_moves; cm+=b.pressure_moves;
    }
    const auto ld=maximum_depth(legacy_world,c), cd=maximum_depth(candidate_world,c);
    require(cm<lm && cd<ld,"finite-rate pulse reduces actual rut depth");
    const auto pulse_candidate_moves=cm;
    c.normal_load=40000;
    for (int t=0;t<160;++t) {
        const auto b=candidate->apply(c); check_receipt(b,candidate_cfg); cm+=b.pressure_moves;
    }
    require(cm>pulse_candidate_moves && maximum_depth(candidate_world,c)>cd,
        "persistent overload still excavates real cells");
    require(census(legacy_world,legacy_cfg.prepared_region)==inventory &&
        census(candidate_world,candidate_cfg.prepared_region)==inventory,
        "both pressure laws preserve exact payloads and Water");
    std::string error;
    auto wrong=std::make_unique<terrain::TerrainLab>(candidate_world,legacy_cfg);
    require(!wrong->restore_state(candidate->save_state(),error),"pressure profile cannot restore into legacy");
    auto matching=std::make_unique<terrain::TerrainLab>(candidate_world,candidate_cfg);
    require(matching->restore_state(candidate->save_state(),error) &&
        matching->state_hash()==candidate->state_hash(),"same pressure profile exact checkpoint");
    std::cout<<"PRESSURE_RATE_NATIVE "<<lm<<" "<<pulse_candidate_moves<<" "<<ld<<" "<<cd
        <<" "<<cm<<" "<<maximum_depth(candidate_world,c)<<'\n';
}

void distributed_pressure_uses_one_column_dose() {
    terrain::LabConfig cfg;
    cfg.pressure_consolidation=true; cfg.distributed_pressure=true;
    World single(world_config()), split(world_config()), partial(world_config());
    for (auto* w:{&single,&split,&partial}) seed_bed(*w,cfg,Material::PackedEarth);
    auto a=std::make_unique<terrain::TerrainLab>(single,cfg);
    auto b=std::make_unique<terrain::TerrainLab>(split,cfg);
    auto d=std::make_unique<terrain::TerrainLab>(partial,cfg);
    const auto inventory=census(single,cfg.prepared_region);
    terrain::Contact full; full.width=8; full.out_of_plane_width=2;
    full.normal_load=3200; full.velocity_q8=0; full.slip_q8=0;
    auto half=full; half.normal_load=1600;
    terrain::FleetBatch one, two;
    one.status=two.status=terrain::FleetStatus::Ok;
    one.assembly_count=two.assembly_count=1; one.count=1; two.count=2;
    one.contacts[0]={1,1,0,full}; two.contacts[0]={1,1,0,half}; two.contacts[1]={1,1,1,half};
    const auto x=terrain::apply_fleet(*a,one,false), y=terrain::apply_fleet(*b,two,false);
    require(x.ok && y.ok && x.pressure_frame_complete && y.pressure_frame_complete,
            "complete matched fleet pressure snapshots");
    require(x.pressure_supported_load_q8==3200*256ULL &&
            y.pressure_supported_load_q8==x.pressure_supported_load_q8 &&
            y.pressure_distributed_load_q8==y.pressure_supported_load_q8,
            "all measured loads distributed without loss or duplication");
    require(y.pressure_merged_contributions==8 && y.pressure_ambiguous_columns==0 &&
            y.pressure_stale_samples==0,"coincident columns share one pressure history dose");
    require(x.contacts[0].pressure_q8==200*256U &&
            y.contacts[0].pressure_q8==x.contacts[0].pressure_q8 &&
            y.contacts[1].pressure_q8==x.contacts[0].pressure_q8,
            "overlap sums intensity without adding fictitious bearing area");
    require(x.contacts[0].compaction_q8==y.contacts[0].compaction_q8 &&
            y.contacts[1].compaction_q8==x.contacts[0].compaction_q8,
            "coincident split station does not double elapsed consolidation");
    require(x.removed_cells==y.removed_cells &&
            positions(single,cfg.prepared_region)==positions(split,cfg.prepared_region),
            "matched impulse leaves identical actual native geometry");
    two.contacts[1].contact.left+=4;
    const auto z=terrain::apply_fleet(*d,two,false);
    require(z.ok && z.pressure_frame_complete && z.pressure_merged_contributions==4 &&
            z.pressure_distributed_load_q8==z.pressure_supported_load_q8 &&
            z.contacts[0].pressure_q8==150*256U && z.contacts[1].pressure_q8==150*256U,
            "partial overlap concentrates load only where physically shared");
    require(y.examined_cells<=terrain::kFleetBudget.examinations &&
            y.contacts[0].examined_cells<=cfg.examination_budget &&
            y.contacts[1].examined_cells<=cfg.examination_budget,
            "prepass is charged to existing examination limits");
    for (int tick=0;tick<32;++tick) {
        const auto q=terrain::apply_fleet(*d,two,false);
        require(q.ok && q.removed_cells==q.deposited_cells &&
            q.examined_cells<=terrain::kFleetBudget.examinations &&
            q.removed_cells<=terrain::kFleetBudget.moves,"bounded repeated overlapping traffic");
    }
    require(census(single,cfg.prepared_region)==inventory &&
            census(split,cfg.prepared_region)==inventory &&
            census(partial,cfg.prepared_region)==inventory,"all overlap variants conserve actual soil");
    const auto bytes=d->save_state(); std::string error;
    auto matching=std::make_unique<terrain::TerrainLab>(partial,cfg);
    require(matching->restore_state(bytes,error) && matching->state_hash()==d->state_hash(),
            "distributed pressure exact checkpoint");
    auto wrong_cfg=cfg; wrong_cfg.distributed_pressure=false;
    auto wrong=std::make_unique<terrain::TerrainLab>(partial,wrong_cfg);
    require(!wrong->restore_state(bytes,error),"reject different distributed profile");
    terrain::PressureFrame refused;
    const auto hash=d->state_hash();
    require(!d->prepare_pressure_frame({&full,1},{1,0},refused) &&
            refused.total_examinations<=1 && !refused.complete && d->state_hash()==hash,
            "incomplete prepass cannot mutate history or exceed quota");
    std::cout<<"DISTRIBUTED_PRESSURE_NATIVE "<<x.contacts[0].pressure_q8<<' '<<
        y.contacts[0].compaction_q8<<' '<<y.contacts[1].compaction_q8<<' '<<
        y.pressure_merged_contributions<<' '<<z.pressure_merged_contributions<<' '<<
        y.pressure_supported_load_q8<<' '<<y.pressure_distributed_load_q8<<'\n';
}

void gravity_bounded_berms_conserve_and_spread() {
    terrain::LabConfig legacy_cfg, candidate_cfg;
    legacy_cfg.pressure_consolidation=candidate_cfg.pressure_consolidation=true;
    legacy_cfg.scan_up=candidate_cfg.scan_up=2;
    legacy_cfg.scan_down=candidate_cfg.scan_down=32;
    legacy_cfg.examination_budget=candidate_cfg.examination_budget=4096;
    legacy_cfg.move_budget=candidate_cfg.move_budget=8;
    candidate_cfg.gravity_bounded_berms=true;
    World legacy(world_config()),candidate(world_config());
    for (auto* w:{&legacy,&candidate}) {
        seed_bed(*w,legacy_cfg,Material::PackedEarth);
        w->configure_transient_obstacles(legacy_cfg.prepared_region);
        for (std::int64_t x=130;x<190;++x)
            for (std::int64_t y=30;y<52;++y)
                require(w->set_transient_obstacle(x,y,1),"finite hull occupancy");
    }
    auto a=std::make_unique<terrain::TerrainLab>(legacy,legacy_cfg);
    auto b=std::make_unique<terrain::TerrainLab>(candidate,candidate_cfg);
    const auto inventory=census(legacy,legacy_cfg.prepared_region);
    terrain::FleetBatch batch; batch.status=terrain::FleetStatus::Ok;
    batch.assembly_count=1; batch.count=4;
    std::array<int,4> xs{{132,147,161,176}};
    for (std::size_t i=0;i<xs.size();++i) {
        terrain::Contact c; c.left=xs[i]; c.width=11; c.out_of_plane_width=6;
        c.normal_load=14387;c.velocity_q8=0;c.slip_q8=0;
        batch.contacts[i]={1,1,static_cast<std::uint32_t>(i),c};
    }
    std::uint32_t lm=0,cm=0;
    for (int t=0;t<8;++t) {
        const auto x=terrain::apply_fleet(*a,batch,false),y=terrain::apply_fleet(*b,batch,false);
        require(x.ok && y.ok && y.removed_cells==y.deposited_cells &&
            y.examined_cells<=terrain::kFleetBudget.examinations &&
            y.removed_cells<=terrain::kFleetBudget.moves,"conservative bounded actual relocation");
        lm+=x.removed_cells;cm+=y.removed_cells;
    }
    const auto height=[&](const World& w){
        int peak=0;
        for (std::int64_t x=100;x<221;++x) for (int y=32;y<64;++y)
            if (w.stored_material(x,y)!=Material::Empty) { peak=std::max(peak,64-y);break; }
        return peak;
    };
    const int lh=height(legacy),ch=height(candidate);
    require(cm>0 && lh>ch && ch<=soil_profile(terrain::TerrainClass::Clay).repose_drop,
            "spread actual excavated soil without building tall hard spikes");
    require(census(legacy,legacy_cfg.prepared_region)==inventory &&
        census(candidate,candidate_cfg.prepared_region)==inventory,"whole payload conservation");
    const auto state=b->save_state();std::string error;
    auto matching=std::make_unique<terrain::TerrainLab>(candidate,candidate_cfg);
    require(matching->restore_state(state,error) && matching->state_hash()==b->state_hash(),
        "berm profile checkpoint equality");
    auto wrong=std::make_unique<terrain::TerrainLab>(candidate,legacy_cfg);
    require(!wrong->restore_state(state,error),"berm profile domain separation");
    std::cout<<"GRAVITY_BERM_NATIVE "<<lm<<' '<<cm<<' '<<lh<<' '<<ch<<'\n';
}

void bearing_redistribution_fills_existing_ruts() {
    terrain::LabConfig cfg;
    cfg.pressure_consolidation=true; cfg.gravity_bounded_berms=true;
    cfg.scan_up=2; cfg.scan_down=32; cfg.examination_budget=4096; cfg.move_budget=8;
    auto corrected_cfg=cfg; corrected_cfg.bearing_redistribution=true;
    World old(world_config()), corrected(world_config()), masked(world_config()), roofed(world_config());
    for (auto* w:{&old,&corrected,&masked,&roofed}) seed_bed(*w,cfg,Material::PackedEarth);
    const auto inventory=census(old,cfg.prepared_region);
    auto a=std::make_unique<terrain::TerrainLab>(old,cfg);
    auto b=std::make_unique<terrain::TerrainLab>(corrected,corrected_cfg);
    auto m=std::make_unique<terrain::TerrainLab>(masked,corrected_cfg);
    auto roof=std::make_unique<terrain::TerrainLab>(roofed,corrected_cfg);
    terrain::Contact reference; reference.left=140;reference.width=32;
    reference.normal_load=1;reference.out_of_plane_width=6;
    for (auto* owner:{a.get(),b.get(),m.get(),roof.get()}) {
        const auto observed=owner->apply(reference,{4096,0});
        require(observed.supported_columns==32 && observed.removed_cells==0,
                "actual unloaded datum of the bearing span");
    }
    for (auto* w:{&old,&corrected,&masked,&roofed}) {
        // A controlled pre-existing rut with all removed cells retained.
        for (int x=154;x<159;++x) for (int y=64;y<67;++y)
            require(w->relocate_stored_cell(x,y,100+x-154,63-(y-64)),"native rut preparation");
    }
    masked.configure_transient_obstacles(cfg.prepared_region);
    for (int x=154;x<159;++x)
        require(masked.set_transient_obstacle(x,66,1),"occupancy across rut berths");
    // Actual Mammoth traces have a chassis roof above the contact-level
    // clearance. An observed rut below that roof remains a valid berth.
    roofed.configure_transient_obstacles(cfg.prepared_region);
    for (int x=140;x<172;++x) for (int y=46;y<=59;++y)
        require(roofed.set_transient_obstacle(x,y,1),"overhead hull occupancy");
    terrain::Contact c; c.left=142;c.width=11;c.out_of_plane_width=6;
    c.normal_load=3000;c.slip_q8=-512;
    terrain::FleetBatch batch;batch.status=terrain::FleetStatus::Ok;batch.assembly_count=1;batch.count=2;
    auto other=c;other.left=161;other.normal_load=1;other.slip_q8=0;
    batch.contacts[0]={1,1,0,c};batch.contacts[1]={1,1,1,other};
    const auto x=terrain::apply_fleet(*a,batch,false),y=terrain::apply_fleet(*b,batch,false),
               z=terrain::apply_fleet(*m,batch,false), h=terrain::apply_fleet(*roof,batch,false);
    require(h.ok && h.bearing_redistribution_moves==y.bearing_redistribution_moves &&
            h.bearing_redistribution_moves>0 && h.examined_cells<=terrain::kFleetBudget.examinations,
            "known downhill berth below a real occupancy roof uses only its clear route");
    require(x.ok && y.ok && z.ok && y.removed_cells>0 && y.bearing_redistribution_moves>0,
        "real budgeted downhill relocation into existing rut");
    require(y.bearing_redistribution_moves<=y.removed_cells && z.bearing_redistribution_moves==0,
        "no additional movement credit; occupied rut cannot receive material");
    int filled=0;
    for (int col=154;col<159;++col) for (int row=64;row<67;++row)
        filled+=corrected.stored_material(col,row)!=Material::Empty;
    require(filled==static_cast<int>(y.bearing_redistribution_moves),"measured rut volume improved");
    for (auto* w:{&old,&corrected,&masked,&roofed})
        require(census(*w,cfg.prepared_region)==inventory,"exact native tuple conservation");
    const auto state=b->save_state();std::string error;
    auto matching=std::make_unique<terrain::TerrainLab>(corrected,corrected_cfg);
    require(matching->restore_state(state,error) && matching->state_hash()==b->state_hash(),"bearing profile continuation");
    auto wrong=std::make_unique<terrain::TerrainLab>(corrected,cfg);
    require(!wrong->restore_state(state,error),"old profile refuses new transport continuation");
    // A missing station expands only transport geometry, never support/load.
    std::array<terrain::FleetTrackRow,4> wire{};
    for (std::size_t i=0;i<wire.size();++i) {
        auto& row=wire[i];row.assembly=1;row.generation=1;
        row.track.station=static_cast<unsigned>(i/2);row.track.side=static_cast<unsigned>(i%2);
        row.track.x=i<2?147:170;row.track.y=64;row.track.tangent_x=1;
        row.track.length=11;row.track.width=3;row.track.load=i<2?100:0;
        row.track.contact=row.track.native_support=i<2;
    }
    const auto old_projection=terrain::project_fleet_contacts(wire,cfg.prepared_region);
    const auto projection=terrain::project_fleet_contacts(wire,cfg.prepared_region,8.0,true);
    require(old_projection.count==1 && projection.count==1 && !old_projection.contacts[0].transport_valid &&
        projection.contacts[0].transport_valid && projection.contacts[0].transport.right==174 &&
        old_projection.contacts[0].contact.normal_load==projection.contacts[0].contact.normal_load &&
        old_projection.contacts[0].contact.width==projection.contacts[0].contact.width,
        "extended stations protect transport span without fictitious bearing");
    std::cout<<"BEARING_REDISTRIBUTION_NATIVE "<<x.removed_cells<<' '<<y.removed_cells<<' '<<
        y.bearing_redistribution_moves<<' '<<z.bearing_redistribution_moves<<' '<<filled<<' '<<h.bearing_redistribution_moves<<'\n';
}

void bearing_redistribution_equalizes_inside_loaded_station() {
    terrain::LabConfig cfg;
    cfg.pressure_consolidation=true; cfg.gravity_bounded_berms=true;
    cfg.bearing_redistribution=true;
    cfg.scan_up=2; cfg.scan_down=32; cfg.examination_budget=4096; cfg.move_budget=8;
    World world(world_config()); seed_bed(world,cfg,Material::PackedEarth);
    const auto inventory=census(world,cfg.prepared_region);
    auto lab=std::make_unique<terrain::TerrainLab>(world,cfg);
    terrain::Contact reference; reference.left=140; reference.width=11;
    reference.normal_load=1; reference.out_of_plane_width=6;
    const auto datum=lab->apply(reference,{4096,0});
    require(datum.supported_columns==11 && datum.removed_cells==0,
        "loaded station establishes its exact historical datum");
    for (int x=145;x<148;++x) for (int y=64;y<67;++y)
        require(world.relocate_stored_cell(x,y,100+x-145,63-(y-64)),
            "prepare retained intra-station rut payload");
    world.configure_transient_obstacles(cfg.prepared_region);
    for (int x=140;x<151;++x) for (int y=46;y<=59;++y)
        require(world.set_transient_obstacle(x,y,1),"real overhead chassis mask");
    terrain::Contact c=reference;c.normal_load=3000;c.slip_q8=-512;
    const terrain::TransportFootprint footprint{140,150};
    const auto result=lab->apply(c,{4096,8},nullptr,0,&footprint);
    require(result.outcome==terrain::ContactOutcome::Applied && result.removed_cells>0 &&
        result.bearing_redistribution_moves>0 && result.bearing_redistribution_moves<=result.removed_cells,
        "full loaded station redistributes real requested soil into its own depressed columns");
    int filled=0;
    for (int x=145;x<148;++x) for (int y=64;y<67;++y)
        filled+=world.stored_material(x,y)!=Material::Empty;
    require(filled==static_cast<int>(result.bearing_redistribution_moves),
        "only measured below-datum intra-station berths receive bearing fills");
    require(census(world,cfg.prepared_region)==inventory,
        "intra-station bearing redistribution preserves every native tuple");
    std::cout<<"BEARING_INTRA_STATION_NATIVE "<<result.removed_cells<<' '<<
        result.bearing_redistribution_moves<<' '<<filled<<'\n';
}

void bearing_redistribution_defers_per_assembly_to_tool_owner() {
    terrain::LabConfig cfg;
    cfg.pressure_consolidation=true; cfg.gravity_bounded_berms=true;
    cfg.bearing_redistribution=true;
    cfg.scan_up=2; cfg.scan_down=32; cfg.examination_budget=4096; cfg.move_budget=8;
    World allowed(world_config()), owned(world_config()), neighbour(world_config());
    for (auto* w:{&allowed,&owned,&neighbour}) seed_bed(*w,cfg,Material::PackedEarth);
    const auto inventory=census(allowed,cfg.prepared_region);
    auto a=std::make_unique<terrain::TerrainLab>(allowed,cfg);
    auto o=std::make_unique<terrain::TerrainLab>(owned,cfg);
    auto n=std::make_unique<terrain::TerrainLab>(neighbour,cfg);
    terrain::Contact reference; reference.left=140; reference.width=11;
    reference.normal_load=1; reference.out_of_plane_width=6;
    for (auto* lab:{a.get(),o.get(),n.get()}) {
        const auto datum=lab->apply(reference,{4096,0});
        require(datum.supported_columns==11 && datum.removed_cells==0,
            "per-assembly ownership witness establishes exact loaded datum");
    }
    for (auto* w:{&allowed,&owned,&neighbour})
        for (int x=145;x<148;++x) for (int y=64;y<67;++y)
            require(w->relocate_stored_cell(x,y,100+x-145,63-(y-64)),
                "per-assembly ownership witness prepares retained rut payload");
    terrain::Contact contact=reference;contact.normal_load=3000;contact.slip_q8=-512;
    terrain::FleetBatch first; first.status=terrain::FleetStatus::Ok;
    first.assembly_count=1; first.count=1;
    first.contacts[0]={1,1,0,contact,{140,150},true};
    terrain::FleetBatch second=first; second.contacts[0].assembly=2;
    const auto bearing=terrain::apply_fleet(*a,first,false,0U);
    const auto tool_owned=terrain::apply_fleet(*o,first,false,1U);
    const auto independent_neighbour=terrain::apply_fleet(*n,second,false,1U);
    require(bearing.ok && tool_owned.ok && independent_neighbour.ok &&
        bearing.bearing_redistribution_moves>0 &&
        tool_owned.bearing_redistribution_moves==0 &&
        independent_neighbour.bearing_redistribution_moves==bearing.bearing_redistribution_moves,
        "tool ownership suppresses bearing only for the matching assembly");
    require(tool_owned.removed_cells>0 && tool_owned.removed_cells<=terrain::kFleetBudget.moves &&
        tool_owned.examined_cells<=terrain::kFleetBudget.examinations,
        "tool-owned assembly retains ordinary conservative pressure/berm deformation");
    require(census(allowed,cfg.prepared_region)==inventory &&
        census(owned,cfg.prepared_region)==inventory &&
        census(neighbour,cfg.prepared_region)==inventory,
        "per-assembly bearing ownership preserves complete native payload");
    std::cout<<"BEARING_OWNER_MASK_NATIVE "<<bearing.removed_cells<<' '<<
        bearing.bearing_redistribution_moves<<' '<<tool_owned.removed_cells<<' '<<
        tool_owned.bearing_redistribution_moves<<' '<<independent_neighbour.removed_cells<<' '<<
        independent_neighbour.bearing_redistribution_moves<<'\n';
}

void bearing_repeated_sweep() {
    terrain::LabConfig cfg;
    cfg.pressure_consolidation=true;cfg.gravity_bounded_berms=true;
    cfg.scan_up=2;cfg.scan_down=32;cfg.examination_budget=4096;cfg.move_budget=8;
    auto candidate_cfg=cfg;candidate_cfg.bearing_redistribution=true;
    World old(world_config()),candidate(world_config());
    for (auto* w:{&old,&candidate}) seed_bed(*w,cfg,Material::PackedEarth);
    auto a=std::make_unique<terrain::TerrainLab>(old,cfg);
    auto b=std::make_unique<terrain::TerrainLab>(candidate,candidate_cfg);
    const auto inventory=census(old,cfg.prepared_region);
    const auto height=[](const World& w,std::int64_t x){
        for (int y=32;y<128;++y) if (w.stored_material(x,y)!=Material::Empty) return y;
        return 128;
    };
    std::uint64_t old_moves=0,new_moves=0,rut_fills=0;
    for (int pass=0;pass<6;++pass) {
        for (int step=0;step<48;++step) {
            const int origin=pass%2==0?90+step:137-step;
            for (int profile=0;profile<2;++profile) {
                auto& w=profile==0?old:candidate;auto& lab=profile==0?*a:*b;
                terrain::FleetBatch batch;batch.status=terrain::FleetStatus::Ok;batch.assembly_count=1;batch.count=4;
                for (std::size_t station=0;station<4;++station) {
                    terrain::Contact c;c.left=origin+static_cast<std::int64_t>(station)*15;
                    c.width=11;c.out_of_plane_width=6;c.surface_y=height(w,c.left+5);
                    c.normal_load=5200;c.velocity_q8=pass%2==0?128:-128;
                    c.slip_q8=pass%2==0?64:-64;
                    batch.contacts[station]={1,1,static_cast<std::uint32_t>(station),c};
                }
                const auto result=terrain::apply_fleet(lab,batch,false);
                require(result.ok && result.removed_cells<=48 && result.examined_cells<=24576,
                    "repeated load full-fleet work bounds");
                if (profile==0) old_moves+=result.removed_cells;
                else { new_moves+=result.removed_cells;rut_fills+=result.bearing_redistribution_moves; }
            }
        }
        int peak_old=0,peak_new=0,rut_old=0,rut_new=0,relief_old=0,relief_new=0;
        for (int x=90;x<193;++x) {
            const auto h0=height(old,x),h1=height(candidate,x);
            peak_old=std::max(peak_old,64-h0);peak_new=std::max(peak_new,64-h1);
            rut_old=std::max(rut_old,h0-64);rut_new=std::max(rut_new,h1-64);
            relief_old+=std::abs(h0-64);relief_new+=std::abs(h1-64);
        }
        require(peak_new<peak_old && rut_new<rut_old && relief_new<relief_old,
            "each matched sweep reduces actual deposited peak, rut and integrated relief");
        std::cout<<"BEARING_SWEEP "<<pass+1<<' '<<old_moves<<' '<<new_moves<<' '<<rut_fills<<' '<<
            peak_old<<' '<<peak_new<<' '<<rut_old<<' '<<rut_new<<' '<<relief_old<<' '<<relief_new<<'\n';
    }
    require(new_moves>0 && rut_fills>0,"real repeated-load redistribution, not deformation disable");
    require(census(old,cfg.prepared_region)==inventory && census(candidate,cfg.prepared_region)==inventory,
        "repeated full-footprint payload conservation");
}

void stationary_load_settles_and_spin_stays_local() {
    terrain::LabConfig config;
    World pressure_world(world_config());
    World slip_world(world_config());
    seed_bed(pressure_world, config);
    seed_bed(slip_world, config);
    auto pressure_owner = std::make_unique<terrain::TerrainLab>(pressure_world, config);
    auto slip_owner = std::make_unique<terrain::TerrainLab>(slip_world, config);
    auto& pressure = *pressure_owner;
    auto& slip = *slip_owner;
    const auto before = census(slip_world, config.prepared_region);
    terrain::Contact plate;
    plate.width = 16;
    plate.normal_load = 8192;
    plate.velocity_q8 = 0;
    terrain::Contact spinning = plate;
    spinning.slip_q8 = 2048;
    std::uint64_t pressure_total = 0, late_pressure = 0, shear_total = 0;
    for (int tick = 0; tick < 1000; ++tick) {
        const auto a = pressure.apply(plate);
        spinning.slip_q8 = (tick & 1) == 0 ? 2048 : -2048;
        spinning.pivot = tick % 7 == 0;
        const auto b = slip.apply(spinning);
        require(a.outcome == terrain::ContactOutcome::Applied &&
                b.outcome == terrain::ContactOutcome::Applied,
                "stationary long-run calls retain local owner");
        check_receipt(a, config);
        check_receipt(b, config);
        pressure_total += a.move_count;
        shear_total += b.shear_moves;
        if (tick >= 900) late_pressure += a.move_count;
    }
    require(pressure_total > 0 && late_pressure == 0,
            "stationary normal load reaches finite deformation instead of mining forever");
    require(shear_total > 0, "stationary relative slip actually excavates");
    require(maximum_depth(pressure_world, plate) <= 32 &&
            maximum_depth(slip_world, spinning) <= 32,
            "pressure and unlimited spinning retain explicit depth bound");
    require(census(slip_world, config.prepared_region) == before,
            "long pivot/reversal sequence conserves complete native payloads");
}

void slip_causally_changes_native_geometry() {
    terrain::LabConfig config;
    World still_world(world_config()), spin_world(world_config());
    seed_bed(still_world, config);
    seed_bed(spin_world, config);
    auto still_owner = std::make_unique<terrain::TerrainLab>(still_world, config);
    auto spin_owner = std::make_unique<terrain::TerrainLab>(spin_world, config);
    auto& still = *still_owner;
    auto& spin = *spin_owner;
    terrain::Contact control;
    control.width = 16;
    // Pressure 16 is below loose Sand's bearing threshold. A matched slip
    // intervention must cause real displacement independently of pressure.
    control.normal_load = 256;
    control.velocity_q8 = 0;
    terrain::Contact intervention = control;
    intervention.slip_q8 = 512;
    const auto native_start = positions(still_world, config.prepared_region);
    std::uint64_t control_moves = 0, intervention_moves = 0;
    for (int step = 0; step < 12; ++step) {
        const auto a = still.apply(control);
        const auto b = spin.apply(intervention);
        check_receipt(a, config);
        check_receipt(b, config);
        control_moves += a.move_count;
        intervention_moves += b.move_count;
    }
    require(control_moves == 0 && positions(still_world, config.prepared_region) == native_start,
            "matched below-bearing zero-slip control leaves native geometry unchanged");
    require(intervention_moves > 0 && maximum_depth(spin_world, intervention) > 0 &&
            positions(spin_world, config.prepared_region) != native_start,
            "slip intervention excavates native cells rather than only relabeling pressure credit");
    require(census(still_world, config.prepared_region) == census(spin_world, config.prepared_region),
            "causal slip excavation retains every original material tuple");
}

void invalid_zero_tiny_and_extreme_contacts() {
    terrain::LabConfig config;
    World world(world_config());
    seed_bed(world, config);
    auto lab_owner = std::make_unique<terrain::TerrainLab>(world, config);
    auto& lab = *lab_owner;
    const auto unchanged = positions(world, config.prepared_region);
    const auto expect_no_change = [&](terrain::Contact contact, bool must_refuse) {
        const auto result = lab.apply(contact);
        require(!must_refuse || result.outcome != terrain::ContactOutcome::Applied,
                "invalid contact is explicitly refused");
        require(result.move_count == 0 && positions(world, config.prepared_region) == unchanged,
                "refused or zero-duration/load input leaves exact native state unchanged");
        check_receipt(result, config);
    };
    terrain::Contact contact;
    contact.normal_load = 0;
    contact.slip_q8 = 4096;
    expect_no_change(contact, false);
    contact.normal_load = 8192;
    contact.duration_q8 = 0;
    expect_no_change(contact, false);
    contact.duration_q8 = 256;
    contact.width = 0;
    expect_no_change(contact, true);
    contact.width = 16;
    contact.out_of_plane_width = 0;
    expect_no_change(contact, true);
    contact.out_of_plane_width = 1;
    contact.normal_load = std::numeric_limits<std::uint32_t>::max();
    expect_no_change(contact, true);
    contact.normal_load = 1024;
    contact.velocity_q8 = std::numeric_limits<std::int32_t>::min();
    expect_no_change(contact, true);
    contact.velocity_q8 = 16'385;
    expect_no_change(contact, true);
    contact.velocity_q8 = 0;
    contact.slip_q8 = std::numeric_limits<std::int32_t>::max();
    expect_no_change(contact, true);
    contact.slip_q8 = 0;
    contact.left = std::numeric_limits<std::int64_t>::max();
    expect_no_change(contact, true);
    contact.left = 80;
    contact.surface_y = std::numeric_limits<std::int64_t>::min();
    expect_no_change(contact, true);
    contact.surface_y = 64;
    contact.width = 1;
    contact.normal_load = 1;
    const auto tiny = lab.apply(contact);
    require(tiny.outcome == terrain::ContactOutcome::Applied && tiny.supported_columns == 1,
            "valid one-cell footprint is supported without division failure");
    check_receipt(tiny, config);
    require(tiny.traction_capacity_q8 > 0 && tiny.traction_q8 == 0,
            "zero-slip support retains available grip without inventing mobilized shear");
    contact.normal_load = 1'000'000;
    const auto saturated = lab.apply(contact);
    require(saturated.outcome == terrain::ContactOutcome::Applied &&
            saturated.constitutive_clamped && saturated.depth_limited,
            "maximum admitted one-cell load explicitly reports pressure and depth saturation");
    check_receipt(saturated, config);
    contact.width = 16;
    contact.normal_load = 8192;
    contact.velocity_q8 = 16'384;
    contact.slip_q8 = -16'384;
    const auto fast = lab.apply(contact);
    require(fast.outcome == terrain::ContactOutcome::Applied, "maximum admitted speed accepted");
    check_receipt(fast, config);
}

void constructor_and_world_lifetime_refusals() {
    for (int variant = 0; variant < 4; ++variant) {
        World world(world_config());
        terrain::LabConfig config;
        if (variant == 0) config.world_bounds.width = 0;
        if (variant == 1) config.prepared_region.x = 1000;
        if (variant == 2) config.move_budget = 129;
        if (variant == 3) config.prepared_region.x = std::numeric_limits<std::int64_t>::max();
        bool refused = false;
        try { auto invalid = std::make_unique<terrain::TerrainLab>(world, config); (void)invalid; }
        catch (const std::invalid_argument&) { refused = true; }
        require(refused && world.chunk_count() == 0, "invalid lab config refused before reservation");
    }
    terrain::LabConfig config;
    World world(world_config());
    seed_bed(world, config);
    auto lab_owner = std::make_unique<terrain::TerrainLab>(world, config);
    auto& lab = *lab_owner;
    const auto result = lab.apply(terrain::Contact{});
    require(result.outcome == terrain::ContactOutcome::Applied, "initial owner admitted");
    world.clear();
    require(lab.apply(terrain::Contact{}).outcome == terrain::ContactOutcome::WorldUnavailable &&
            world.chunk_count() == 0, "cleared World cannot reuse old soil owner/history");
    World failed(world_config());
    seed_bed(failed, config);
    auto failed_lab_owner = std::make_unique<terrain::TerrainLab>(failed, config);
    auto& failed_lab = *failed_lab_owner;
    failed.quarantine_external_coupling();
    require(failed_lab.apply(terrain::Contact{}).outcome == terrain::ContactOutcome::WorldUnavailable,
            "failed native World refuses terrain coupling");
}

void world_size_does_not_expand_contact_work() {
    terrain::LabConfig small;
    terrain::LabConfig large = small;
    large.world_bounds = {0, 0, 8192, 1024};
    World small_world(world_config()), large_world(world_config());
    seed_bed(small_world, small);
    seed_bed(large_world, large);
    auto a_owner = std::make_unique<terrain::TerrainLab>(small_world, small);
    auto b_owner = std::make_unique<terrain::TerrainLab>(large_world, large);
    auto& a = *a_owner;
    auto& b = *b_owner;
    const auto small_chunks = small_world.chunk_count();
    const auto large_chunks = large_world.chunk_count();
    terrain::Contact contact;
    contact.width = 24;
    contact.normal_load = 4096;
    contact.slip_q8 = 1024;
    for (int pass = 0; pass < 20; ++pass) {
        contact.left = 64 + (pass % 4) * 16;
        const auto ra = a.apply(contact);
        const auto rb = b.apply(contact);
        check_receipt(ra, small);
        check_receipt(rb, large);
        require(ra.examined_cells == rb.examined_cells && ra.history_probes == rb.history_probes &&
                ra.move_count == rb.move_count && ra.mean_compaction_q8 == rb.mean_compaction_q8,
                "8192x1024 dimensions do not change identical local contact work");
    }
    require(positions(small_world, small.prepared_region) ==
            positions(large_world, large.prepared_region), "large-world local result matches");
    require(small_world.chunk_count() == small_chunks && large_world.chunk_count() == large_chunks,
            "both domains use construction-time residency only");
    const auto before = positions(large_world, large.prepared_region);
    contact.left = 8000;
    const auto outside = b.apply(contact);
    require(outside.outcome == terrain::ContactOutcome::OutsidePreparedRegion &&
            large_world.chunk_count() == large_chunks &&
            positions(large_world, large.prepared_region) == before,
            "out-of-prepared contact cannot trigger hidden chunk expansion");
}

void low_budget_and_rock_control() {
    terrain::LabConfig config;
    config.examination_budget = 32;
    config.move_budget = 1;
    World world(world_config());
    seed_bed(world, config);
    auto lab_owner = std::make_unique<terrain::TerrainLab>(world, config);
    auto& lab = *lab_owner;
    const auto before = census(world, config.prepared_region);
    terrain::Contact contact;
    contact.normal_load = 8192;
    contact.slip_q8 = 2048;
    const auto result = lab.apply(contact);
    check_receipt(result, config);
    require(result.work_limited && census(world, config.prepared_region) == before,
            "read-budget exhaustion is visible and conservative");
    config = {};
    World rock(world_config());
    seed_bed(rock, config, Material::GraniteBlock);
    auto rock_lab_owner = std::make_unique<terrain::TerrainLab>(rock, config);
    auto& rock_lab = *rock_lab_owner;
    const auto rock_before = positions(rock, config.prepared_region);
    contact.normal_load = 1'000'000;
    contact.slip_q8 = 16'384;
    for (int step = 0; step < 10; ++step) {
        const auto rigid = rock_lab.apply(contact);
        check_receipt(rigid, config);
        require(rigid.outcome == terrain::ContactOutcome::Applied &&
                rigid.move_count == 0 && rigid.support_q8 == 256,
                "rock control retains rigid bearing without excavation");
    }
    require(positions(rock, config.prepared_region) == rock_before,
            "maximum load/slip cannot relocate authoritative rock");
}

void exact_checkpoint_continuation_and_refusal() {
    terrain::LabConfig config;
    const auto execution = world_config();
    World world(execution);
    seed_bed(world, config);
    auto original_owner = std::make_unique<terrain::TerrainLab>(world, config);
    auto& original = *original_owner;
    terrain::Contact contact;
    contact.width = 12;
    contact.normal_load = 512;
    contact.slip_q8 = 37;
    contact.duration_q8 = 101;
    for (int step = 0; step < 7; ++step) {
        contact.left = 72 + (step % 3) * 8;
        check_receipt(original.apply(contact), config);
    }
    const auto physical = world.save_physical_state();
    const auto metadata = original.save_state();
    require(!physical.empty() && !metadata.empty(), "native and soil state both saved");
    auto restored_world = World::restore_physical_state(execution, physical);
    auto restored_owner = std::make_unique<terrain::TerrainLab>(*restored_world, config);
    auto& restored = *restored_owner;
    std::string error;
    require(restored.restore_state(metadata, error), "matching soil/native checkpoint admitted");
    require(original.state_hash() == restored.state_hash() &&
            world.physical_state_hash() == restored_world->physical_state_hash(),
            "restored checkpoint reproduces both exact state hashes");
    for (int step = 0; step < 32; ++step) {
        contact.left = 72 + (step % 3) * 8;
        contact.slip_q8 = (step & 1) == 0 ? 73 : -91;
        contact.velocity_q8 = (step & 1) == 0 ? 128 : -128;
        contact.pivot = step % 5 == 0;
        const auto first = original.apply(contact);
        const auto second = restored.apply(contact);
        require(first.move_count == second.move_count &&
                first.examined_cells == second.examined_cells &&
                first.mean_compaction_q8 == second.mean_compaction_q8 &&
                first.support_q8 == second.support_q8,
                "fractional/reversal continuation produces same receipts");
        if (step % 4 == 0) {
            const auto ra = original.recover(9, 7);
            const auto rb = restored.recover(9, 7);
            require(ra.moved_cells == rb.moved_cells && ra.examined_cells == rb.examined_cells,
                    "recovery cursor and phase continue identically");
        }
        require(original.state_hash() == restored.state_hash() &&
                world.physical_state_hash() == restored_world->physical_state_hash(),
                "all future state remains exact after fresh-owner restore");
    }

    const auto saved_now = original.save_state();
    const auto prior_hash = original.state_hash();
    const auto physical_hash = world.physical_state_hash();
    auto corrupt = saved_now;
    corrupt[corrupt.size() / 2] ^= 0x80U;
    require(!original.restore_state(corrupt, error) && !error.empty() &&
            original.state_hash() == prior_hash && world.physical_state_hash() == physical_hash,
            "corrupt soil state refused atomically with explanation");
    corrupt.assign(saved_now.begin(), saved_now.begin() + static_cast<std::ptrdiff_t>(saved_now.size() / 2));
    require(!original.restore_state(corrupt, error) && original.state_hash() == prior_hash,
            "truncated soil state refused atomically");
    auto foreign_world = World::restore_physical_state(execution, physical);
    foreign_world->set(10, 10, Material::Metal);
    auto foreign_owner = std::make_unique<terrain::TerrainLab>(*foreign_world, config);
    auto& foreign = *foreign_owner;
    const auto foreign_hash = foreign.state_hash();
    require(!foreign.restore_state(metadata, error) && !error.empty() &&
            foreign.state_hash() == foreign_hash, "wrong native companion cannot adopt soil history");
    auto different_world = World::restore_physical_state(execution, physical);
    auto different_config = config;
    different_config.examination_budget /= 2;
    auto different_owner = std::make_unique<terrain::TerrainLab>(*different_world, different_config);
    auto& different = *different_owner;
    require(!different.restore_state(metadata, error) && !error.empty(),
            "checkpoint cannot silently change local work policy");
}

void recovery_conservation_and_history_invalidation() {
    terrain::LabConfig config;
    World world(world_config());
    seed_bed(world, config);
    auto lab_owner = std::make_unique<terrain::TerrainLab>(world, config);
    auto& lab = *lab_owner;
    terrain::Contact contact;
    contact.normal_load = 8192;
    contact.slip_q8 = 2048;
    for (int step = 0; step < 12; ++step) (void)lab.apply(contact);
    const auto before = census(world, config.prepared_region);
    const auto chunks = world.chunk_count();
    for (int step = 0; step < 64; ++step) {
        const auto report = lab.recover(64, 8);
        require(report.columns_visited <= 8 && report.examined_cells <= config.examination_budget,
                "recovery visits only bounded active columns");
        require(report.removed_cells == report.deposited_cells &&
                report.removed_cells == report.moved_cells && report.lost_cells == 0,
                "recovery accounts conservative moves");
    }
    const auto deferred = lab.recover(std::numeric_limits<std::uint32_t>::max(), 8);
    require(deferred.columns_visited > 1 &&
            static_cast<std::uint64_t>(deferred.deferred_ticks) >
                std::numeric_limits<std::uint32_t>::max(),
            "multi-column deferred recovery time is reported without 32-bit wraparound");
    require(census(world, config.prepared_region) == before && world.chunk_count() == chunks,
            "local recovery preserves payloads and reservation");
    for (auto y = std::int64_t{32}; y < 112; ++y)
        for (auto x = contact.left; x < contact.left + contact.width; ++x)
            world.set(x, y, y >= 64 ? Material::Sand : Material::Empty);
    lab.invalidate_history({contact.left, 32, contact.width, 80});
    contact.normal_load = 1;
    contact.slip_q8 = 0;
    const auto fresh = lab.apply(contact);
    require(fresh.outcome == terrain::ContactOutcome::Applied &&
            fresh.mean_compaction_q8 < 256 && fresh.max_sinkage_q8 == 0,
            "explicit same-material edit invalidation removes stale traffic memory");
}

void wet_sediment_and_vegetation_boundary() {
    terrain::LabConfig config;
    World dry_world(world_config()), wet_world(world_config());
    seed_bed(dry_world, config);
    seed_bed(wet_world, config);
    require(wet_world.set_cell_state(79, 64, Material::Water, 137, 0),
            "wet sediment uses real partial native Water beside Sand");
    auto dry_owner = std::make_unique<terrain::TerrainLab>(dry_world, config);
    auto wet_owner = std::make_unique<terrain::TerrainLab>(wet_world, config);
    auto& dry = *dry_owner;
    auto& wet = *wet_owner;
    const auto wet_inventory = census(wet_world, config.prepared_region);
    terrain::Contact contact;
    contact.left = 80;
    contact.width = 1;
    contact.normal_load = 64;
    const auto dry_response = dry.apply(contact);
    const auto wet_response = wet.apply(contact);
    require(dry_response.outcome == terrain::ContactOutcome::Applied &&
            wet_response.outcome == terrain::ContactOutcome::Applied &&
            wet_response.support_q8 < dry_response.support_q8,
            "native Water adjacency causally weakens Sand support");
    check_receipt(wet_response, config);
    require(census(wet_world, config.prepared_region) == wet_inventory &&
            wet_world.stored_state_a(79, 64) == 137,
            "wet response neither consumes Water nor invents a new soil identity");

    World covered_world(world_config());
    seed_bed(covered_world, config);
    contact.width = 16;
    contact.normal_load = 8192;
    contact.slip_q8 = 512;
    for (auto x = contact.left; x < contact.left + contact.width; ++x)
        require(covered_world.set_cell_state(x, 64, Material::Plant, 96, 24),
                "seed existing native ground cover");
    auto covered_owner = std::make_unique<terrain::TerrainLab>(covered_world, config);
    auto& covered = *covered_owner;
    const auto cover_inventory = census(covered_world, config.prepared_region);
    std::uint32_t crushed = 0;
    for (int step = 0; step < 4; ++step) {
        const auto result = covered.apply(contact);
        check_receipt(result, config);
        crushed += result.cover_crushed;
    }
    bool exposed = false;
    for (auto x = contact.left; x < contact.left + contact.width; ++x)
        exposed = exposed || covered_world.stored_material(x, 64) != Material::Plant;
    require(crushed > 0 && exposed,
            "existing vegetation is physically displaced with an explicit cover-damage hook");
    (void)covered.recover(64, 64);
    require(census(covered_world, config.prepared_region) == cover_inventory,
            "ground-cover handling preserves biomass and leaves regrowth to flora owner");
}

void granular_stone_cannot_excavate_braced_stone() {
    terrain::LabConfig config;
    World world(world_config());
    seed_bed(world, config, Material::Stone);
    terrain::Contact contact;
    contact.width = 16;
    contact.normal_load = 8192;
    contact.slip_q8 = 4096;
    for (auto x = contact.left; x < contact.left + contact.width; ++x)
        require(world.set_cell_state(x, 64, Material::Stone, 0, 1),
                "granular Stone layer over brace-aware Stone");
    auto lab_owner = std::make_unique<terrain::TerrainLab>(world, config);
    auto& lab = *lab_owner;
    const auto before = census(world, config.prepared_region);
    std::uint32_t moved = 0;
    for (int step = 0; step < 12; ++step) {
        const auto result = lab.apply(contact);
        check_receipt(result, config);
        moved += result.move_count;
        for (auto x = contact.left; x < contact.left + contact.width; ++x)
            require(world.stored_material(x, 65) == Material::Stone &&
                    world.stored_state_b(x, 65) == 0,
                    "subsurface braced Stone is never treated as granular by Material ID alone");
    }
    require(moved > 0 && moved <= contact.width && census(world, config.prepared_region) == before,
            "only the existing granular Stone layer may be displaced");
}

void native_ticks_between_contacts() {
    terrain::LabConfig config;
    const std::array<Material, 6> beds{{Material::Sand, Material::Paste, Material::RawClay,
        Material::PackedSnow, Material::Plant, Material::Sand}};
    for (std::size_t fixture = 0; fixture < beds.size(); ++fixture) {
        World world(world_config());
        seed_bed(world, config, beds[fixture] == Material::Plant ? Material::Sand : beds[fixture]);
        if (beds[fixture] == Material::Plant) {
            for (std::int64_t x = 64; x < 128; ++x)
                require(world.set_cell_state(x, 64, Material::Plant, 96, 24), "native flora cover");
        }
        if (fixture == beds.size() - 1)
            require(world.set_cell_state(79, 64, Material::Water, 137, 0), "native wet interface");
        for (std::int64_t x = 0; x < 256; ++x) world.set(x, 159, Material::Wall);
        for (std::int64_t y = 0; y < 160; ++y) {
            world.set(0, y, Material::Wall);
            world.set(255, y, Material::Wall);
        }
        auto lab_owner = std::make_unique<terrain::TerrainLab>(world, config);
        auto& lab = *lab_owner;
        if (fixture == 0) {
            for (int quiet = 0; quiet < 24; ++quiet) (void)world.tick();
            require(world.active_chunk_count() == 0, "bounded flat Sand control actually sleeps");
        }
        terrain::Contact contact;
        contact.normal_load = 2048;
        contact.slip_q8 = 512;
        for (int step = 0; step < 8; ++step) {
            contact.left = 80 + (step % 3) * 8;
            const auto before_contact = census(world, config.prepared_region);
            const auto chunks = world.chunk_count();
            const auto result = lab.apply(contact);
            check_receipt(result, config);
            require(result.outcome == terrain::ContactOutcome::Applied &&
                    census(world, config.prepared_region) == before_contact &&
                    world.chunk_count() == chunks,
                    "interleaved native evolution cannot weaken per-contact conservation");
            if (result.move_count != 0)
                require(world.active_chunk_count() > 0, "real relocation wakes native cellular terrain");
            // Native gravity/chemistry own this interval; compare inventories
            // only within the next contact, never deny legitimate native change.
            const auto before_tick = world.completed_tick_index();
            (void)world.tick();
            require(!world.has_failed() && world.completed_tick_index() == before_tick + 1,
                    "ordinary native tick completes between neutral contacts");
        }
    }
}

void history_capacity_has_explicit_incomplete_metrics() {
    terrain::LabConfig config;
    config.world_bounds = {0, 0, 8192, 128};
    config.prepared_region = config.world_bounds;
    World world(world_config());
    for (std::int64_t x = 0; x < 8192; ++x) world.set(x, 64, Material::Sand);
    auto lab_owner = std::make_unique<terrain::TerrainLab>(world, config);
    auto& lab = *lab_owner;
    terrain::Contact contact;
    contact.width = 128;
    contact.normal_load = 1;
    contact.velocity_q8 = 0;
    bool refused_history = false;
    for (std::int64_t x = 0; x < 8192; x += 128) {
        contact.left = x;
        const auto result = lab.apply(contact);
        check_receipt(result, config);
        require(result.move_count == 0 && lab.history_count() <= config.history_capacity,
                "sparse history never grows beyond its fixed capacity");
        if (result.history_limited) {
            refused_history = true;
            require(!result.metrics_complete, "missing history cannot masquerade as complete zero-valued metrics");
        }
    }
    require(refused_history && lab.history_count() == config.history_capacity,
            "large-world route explicitly reaches finite history admission limit");
}

void lower_edge_recovery_checkpoint() {
    terrain::LabConfig config;
    const auto execution = world_config();
    World world(execution);
    world.set(80, 158, Material::Sand);
    world.set(80, 159, Material::Wall);
    auto lab_owner = std::make_unique<terrain::TerrainLab>(world, config);
    auto& lab = *lab_owner;
    terrain::Contact contact;
    contact.width = 1;
    contact.surface_y = 158;
    contact.normal_load = 1;
    contact.velocity_q8 = 0;
    require(lab.apply(contact).outcome == terrain::ContactOutcome::Applied,
            "lower-edge soil history registers without excavation");
    const auto recovery = lab.recover(4, 1);
    require(recovery.moved_cells == 1 &&
            (world.stored_material(79, 159) == Material::Sand ||
             world.stored_material(81, 159) == Material::Sand),
            "actual local slump reaches final prepared row");
    const auto physical = world.save_physical_state();
    const auto metadata = lab.save_state();
    auto restored_world = World::restore_physical_state(execution, physical);
    auto restored_owner = std::make_unique<terrain::TerrainLab>(*restored_world, config);
    auto& restored = *restored_owner;
    std::string error;
    require(restored.restore_state(metadata, error) && lab.state_hash() == restored.state_hash(),
            "every valid lower-edge recovery remains exactly checkpoint-restorable");
}

// Matched native specimen: the projection must produce the same conservative
// terrain response as the explicit, hand-authored Contact over the same bed.
void projected_contact_conservation() {
    terrain::LabConfig config;
    World projected_world(world_config());
    World direct_world(world_config());
    seed_bed(projected_world, config, Material::Sand, true);
    seed_bed(direct_world, config, Material::Sand, true);
    auto projected_lab = std::make_unique<terrain::TerrainLab>(projected_world, config);
    auto direct_lab = std::make_unique<terrain::TerrainLab>(direct_world, config);
    const auto before = census(projected_world, config.prepared_region);
    const auto a = terrain::TrackContactRow{0, 0, true, true, false,
        80, 64, 1, 4, 1, 2048, 0, 60};
    auto b = a; b.side = 1;
    const std::array rows{a, b};
    const auto packet = terrain::project_track_contacts(rows, 1.0);
    require(packet.status == terrain::TrackContactStatus::Ok && packet.count == 1,
            "exactly one paired station contact");
    terrain::Contact direct;
    direct.left = 78; direct.surface_y = 64; direct.width = 4;
    direct.out_of_plane_width = 2; direct.normal_load = 4096;
    direct.velocity_q8 = 0; direct.slip_q8 = 256; direct.duration_q8 = 256;
    std::uint32_t moved = 0;
    for (int tick = 0; tick < 64; ++tick) {
        const auto p = projected_lab->apply(packet.contacts[0]);
        const auto d = direct_lab->apply(direct);
        check_receipt(p, config);
        check_receipt(d, config);
        require(p.outcome == d.outcome && p.removed_cells == d.removed_cells &&
                p.examined_cells == d.examined_cells && p.mean_sinkage_q8 == d.mean_sinkage_q8 &&
                p.deposited_cells == d.deposited_cells && p.history_probes == d.history_probes &&
                p.pressure_q8 == d.pressure_q8 && p.traction_q8 == d.traction_q8 &&
                p.metrics_complete == d.metrics_complete && p.work_limited == d.work_limited &&
                p.history_limited == d.history_limited &&
                projected_lab->state_hash() == direct_lab->state_hash(),
                "projected and direct contact responses agree");
        moved += p.removed_cells;
    }
    require(moved > 0, "specimen witnesses actual native relocation");
    require(census(projected_world, config.prepared_region) == before &&
            census(direct_world, config.prepared_region) == before,
            "projected and direct cells preserve complete material payload");
    require(positions(projected_world, config.prepared_region) ==
            positions(direct_world, config.prepared_region),
            "projected and direct contacts have identical final native geometry");
}


void landscape_history_crosses_every_chunk_boundary() {
    terrain::LabConfig config;
    config.world_bounds = {0,0,8192,128};
    config.prepared_region = config.world_bounds;
    config.history_capacity = 16384;
    World world(world_config());
    for (std::int64_t x=0;x<8192;++x) world.set(x,64,Material::Sand);
    auto lab = std::make_unique<terrain::TerrainLab>(world,config);
    const auto storage = lab->history_storage_bytes();
    const auto chunks = world.chunk_count();
    terrain::Contact c;
    c.width=128; c.normal_load=1; c.velocity_q8=0;
    for (std::int64_t x=0;x<8192;x+=128) {
        c.left=x;
        const auto q=lab->apply(c);
        require(q.outcome==terrain::ContactOutcome::Applied && q.supported_columns==128 &&
            !q.history_limited && q.metrics_complete,"full route crosses every former region/chunk boundary");
        check_receipt(q,config);
        (void)lab->state_hash();
        require(lab->hash_columns_last_call()<=128,"history telemetry hashes only the current footprint");
    }
    require(lab->history_count()==8192 && lab->history_storage_bytes()==storage &&
        world.chunk_count()==chunks,"complete expedition retains all visited columns without growth/eviction");
    const auto stable_hash=lab->state_hash();
    require(lab->hash_columns_last_call()==0 && lab->state_hash()==stable_hash,
        "unchanged diagnostic reads never rescan the retained road");
    c.left=0;
    const auto revisited=lab->apply(c);
    require(!revisited.history_limited && lab->history_count()==8192,
        "return to the beginning reuses retained terrain history");
    require(lab->state_hash()!=stable_hash && lab->hash_columns_last_call()==128,
        "revisited contact hashes only changed history entries");
    lab->invalidate_history({4094,60,4,8});
    (void)lab->state_hash();
    require(lab->hash_columns_last_call()==4,"local brush invalidation touches only its four retained columns");
}

std::array<terrain::FleetTrackRow,48> fleet_rows() {
    std::array<terrain::FleetTrackRow,48> rows{};
    std::size_t at=0;
    for (unsigned a=0;a<4;++a) for (unsigned station=0;station<6;++station)
        for (unsigned side=0;side<2;++side) {
            terrain::TrackContactRow r;
            r.station=station; r.side=side; r.contact=true; r.native_support=true;
            r.x=40+a*48+station*6; r.y=64; r.tangent_x=1;
            r.length=4; r.width=1; r.load=100; r.relative_speed=30; r.belt_speed=90;
            rows[at++]={a+1,7,r};
        }
    return rows;
}

void fleet_order_budget_and_payload() {
    terrain::LabConfig config;
    config.examination_budget=4096; config.move_budget=8;
    World a(world_config()), b(world_config());
    seed_bed(a,config,Material::Sand,true); seed_bed(b,config,Material::Sand,true);
    auto first=std::make_unique<terrain::TerrainLab>(a,config);
    auto second=std::make_unique<terrain::TerrainLab>(b,config);
    const auto before=census(a,config.prepared_region);
    auto rows=fleet_rows(), shuffled=rows;
    std::reverse(shuffled.begin(),shuffled.end());
    const auto original=terrain::project_fleet_contacts(rows,config.prepared_region);
    const auto reversed=terrain::project_fleet_contacts(shuffled,config.prepared_region);
    require(original.status==terrain::FleetStatus::Ok && original.assembly_count==4 && original.count==24,
        "four complete machine identities admitted");
    require(reversed.status==terrain::FleetStatus::Ok,"reverse input order admitted");
    std::uint64_t moves=0;
    for (unsigned tick=0;tick<24;++tick) {
        const auto p=terrain::apply_fleet(*first,original,true);
        const auto q=terrain::apply_fleet(*second,reversed,true);
        require(p.ok && q.ok && p.count==24 && p.examined_cells<=24576 && p.removed_cells<=48,
            "all machines share one explicit work budget");
        for (std::size_t i=0;i<p.count;++i) {
            require(p.contacts[i].source.assembly==i/6+1 && p.contacts[i].source.generation==7 &&
                p.contacts[i].source.station==i%6,"stable assembly/generation/station receipt identity");
            require(p.contacts[i].examined_cells>0,"fair quota visits the last assembly as well as first");
        }
        require(p.examined_cells==q.examined_cells && p.removed_cells==q.removed_cells &&
            first->state_hash()==second->state_hash(),"shuffled fleet has exact native history/work parity");
        moves+=p.removed_cells;
    }
    require(moves>0 && census(a,config.prepared_region)==before && census(b,config.prepared_region)==before,
        "fleet conserves all native material/state/temperature tuples");
    require(positions(a,config.prepared_region)==positions(b,config.prepared_region),
        "reordered fleet preserves exact final geometry");
}

void fleet_rejects_before_work() {
    terrain::LabConfig config;
    auto rows=fleet_rows();
    rows[0].generation=9;
    require(terrain::project_fleet_contacts(rows,config.prepared_region).status==terrain::FleetStatus::ProjectionRefused,
        "split generation refuses unpaired old/new assembly rows");
    rows=fleet_rows(); rows[0].assembly=0;
    require(terrain::project_fleet_contacts(rows,config.prepared_region).status==terrain::FleetStatus::InvalidIdentity,
        "anonymous machinery cannot enter native terrain transaction");
    rows=fleet_rows(); rows[0].track.x=9000; rows[1].track.x=9000;
    const auto outside=terrain::project_fleet_contacts(rows,config.prepared_region);
    require(outside.status==terrain::FleetStatus::OutsideRegion && outside.count==0,
        "invalid later footprint cannot partially publish a fleet batch");
    rows=fleet_rows(); rows[2].track.station=0; rows[3].track.station=0;
    require(terrain::project_fleet_contacts(rows,config.prepared_region).status==terrain::FleetStatus::ProjectionRefused,
        "duplicate station identities cannot submit the same load twice");
    rows=fleet_rows(); rows[2].track.x=rows[0].track.x; rows[3].track.x=rows[1].track.x;
    const auto coincident=terrain::project_fleet_contacts(rows,config.prepared_region);
    require(coincident.status==terrain::FleetStatus::Ok && coincident.count==24 &&
        coincident.overlapping_station_pairs==1,
        "distinct measured stations may contribute to one projected column");
    rows=fleet_rows();
    for (unsigned i=12;i<24;++i) rows[i].track.x-=48;
    require(terrain::project_fleet_contacts(rows,config.prepared_region).status==terrain::FleetStatus::Ok,
        "overlapping independent machine footprints retain ordered authoritative work");
}

void measured_step_station_overlap_is_conservative() {
    // Real Scout Rapier ray observations: 8-cell step at turn423 and 12-cell
    // step at turn482. The isolated ray fixture used rigid ground, so this
    // native test deliberately transposes its measured geometry onto an
    // authored native Sand step. It does not claim a coupled replay.
    // Full observation/source hashes: fixtures/step_projection_overlap.json.
    const std::array<std::array<terrain::TrackContactRow,4>,2> observed{{
        {{{0,0,true,true,false,143.031158447266,180,1,7.19999980926514,3,162.170910835266,31.9860038757324,32.2},
          {1,0,true,true,false,153.33415222168,180,1,7.19999980926514,3,9.29335385560989,31.9860038757324,32.2},
          {2,0,true,true,false,160.52001953125,172,1,7.19999980926514,3,163.563288450241,28.5900840759277,32.2},
          {3,0,true,true,false,170.823013305664,172,1,7.19999980926514,3,10.685031414032,28.5900840759277,32.2}}},
        {{{0,0,true,true,false,158.082931518555,180,1,7.19999980926514,3,33.6298418045044,4.41134548187256,32.2},
          {1,0,true,true,false,160.095169067383,168,1,7.19999980926514,3,351.0,3.59908747673035,32.2},
          {2,0,false,true,false,173.130996704102,168,1,7.19999980926514,3,0,3.59908747673035,32.2},
          {3,0,false,true,false,182.325805664062,163.818801879883,0.736433088779449,7.19999980926514,3,0,0,32.2}}}
    }};
    for (unsigned fixture=0;fixture<observed.size();++fixture) {
        terrain::LabConfig config;
        config.world_bounds={0,0,256,256}; config.prepared_region=config.world_bounds;
        config.examination_budget=4096; config.move_budget=8;
        config.scan_up=2; config.scan_down=32;
        World a(world_config()),b(world_config());
        for (auto* world:{&a,&b}) for (std::int64_t x=0;x<256;++x)
            for (std::int64_t y=(x<160?180:fixture==0?172:168);y<224;++y) {
                require(world->set_cell_state(x,y,Material::Sand,
                    static_cast<std::uint16_t>((x*11+y*7)&255),
                    static_cast<std::uint8_t>((x*3+y*13)&255)),"actual native stepped payload");
                world->set_temperature(x,y,static_cast<std::int16_t>((x+y)%400-100));
            }
        auto first=std::make_unique<terrain::TerrainLab>(a,config);
        auto second=std::make_unique<terrain::TerrainLab>(b,config);
        std::array<terrain::FleetTrackRow,8> rows{};
        for (std::size_t station=0;station<4;++station) for (unsigned side=0;side<2;++side) {
            auto row=observed[fixture][station]; row.side=side;
            rows[station*2+side]={1,1,row};
        }
        auto shuffled=rows; std::reverse(shuffled.begin(),shuffled.end());
        const auto projected=terrain::project_fleet_contacts(rows,config.prepared_region);
        const auto reversed=terrain::project_fleet_contacts(shuffled,config.prepared_region);
        require(projected.status==terrain::FleetStatus::Ok && projected.overlapping_station_pairs==1 &&
            projected.count==(fixture==0?4U:2U),"real stepped geometry admits every distinct loaded station");
        const auto inventory=census(a,config.prepared_region);
        std::uint32_t moves=0;
        for (unsigned tick=0;tick<12;++tick) {
            const auto p=terrain::apply_fleet(*first,projected,true);
            const auto q=terrain::apply_fleet(*second,reversed,true);
            require(p.ok && q.ok && p.count==projected.count && p.removed_cells==q.removed_cells &&
                p.examined_cells==q.examined_cells && first->state_hash()==second->state_hash(),
                "overlapping step rows retain deterministic ordered native work");
            moves+=p.removed_cells;
        }
        require(moves>0 && census(a,config.prepared_region)==inventory &&
            census(b,config.prepared_region)==inventory &&
            positions(a,config.prepared_region)==positions(b,config.prepared_region),
            "overlapping stations relocate actual matter with exact tuple conservation and replay");
    }
}

std::vector<std::uint8_t> checkpoint_column(std::span<const std::uint8_t> bytes, std::int64_t x) {
    const auto read=[&](std::size_t at,unsigned length) {
        std::uint64_t value=0;
        for (unsigned n=0;n<length;++n) value|=std::uint64_t{bytes[at+n]}<<(n*8);
        return value;
    };
    const auto count=read(32,4);
    require(bytes.size()==48+count*50,"known private companion record shape");
    for (std::size_t i=0;i<count;++i) {
        const auto at=40+i*50;
        if (static_cast<std::int64_t>(read(at+2,8))==x)
            return {bytes.begin()+static_cast<std::ptrdiff_t>(at),bytes.begin()+static_cast<std::ptrdiff_t>(at+50)};
    }
    throw std::runtime_error("expected retained column absent");
}

void recovery_protects_loaded_sources_and_destinations() {
    terrain::LabConfig config;
    World world(world_config());
    world.set(50,64,Material::Sand); world.set(100,64,Material::Sand);
    auto lab=std::make_unique<terrain::TerrainLab>(world,config);
    terrain::Contact c;
    c.width=1; c.normal_load=1; c.velocity_q8=0;
    c.left=50; require(lab->apply(c).supported_columns==1,"register loaded island");
    c.left=100; require(lab->apply(c).supported_columns==1,"register unloaded island");
    const auto before=census(world,config.prepared_region);
    const auto loaded_metadata=checkpoint_column(lab->save_state(),50);
    const std::array<RectI64,1> protected_region{{{49,32,3,80}}};
    std::uint32_t skipped=0,moves=0;
    for (unsigned i=0;i<4;++i) {
        const auto q=lab->recover_unloaded(1,64,protected_region,{4096,8});
        skipped+=q.loaded_columns; moves+=q.moved_cells;
        require(q.move_count==q.moved_cells,"every recovery relocation has an endpoint receipt");
        for (std::uint32_t m=0;m<q.move_count;++m) {
            const auto& move=q.moves[m];
            require(!inside(protected_region[0],move.sx,move.sy) &&
                !inside(protected_region[0],move.dx,move.dy),"independent endpoints stay outside loaded footprint");
        }
        require(q.examined_cells<=4096 && q.moved_cells<=8,"localized recovery respects shared remaining quota");
    }
    require(skipped>=4 && moves>0 && world.stored_material(50,64)==Material::Sand &&
        world.stored_material(100,64)==Material::Empty,"unloaded soil recovers while loaded soil stays protected");
    require(census(world,config.prepared_region)==before,"localized recovery conserves native tuples");
    require(checkpoint_column(lab->save_state(),50)==loaded_metadata,
        "loaded-column full metadata receives zero recovery ageing or relaxation");

    World edge(world_config());
    edge.set(49,64,Material::Sand); edge.set(49,65,Material::Wall); edge.set(48,64,Material::Wall);
    auto guarded=std::make_unique<terrain::TerrainLab>(edge,config);
    c.left=49; require(guarded->apply(c).supported_columns==1,"register boundary island");
    const std::array<RectI64,1> destination{{{50,0,1,160}}};
    for (unsigned i=0;i<8;++i) (void)guarded->recover_unloaded(1,64,destination,{4096,8});
    require(edge.stored_material(49,64)==Material::Sand && edge.stored_material(50,65)==Material::Empty,
        "unloaded neighbor cannot slump into a loaded destination");
}

void canonical_continuation_preserves_soil_across_reconstructed_masks() {
    terrain::LabConfig config;
    config.bind_native_continuation=true;
    const auto execution=world_config();
    World original(execution);
    seed_bed(original,config,Material::Sand,true);
    auto lab=std::make_unique<terrain::TerrainLab>(original,config);
    terrain::Contact c;
    c.normal_load=8192; c.slip_q8=512;
    for (unsigned i=0;i<8;++i) (void)lab->apply(c);
    original.configure_transient_obstacles(config.world_bounds,false);
    require(original.set_transient_obstacle(40,40,1),"actual native mechanical mask installed");
    const auto native_bytes=original.save_physical_state();
    const auto companion=lab->save_state();
    const auto soil_hash=lab->state_hash();
    auto restored=World::restore_physical_state(execution,native_bytes,true);
    require(restored->save_physical_state()==native_bytes,"CYPS preserves its exact native continuation bytes");
    require(restored->physical_state_hash()!=original.physical_state_hash(),
        "live occupancy belongs to mechanical reconstruction, not serialized native state");
    auto next=std::make_unique<terrain::TerrainLab>(*restored,config);
    std::string error;
    require(next->restore_state(companion,error),"canonical paired soil accepts independently derived native continuation");
    require(next->state_hash()==soil_hash && next->save_state()==companion,
        "exact original soil companion survives native mask reconstruction boundary");
    const auto retained=next->state_hash();
    require(restored->set_cell_state(120,100,Material::Sand,127,19),"legitimate native tuple transition");
    require(!next->restore_state(companion,error) && next->state_hash()==retained,
        "changed actual native tuple refuses old soil companion atomically");
    require(error=="Checkpoint belongs to different World continuation", "refusal identifies exact native custody mismatch");
    auto different=World::restore_physical_state(execution,native_bytes,true);
    auto wrong_config=config;
    wrong_config.bind_native_continuation=false;
    auto wrong=std::make_unique<terrain::TerrainLab>(*different,wrong_config);
    require(!wrong->restore_state(companion,error),"live-hash and canonical binding modes cannot be confused");
}

void native_ice_has_rigid_support_and_low_finite_traction() {
    terrain::LabConfig config;
    World ice(world_config()),rock(world_config());
    seed_bed(ice,config,Material::Ice,true);
    seed_bed(rock,config,Material::GraniteBlock,true);
    auto frozen=std::make_unique<terrain::TerrainLab>(ice,config);
    auto rigid=std::make_unique<terrain::TerrainLab>(rock,config);
    const auto before=census(ice,config.prepared_region);
    const auto geometry=positions(ice,config.prepared_region);
    terrain::Contact contact;
    contact.width=16; contact.normal_load=8192; contact.slip_q8=4096; contact.velocity_q8=512;
    for (unsigned turn=0;turn<24;++turn) {
        const auto a=frozen->apply(contact),b=rigid->apply(contact);
        require(a.outcome==terrain::ContactOutcome::Applied && a.supported_columns==16 &&
            a.metrics_complete && a.support_q8==256,"existing native Ice remains load bearing");
        require(a.removed_cells==0 && a.max_sinkage_q8==0 && a.mean_compaction_q8==0,
            "Ice cannot become excavatable or compactable soil through track slip");
        require(a.traction_capacity_q8>0 && a.traction_capacity_q8*8U<b.traction_capacity_q8,
            "Ice has low finite authored friction distinct from rigid rock");
        check_receipt(a,config);
    }
    contact.width=1; contact.normal_load=1'000'000;
    require(frozen->apply(contact).support_q8==256,"maximum admitted load preserves rigid Ice support");
    require(frozen->recover(64,64).moved_cells==0,"Ice has no soil-slump recovery");
    require(census(ice,config.prepared_region)==before && positions(ice,config.prepared_region)==geometry,
        "Ice state/temperature tuples and geometry stay owned by ordinary native phase physics");
}

std::uint32_t failed_groups = 0;
template <class Function>
void group(std::string_view name, Function function) {
    try {
        function();
        std::cout << "PASS " << name << '\n';
    } catch (const std::exception& error) {
        ++failed_groups;
        std::cerr << "FAIL " << name << ": " << error.what() << '\n';
    }
}
}  // namespace

int main() {
    try {
        group("complete native payload and Water conservation", complete_payload_conservation);
        group("body masks and blocked destinations", masks_and_barriers_preserve_authority);
        group("footprint and repeated-pass memory", narrow_wide_and_repeated_passes);
        group("compaction-dependent repeated native shear", compacted_bed_resists_repeated_shear);
        group("finite-rate irreversible pressure settlement", pressure_consolidation_rejects_impulse_excavation);
        group("distributed pressure conserves load and duration", distributed_pressure_uses_one_column_dose);
        group("gravity-bounded berm relocation", gravity_bounded_berms_conserve_and_spread);
        group("whole footprint bearing redistribution", bearing_redistribution_fills_existing_ruts);
        group("intra-station full-footprint redistribution", bearing_redistribution_equalizes_inside_loaded_station);
        group("per-assembly tool ownership priority", bearing_redistribution_defers_per_assembly_to_tool_owner);
        group("repeated full-footprint sweep", bearing_repeated_sweep);
        group("stationary load and 1000-step spinning bound", stationary_load_settles_and_spin_stays_local);
        group("matched native slip causality control", slip_causally_changes_native_geometry);
        group("invalid zero tiny and extreme contacts", invalid_zero_tiny_and_extreme_contacts);
        group("configuration and World lifetime refusal", constructor_and_world_lifetime_refusals);
        group("8192x1024 local-work equivalence", world_size_does_not_expand_contact_work);
        group("budget exhaustion and rigid rock control", low_budget_and_rock_control);
        group("paired exact checkpoint continuation", exact_checkpoint_continuation_and_refusal);
        group("recovery conservation and edit invalidation", recovery_conservation_and_history_invalidation);
        group("native wet sediment and vegetation boundary", wet_sediment_and_vegetation_boundary);
        group("granular and braced Stone semantic boundary", granular_stone_cannot_excavate_braced_stone);
        group("ordinary native ticks between contacts", native_ticks_between_contacts);
        group("finite sparse history capacity", history_capacity_has_explicit_incomplete_metrics);
        group("lower-edge recovery checkpoint", lower_edge_recovery_checkpoint);
        group("paired raycast footprint projection and native conservation", projected_contact_conservation);
        group("full expedition sparse history continuity", landscape_history_crosses_every_chunk_boundary);
        group("four-machine deterministic global-budget conservation", fleet_order_budget_and_payload);
        group("fleet whole-batch admission and overlap", fleet_rejects_before_work);
        group("measured stepped Scout contact overlap", measured_step_station_overlap_is_conservative);
        group("localized recovery load and endpoint protection", recovery_protects_loaded_sources_and_destinations);
        group("canonical native continuation with reconstructed occupancy", canonical_continuation_preserves_soil_across_reconstructed_masks);
        group("native Ice rigid bearing and finite low friction", native_ice_has_rigid_support_and_low_finite_traction);
        if (failed_groups != 0) {
            std::cerr << "terramechanics native lab: " << failed_groups << " integration groups failed\n";
            return 1;
        }
        std::cout << "terramechanics native lab: 32 integration groups passed\n";
        return 0;
    } catch (const std::exception& error) {
        std::cerr << "terramechanics native lab failure: " << error.what() << '\n';
        return 1;
    }
}
