#include "cybersand/mechanical_terrain.hpp"

#include <array>
#include <chrono>
#include <cstdint>
#include <iostream>
#include <memory>
#include <stdexcept>
#include <string>

namespace {
using namespace cybersand;
using Terrain = MechanicalTerrain;
constexpr RectI64 bounds{0,0,256,128};
std::uint64_t checks=0;
void require(bool condition,const char* label) {
    ++checks;
    if (!condition) throw std::runtime_error(label);
}
std::unique_ptr<World> fresh() {
    auto config=std::make_unique<WorldConfig>();
    config->worker_threads=1; config->active_chunk_capacity=16;
    config->maximum_chunk_count=16; config->initial_chunk_reserve=16;
    auto world=std::make_unique<World>(*config);
    world->reserve_region(bounds);
    world->configure_transient_obstacles(bounds);
    world->set_simulation_region(bounds);
    return world;
}
std::uint64_t count(const World& world,Material material) {
    std::uint64_t result=0;
    for (std::int64_t y=0;y<bounds.height;++y)
        for (std::int64_t x=0;x<bounds.width;++x)
            result+=world.stored_material(x,y)==material;
    return result;
}
std::uint64_t cargo_count(const Terrain& terrain,Material material) {
    std::uint64_t result=0;
    for(std::size_t bucket=0;bucket<Terrain::kBuckets;++bucket) {
        const auto& cargo=terrain.cargo(bucket);
        for(std::size_t i=0;i<cargo.count;++i) result+=cargo.cells[i].material==material;
    }
    return result;
}
Terrain::Command command(Terrain::Kind kind,int x,int y,int radius=0,unsigned maximum=1) {
    Terrain::Command value; value.kind=kind; value.x=x; value.y=y;
    value.radius=radius; value.maximum_cells=maximum;
    return value;
}
void tuple_transport() {
    auto world=fresh(); auto terrain=std::make_unique<Terrain>();
    require(world->set_cell_state(20,40,Material::Sand,19,7),"seed sand tuple");
    world->set_temperature(20,40,999);
    const auto hard=world->hard_surface_revision();
    auto push=command(Terrain::Kind::Push,20,40);
    const auto result=terrain->apply(*world,bounds,push);
    require(result.accepted && result.moved==1,"one conservative push");
    require(world->stored_material(20,40)==Material::Empty,"source vacated");
    require(world->stored_material(21,40)==Material::Sand,"destination owns sand");
    require(world->stored_state_a(21,40)==19 && world->stored_state_b(21,40)==7,"states transported");
    require(world->stored_temperature(21,40)==999,"thermal state transported");
    require(world->stored_temperature(20,40)==world->config().ambient_temperature,"source heat retired");
    require(count(*world,Material::Sand)==1,"no duplicated sand");
    require(world->hard_surface_revision()==hard,"powder move does not rebuild hard terrain");
}
void obstacles_and_boundaries() {
    auto world=fresh(); auto terrain=std::make_unique<Terrain>();
    world->set(20,40,Material::Sand); world->set(21,40,Material::Wall);
    auto push=command(Terrain::Kind::Push,20,40);
    require(terrain->apply(*world,bounds,push).moved==0,"wall blocks path");
    require(world->stored_material(20,40)==Material::Sand,"blocked source retained");
    world->set(21,40,Material::Empty);
    require(world->set_transient_obstacle(21,40,1),"set foreign body mask");
    require(terrain->apply(*world,bounds,push).moved==0,"mask blocks path");
    world->clear_transient_obstacles();
    require(world->set_transient_obstacle(20,40,1),"set source mask");
    require(terrain->apply(*world,bounds,push).moved==0,"masked source protected");
    world->clear_transient_obstacles();
    world->set(21,40,Material::Wall);
    push.dy=-1;
    require(terrain->apply(*world,bounds,push).moved==0,"no diagonal hard corner cut");
    world->set(255,60,Material::Sand);
    push=command(Terrain::Kind::Push,255,60);
    require(terrain->apply(*world,bounds,push).moved==0,"world boundary protects parcel");
    auto invalid=push; invalid.radius=13;
    const auto before=world->state_hash();
    require(!terrain->apply(*world,bounds,invalid).accepted,"over-radius refused");
    invalid=push; invalid.maximum_cells=65;
    require(!terrain->apply(*world,bounds,invalid).accepted,"over-budget refused");
    invalid=push; invalid.bucket=8;
    require(!terrain->apply(*world,bounds,invalid).accepted,"over-bucket refused");
    require(world->state_hash()==before,"invalid requests mutate nothing");
}
void bucket_custody() {
    auto world=fresh(); auto terrain=std::make_unique<Terrain>();
    require(world->set_cell_state(20,40,Material::Stone,17,9),"seed stone tuple");
    world->set_temperature(20,40,1234);
    auto gather=command(Terrain::Kind::Collect,20,40);
    auto result=terrain->apply(*world,bounds,gather);
    require(result.collected==1 && result.remaining==1,"collected to native cargo");
    require(count(*world,Material::Stone)==0 && cargo_count(*terrain,Material::Stone)==1,"single authority while held");
    const auto physical=world->save_physical_state();
    require(!physical.empty(),"World quantity ledger remains serializable with cargo outside");
    auto recovered=World::restore_physical_state(world->config(),physical,true);
    require(recovered->granular_arrival_storage_bytes()>0,"mechanical arrival observation reconstructed before saved tick");
    require(recovered->physical_state_hash()==world->physical_state_hash(),"transient observation does not change persisted cell semantics");
    require(count(*recovered,Material::Stone)==0,"native save does not duplicate external cargo");
    require(terrain->apply(*world,bounds,gather).collected==0,"same source cannot recollect");
    world->set(80,40,Material::Wall);
    auto release=command(Terrain::Kind::Release,80,40);
    require(terrain->apply(*world,bounds,release).released==0,"occupied release retains cargo");
    require(terrain->cargo(0).count==1,"blocked cargo not lost");
    world->set(80,40,Material::Empty);
    result=terrain->apply(*world,bounds,release);
    require(result.released==1 && result.remaining==0,"release transfers ownership");
    require(world->stored_state_a(80,40)==17 && world->stored_state_b(80,40)==9,"cargo preserves state");
    require(world->stored_temperature(80,40)==1234,"cargo preserves temperature");
    require(count(*world,Material::Stone)==1 && cargo_count(*terrain,Material::Stone)==0,"release conserved");
    require(terrain->apply(*world,bounds,release).released==0,"empty cargo creates nothing");
}
void mixed_and_wet_refusal() {
    auto world=fresh(); auto terrain=std::make_unique<Terrain>();
    require(world->set_cell_state(30,40,Material::Water,137,0),"seed fractional Water");
    world->set_temperature(30,40,350);
    auto gather=command(Terrain::Kind::Collect,30,40);
    const auto result=terrain->apply(*world,bounds,gather);
    require(result.collected==0 && result.unsupported==1,"liquid cargo explicitly unsupported");
    require(world->liquid_mass(30,40)==137 && world->stored_temperature(30,40)==350,"Water untouched");
    world->set(29,40,Material::Sand);
    auto push=command(Terrain::Kind::Push,29,40);
    require(terrain->apply(*world,bounds,push).moved==0,"grain cannot tunnel through Water");
    world->set(50,40,Material::Concrete);
    gather=command(Terrain::Kind::Collect,50,40);
    require(terrain->apply(*world,bounds,gather).collected==0,"hard structures not silently excavated");
}
void capacity_and_reconstruction() {
    auto world=fresh(); auto terrain=std::make_unique<Terrain>();
    for(int y=18;y<=42;++y) for(int x=18;x<=82;++x) world->set(x,y,Material::Sand);
    const auto before=count(*world,Material::Sand);
    for(unsigned iteration=0;iteration<20;++iteration) {
        auto gather=command(Terrain::Kind::Collect,iteration<10 ? 30:70,30,12,64);
        const auto result=terrain->apply(*world,bounds,gather);
        require(result.collected<=64 && result.scanned<=625,"per-command work bounded");
    }
    require(terrain->cargo(0).count==Terrain::kBucketCapacity,"capacity reached exactly");
    require(count(*world,Material::Sand)+cargo_count(*terrain,Material::Sand)==before,"full cargo conservation");
    auto restored=std::make_unique<Terrain>();
    const auto& held=terrain->cargo(0);
    for(std::size_t i=0;i<held.count;++i)
        require(restored->restore_parcel(0,held.cells[i]),"cargo reconstruction accepted");
    require(!restored->restore_parcel(0,held.cells[0]),"overfull reconstruction refused");
    require(!restored->restore_parcel(8,held.cells[0]),"invalid bucket refused");
    require(!restored->restore_parcel(1,{Material::Water,255,0,200}),"liquid reconstruction refused");
    for(unsigned iteration=0;iteration<20;++iteration) {
        auto drop=command(Terrain::Kind::Release,iteration<10 ? 150:190,60,12,64);
        (void)terrain->apply(*world,bounds,drop);
    }
    require(terrain->empty(),"all cargo returned");
    require(count(*world,Material::Sand)==before,"full unload conservation");
}
void restored_observer_preserves_physical_continuation() {
    auto source=fresh();
    for(int x=1;x<255;++x) source->set(x,120,Material::Wall);
    for(int y=0;y<=120;++y) { source->set(1,y,Material::Wall); source->set(254,y,Material::Wall); }
    for(int y=75;y<90;++y) for(int x=40;x<80;++x) source->set(x,y,Material::Sand);
    for(unsigned tick=0;tick<30;++tick) (void)source->tick();
    const auto bytes=source->save_physical_state();
    auto ordinary=World::restore_physical_state(source->config(),bytes);
    auto observed=World::restore_physical_state(source->config(),bytes,true);
    require(ordinary->completed_tick_index()==30 && observed->completed_tick_index()==30,
        "restoration retains the completed nonzero native tick");
    require(ordinary->granular_arrival_storage_bytes()==0,
        "ordinary restoration retains opt-out arrival observation");
    require(observed->granular_arrival_storage_bytes()>0,
        "mechanical restoration rebuilds transient arrival observers before native time");
    require(ordinary->physical_state_hash()==observed->physical_state_hash() &&
        source->physical_state_hash()==observed->physical_state_hash(),
        "transient observer reconstruction leaves authoritative physical identity unchanged");
    require(ordinary->save_physical_state()==bytes && observed->save_physical_state()==bytes,
        "observer option changes no CYPS bytes or retained codec semantics");
    for(unsigned tick=0;tick<24;++tick) {
        (void)ordinary->tick(); (void)observed->tick();
        require(!ordinary->has_failed() && !observed->has_failed(),"paired continuations remain healthy");
        require(ordinary->physical_state_hash()==observed->physical_state_hash(),
            "observer-only continuation preserves actual cellular trajectory without bodies");
    }
    std::cout<<"MECHANICAL_TERRAIN_OBSERVER saved_tick=30 paired_continuation_ticks=24"
             <<" physical_hash_equal=1 cyps_bytes_equal=1 observation_storage="
             <<observed->granular_arrival_storage_bytes()<<'\n';
}

void complete_powder_catalog_custody() {
    auto world=fresh(); auto terrain=std::make_unique<Terrain>();
    std::size_t admitted=0;
    std::uint64_t density_total=0;
    const auto initial_hard_revision=world->hard_surface_revision();
    for(std::size_t id=0;id<kMaterialDefinitions.size();++id) {
        const auto material=static_cast<Material>(id);
        if(!Terrain::cargo_material(material)) continue;
        const auto x=10+static_cast<int>(admitted%20U)*10;
        const auto y=20+static_cast<int>(admitted/20U)*10;
        const auto state_a=static_cast<std::uint16_t>((id*17U)&255U);
        const auto state_b=static_cast<std::uint8_t>((id*29U)&255U);
        const auto temperature=static_cast<std::int16_t>(200+id*7U);
        require(world->set_cell_state(x,y,material,state_a,state_b),"catalog source tuple admitted");
        world->set_temperature(x,y,temperature);
        require(terrain->apply(*world,bounds,command(Terrain::Kind::Push,x,y)).moved==1,
            "every admitted Powder uses native relocation");
        require(world->stored_material(x,y)==Material::Empty &&
            world->stored_material(x+1,y)==material,"catalog push has one material owner");
        const auto collected=terrain->apply(*world,bounds,command(Terrain::Kind::Collect,x+1,y));
        require(collected.collected==1 && collected.remaining==1,"catalog tuple collected once");
        const auto& parcel=terrain->cargo(0).cells[0];
        require(parcel.material==material && parcel.state_a==state_a &&
            parcel.state_b==state_b && parcel.temperature==temperature,
            "all admitted Powder cargo preserves every authoritative tuple field");
        require(collected.carried_density==MaterialRules::descriptor(material).density,
            "cargo mass response uses actual material density descriptor");
        const auto released=terrain->apply(*world,bounds,command(Terrain::Kind::Release,x+4,y));
        require(released.released==1 && terrain->empty(),"catalog tuple released once");
        require(world->stored_material(x+4,y)==material &&
            world->stored_state_a(x+4,y)==state_a &&
            world->stored_state_b(x+4,y)==state_b &&
            world->stored_temperature(x+4,y)==temperature,
            "catalog tuple metadata resumes unchanged after release");
        require(count(*world,material)==1,"catalog operation preserves per-material count");
        density_total+=MaterialRules::descriptor(material).density;
        ++admitted;
    }
    require(admitted>=3,"catalog covers distinct native Powder families");
    require(world->hard_surface_revision()==initial_hard_revision,
        "catalog Powder edits never rebuild immutable hard terrain");
    std::cout<<"MECHANICAL_TERRAIN_CATALOG powder_species="<<admitted
             <<" tuple_transfers="<<admitted*3U<<" descriptor_density_sum="<<density_total<<'\n';
}

void excavation_changes_water_flow() {
    auto control=fresh();
    for(int x=1;x<255;++x) control->set(x,120,Material::Wall);
    for(int y=0;y<=120;++y) {
        control->set(1,y,Material::Wall); control->set(254,y,Material::Wall);
    }
    // A supported one-cell-high sediment gate isolates tool opening from
    // spontaneous bank collapse. Water can drain through the actual cut.
    for(int y=30;y<120;++y)
        for(int x=100;x<110;++x) control->set(x,y,Material::Wall);
    for(int x=98;x<=112;++x) control->set(x,91,Material::Wall);
    for(int x=100;x<110;++x) control->set(x,90,Material::Sand);
    for(int y=50;y<120;++y) for(int x=40;x<100;++x)
        if(control->stored_material(x,y)==Material::Empty) control->set(x,y,Material::Water);
    const auto total_water=control->water_quantity(bounds);
    const auto total_sand=count(*control,Material::Sand);
    for(unsigned tick=0;tick<60;++tick) (void)control->tick();
    require(count(*control,Material::Sand)==10,"sediment gate remains supported before digging");
    require(control->water_quantity({113,0,141,120})==0,"closed sediment gate retains reservoir");
    auto opened=World::restore_physical_state(control->config(),control->save_physical_state());
    auto bucket=std::make_unique<Terrain>();
    const auto receipt=bucket->apply(*opened,bounds,command(Terrain::Kind::Collect,104,90,6,16));
    require(receipt.collected==10,"bounded tool collects complete sediment gate");
    for(unsigned tick=0;tick<240;++tick) { (void)control->tick(); (void)opened->tick(); }
    const auto closed_right=control->water_quantity({113,0,141,120});
    const auto opened_right=opened->water_quantity({113,0,141,120});
    require(closed_right==0,"unedited paired reservoir remains closed");
    require(opened_right>0,"actual Water drains through excavated cellular channel");
    require(control->water_quantity(bounds)==total_water && opened->water_quantity(bounds)==total_water,
        "channel operation preserves exact fixed-point Water quantity");
    require(count(*opened,Material::Sand)+cargo_count(*bucket,Material::Sand)==total_sand,
        "excavated gate retains all sediment custody");
    const auto released=bucket->apply(*opened,bounds,command(Terrain::Kind::Release,150,40,3,16));
    require(released.released==10 && bucket->empty(),"excavated gate can be deposited elsewhere");
    require(count(*opened,Material::Sand)==total_sand,"deposited sediment count exact");
    std::cout<<"MECHANICAL_TERRAIN_DRAINAGE paired_ticks=240 total_water="<<total_water
             <<" closed_downstream_water="<<closed_right<<" excavated_downstream_water="<<opened_right
             <<" sediment_collected="<<receipt.collected<<" sediment_released="<<released.released<<'\n';
}

void repeated_deformation_and_ticks() {
    auto world=fresh(); auto terrain=std::make_unique<Terrain>();
    for(int x=1;x<255;++x) world->set(x,120,Material::Wall);
    for(int y=0;y<=120;++y) {world->set(1,y,Material::Wall);world->set(254,y,Material::Wall);}
    for(int y=85;y<115;++y) for(int x=40;x<140;++x) world->set(x,y,Material::Sand);
    const auto before=count(*world,Material::Sand);
    std::uint64_t transferred=0;
    const auto start=std::chrono::steady_clock::now();
    for(unsigned step=0;step<3600;++step) {
        if(step%12==0) {
            auto push=command(Terrain::Kind::Push,80+static_cast<int>((step/12)%40),113,3,8);
            push.dx=(step/12)%2==0 ? 1:-1; push.dy=-1; push.reach=12;
            transferred+=terrain->apply(*world,bounds,push).moved;
        }
        if(step%60==0) {
            auto gather=command(Terrain::Kind::Collect,85,116,4,8);
            transferred+=terrain->apply(*world,bounds,gather).collected;
            auto drop=command(Terrain::Kind::Release,50,40,5,8);
            transferred+=terrain->apply(*world,bounds,drop).released;
        }
        (void)world->tick();
        require(!world->has_failed(),"sustained world healthy");
    }
    require(world->completed_tick_index()==3600,"3600 successful semantic ticks");
    require(count(*world,Material::Sand)+cargo_count(*terrain,Material::Sand)==before,"sustained total conservation");
    require(transferred>0,"stress exercised actual material transfer");
    const auto seconds=std::chrono::duration<double>(std::chrono::steady_clock::now()-start).count();
    std::cout<<"MECHANICAL_TERRAIN_STRESS ticks=3600 seconds="<<seconds
             <<" semantic_steps_per_second="<<3600.0/seconds<<" transferred="<<transferred
             <<" grains="<<before<<" chunks="<<world->chunk_count()<<'\n';
}
}
int main() {
    try {
        tuple_transport(); obstacles_and_boundaries(); bucket_custody();
        mixed_and_wet_refusal(); capacity_and_reconstruction();
        restored_observer_preserves_physical_continuation(); complete_powder_catalog_custody();
        excavation_changes_water_flow();
        repeated_deformation_and_ticks();
        std::cout<<"MECHANICAL_TERRAIN_PASS checks="<<checks<<'\n';
        return 0;
    } catch(const std::exception& error) {
        std::cerr<<"MECHANICAL_TERRAIN_FAIL checks="<<checks<<" error="<<error.what()<<'\n';
        return 1;
    }
}
