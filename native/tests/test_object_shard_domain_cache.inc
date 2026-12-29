// Focused predicate-cache qualification. This does not install any physical
// resource or confer material authority. The existing PrecisionProbe friend is
// used only to inject unavailable/replaced watches; no new runtime seam exists.
namespace cybersand {
class PrecisionProbe {
public:
    static void replace_m5_watch(World& world, RectI64 bounds) {
        world.object_shard_mutations_.reset();
        world.enable_object_shard_mutation_watch(bounds);
    }
    static void remove_m5_watch(World& world) { world.object_shard_mutations_.reset(); }
};
}
void m5_dry_domain_cache_preserves_refusals() {
    const auto starting_checks=checks, starting_failures=failures;
    WorldConfig wc;wc.backend=SimulationBackend::SerialInPlace;wc.worker_threads=1;
    wc.initial_chunk_reserve=64;wc.maximum_chunk_count=256;
    wc.active_chunk_capacity=256;wc.active_core_capacity=256;
    World owner(wc);const RectI64 domain{0,0,128,96};
    owner.reserve_region({-32,-32,192,160});
    owner.reserve_temperature_region({-32,-32,192,160});
    owner.set_simulation_region(domain);owner.configure_transient_obstacles(domain,true);
    (void)owner.tick();
    Coordinator c(owner,small_config());
    owner.set(20,20,Material::RedBrick);owner.set(20,21,Material::Wall);
    const auto tick=owner.completed_tick_index();
    CHECK(c.microfragment_domain()==Outcome::Accepted);
    const auto initial_scans=CoordinatorTestAccess::micro_domain_scans(c);
    const auto initial_hits=CoordinatorTestAccess::micro_domain_hits(c);
    for (int i=0;i<8;++i) CHECK(c.microfragment_domain()==Outcome::Accepted);
    CHECK(CoordinatorTestAccess::micro_domain_scans(c)==initial_scans);
    CHECK(CoordinatorTestAccess::micro_domain_hits(c)==initial_hits+8);
    CHECK(owner.completed_tick_index()==tick);

    // Both byte states, numerical temperature, material and topology ABA must
    // invalidate a previously Accepted dry predicate, even at the same tick.
    for (int kind=0;kind<5;++kind) {
        const auto before=owner.stored_mutation_frontier();
        if (kind==0) CHECK(owner.set_cell_state(20,20,Material::RedBrick,1,0));
        if (kind==1) CHECK(owner.set_cell_state(20,20,Material::RedBrick,0,1));
        if (kind==2) owner.set_temperature(20,20,201);
        if (kind==3) owner.set(20,20,Material::Wood);
        if (kind==4) owner.set(20,20,Material::Acid);
        CHECK(owner.stored_mutation_frontier()!=before);
        CHECK(c.microfragment_domain()==Outcome::Unsupported);
        (void)owner.set_cell_state(20,20,Material::RedBrick,0,0);
        owner.set_temperature(20,20,200);
        CHECK((c.inspect_world(20,20)==Payload{Material::RedBrick,0,0,200}));
        CHECK(c.microfragment_domain()==Outcome::Accepted);
        const auto scan=CoordinatorTestAccess::micro_domain_scans(c);
        const auto accepted=owner.stored_mutation_frontier();
        CHECK(owner.set_cell_state(20,20,Material::RedBrick,2,0));
        CHECK(owner.set_cell_state(20,20,Material::RedBrick,0,0));
        CHECK(owner.stored_mutation_frontier()!=accepted);
        CHECK(c.microfragment_domain()==Outcome::Accepted);
        CHECK(CoordinatorTestAccess::micro_domain_scans(c)==scan+1);
    }
    // Unsupported native material outside the watched rectangle must still
    // refuse through the uncached GLOBAL quantity exclusion.
    const auto watched=owner.stored_mutation_frontier();
    owner.set(-20,-20,Material::Water);
    CHECK(owner.stored_mutation_frontier()==watched);
    CHECK(c.microfragment_domain()==Outcome::Unsupported);
    owner.set(-20,-20,Material::Empty);
    CHECK(c.microfragment_domain()==Outcome::Accepted);
    // Dry structural material, wet payload, reactive conversion products and
    // granular environments all remain ineligible, including outside the
    // watched rectangle. Restoring the same dry domain permits admission.
    for (const auto material:{Material::Wood,Material::SteelPlate,Material::Water,
            Material::Sand,Material::Acid,Material::Lava,Material::Fire,Material::Smoke}) {
        owner.set(-20,-20,material);
        CHECK(c.microfragment_domain()==Outcome::Unsupported);
        CHECK(owner.completed_tick_index()==tick);
        owner.set(-20,-20,Material::Empty);
        CHECK(c.microfragment_domain()==Outcome::Accepted);
    }

    // Cumulative adoption guard: each appended valid descriptor must refuse
    // compact admission even outside the watched rectangle and after a cached
    // Accepted dry read. This is a native predicate/census test, not new
    // chemistry admission or a physical Rapier witness.
    unsigned appended_materials=0,appended_structural=0;
    for (std::uint16_t id=132;id<=static_cast<std::uint16_t>(kLastMaterial);++id) {
        if (!valid_material(id)) continue;
        ++appended_materials;
        const auto material=static_cast<Material>(id);
        // Anything hard that stays where it is put can break loose, but for what grows and what copies.
        const auto& row=material_definition(material);
        const bool breaks=MaterialRules::is_hard_surface(material) && !row.movable && row.kernel!=RuleKernel::Megaflora && row.kernel!=RuleKernel::Cloner;
        CHECK(structural_material_supported(material)==breaks);appended_structural+=breaks ? 1U : 0U;
        CHECK(c.microfragment_domain()==Outcome::Accepted);
        const auto frontier=owner.stored_mutation_frontier();
        owner.set(-20,-20,material);
        CHECK(owner.stored_material(-20,-20)==material);
        CHECK(owner.quantity_ledger().material_cells[id]==1);
        CHECK(owner.stored_mutation_frontier()==frontier);
        CHECK(c.microfragment_domain()==Outcome::Unsupported);
        owner.set(-20,-20,Material::Empty);
        CHECK(owner.quantity_ledger().material_cells[id]==0);
        CHECK(c.microfragment_domain()==Outcome::Accepted);
        // Keep the original range explicit alongside the wide inventory.
        if (id==237) { CHECK(appended_materials==106);CHECK(appended_structural==50); }
        if (id==309) { CHECK(appended_materials==178);CHECK(appended_structural==110); }
        if (id==317) { CHECK(appended_materials==186);CHECK(appended_structural==118); }
    }
    CHECK(appended_materials==197);CHECK(appended_structural==129);
    CHECK(owner.completed_tick_index()==tick);
    std::printf("M5_CUMULATIVE_MATERIAL_REFUSALS descriptors=%u scope=PREDICATE_ONLY\n",appended_materials);

    // The native cache cannot hide a changed body-local payload.
    for (int y=0;y<3;++y) for (int x=0;x<3;++x)
        CHECK(c.edit(50+x,30+y,{Material::RedBrick}).outcome==Outcome::Accepted);
    const auto prepared=discover(c);
    CHECK(prepared.outcome==Outcome::Accepted);
    if (prepared.outcome!=Outcome::Accepted || !activate(c,prepared.shard)) return;
    CHECK(c.microfragment_domain()==Outcome::Accepted);
    auto* shard=CoordinatorTestAccess::registry(c).find(prepared.shard);
    CHECK(shard!=nullptr);if (!shard) return;
    std::size_t occupied=0;
    while (occupied<shard->area() && !shard->occupied(occupied)) ++occupied;
    CHECK(occupied<shard->area());if (occupied==shard->area()) return;
    const auto original=shard->payload(occupied);
    const auto native_frontier=owner.stored_mutation_frontier();
    auto changed=original;changed.temperature=201;
    CHECK(shard->set_cell(occupied,changed,Role::Structural,tick)==Outcome::Accepted);
    CHECK(owner.stored_mutation_frontier()==native_frontier);
    CHECK(c.microfragment_domain()==Outcome::Unsupported);
    CHECK(shard->set_cell(occupied,original,Role::Structural,tick)==Outcome::Accepted);
    CHECK(c.microfragment_domain()==Outcome::Accepted);

    // Watch replacement with identical tuples, insufficient rectangular
    // coverage, and absence must never reuse the old Accepted permission.
    const auto old_watch=owner.stored_mutation_frontier();
    const auto scans=CoordinatorTestAccess::micro_domain_scans(c);
    PrecisionProbe::replace_m5_watch(owner,domain);
    CHECK(owner.stored_mutation_frontier().watch_generation>old_watch.watch_generation);
    CHECK(c.microfragment_domain()==Outcome::Accepted);
    CHECK(CoordinatorTestAccess::micro_domain_scans(c)==scans+1);
    PrecisionProbe::replace_m5_watch(owner,{0,0,64,64});
    CHECK(c.microfragment_domain()==Outcome::Fenced);
    PrecisionProbe::remove_m5_watch(owner);
    CHECK(c.microfragment_domain()==Outcome::Fenced);
    PrecisionProbe::replace_m5_watch(owner,domain);
    CHECK(c.microfragment_domain()==Outcome::Accepted);
    const auto identity=owner.material_audition_world_id();
    const auto before_clear=owner.stored_mutation_frontier();
    owner.clear();
    CHECK(owner.material_audition_world_id()!=identity);
    CHECK(owner.stored_mutation_frontier().incarnation>before_clear.incarnation);
    owner.set(100,80,Material::RedBrick);owner.set_temperature(100,80,201);
    CHECK(c.microfragment_domain()==Outcome::Unsupported);
    owner.set_temperature(100,80,200);
    CHECK(c.microfragment_domain()==Outcome::Accepted);
    CHECK(owner.completed_tick_index()==0);
    std::printf("M5_DRY_DOMAIN_CACHE scans=%llu hits=%llu checks=%llu failures=%llu physical_scope=PREDICATE_ONLY\n",
        static_cast<unsigned long long>(CoordinatorTestAccess::micro_domain_scans(c)),
        static_cast<unsigned long long>(CoordinatorTestAccess::micro_domain_hits(c)),
        static_cast<unsigned long long>(checks-starting_checks),
        static_cast<unsigned long long>(failures-starting_failures));
}
