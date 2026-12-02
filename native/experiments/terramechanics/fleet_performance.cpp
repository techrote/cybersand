// Mechanogenesis terrain-only scaling qualification. Real authoritative cells
// and thermal storage, explicit authored contact rows, no native tick or Rapier
// step in the measured loop. These timings must not be labelled simulation FPS.
#include "fleet.hpp"

#include <algorithm>
#include <array>
#include <chrono>
#include <cstdint>
#include <filesystem>
#include <fstream>
#include <iomanip>
#include <iostream>
#include <locale>
#include <memory>
#include <stdexcept>
#include <string_view>
#include <vector>

namespace {
namespace tm=cybersand::terramechanics;
using cybersand::Material;
using cybersand::RectI64;
using cybersand::World;
using Clock=std::chrono::steady_clock;
constexpr std::size_t turns=512, warmup=32;
constexpr std::uint64_t offset=14695981039346656037ULL;
void require(bool condition,std::string_view reason) {
    if (!condition) throw std::runtime_error(std::string(reason));
}
void mix(std::uint64_t& hash,std::uint64_t value) {
    for (unsigned n=0;n<8;++n) { hash^=static_cast<std::uint8_t>(value>>(n*8)); hash*=1099511628211ULL; }
}
double micros(Clock::time_point a,Clock::time_point b) {
    return std::chrono::duration<double,std::micro>(b-a).count();
}
struct Summary { double p50=0,p95=0,p99=0,maximum=0; };
Summary summarize(std::vector<double> values) {
    require(!values.empty(),"timing series is empty");
    std::sort(values.begin(),values.end());
    const auto rank=[&](std::size_t percent) { return (values.size()*percent+99)/100-1; };
    return {values[rank(50)],values[rank(95)],values[rank(99)],values.back()};
}
struct Snapshot {
    std::vector<std::uint64_t> positions,payloads;
    std::uint64_t position_hash=offset,payload_hash=offset;
    friend bool operator==(const Snapshot&,const Snapshot&)=default;
};
Snapshot capture(const World& world,RectI64 region) {
    Snapshot out;
    out.positions.reserve(static_cast<std::size_t>(region.width*region.height));
    out.payloads.reserve(out.positions.capacity());
    for (auto y=region.y;y<region.y+region.height;++y) for (auto x=region.x;x<region.x+region.width;++x) {
        const auto material=world.stored_material(x,y);
        std::uint64_t payload=0;
        if (material!=Material::Empty) {
            payload=static_cast<std::uint8_t>(material) |
                (std::uint64_t{world.stored_state_a(x,y)}<<8) |
                (std::uint64_t{world.stored_state_b(x,y)}<<24) |
                (std::uint64_t{static_cast<std::uint16_t>(world.stored_temperature(x,y))}<<32);
            out.payloads.push_back(payload);
        }
        out.positions.push_back(payload); mix(out.position_hash,payload);
    }
    std::sort(out.payloads.begin(),out.payloads.end());
    for (auto payload:out.payloads) mix(out.payload_hash,payload);
    return out;
}
struct Semantic {
    std::uint64_t response_hash=offset,examinations=0,relocations=0,recovery_moves=0;
    std::uint32_t max_examinations=0,max_moves=0,max_hash_columns=0;
    std::uint32_t work_limited_turns=0,incomplete_turns=0,history_limited_turns=0;
    std::size_t history_columns=0;
    friend bool operator==(const Semantic&,const Semantic&)=default;
};
struct Result {
    RectI64 bounds{},patch{};
    unsigned assemblies=0;
    std::size_t resident_chunks=0,active_before=0,active_after=0;
    std::size_t cell_storage_bytes=0,native_storage_bytes=0,history_storage_bytes=0;
    double setup_us=0,cold_transaction_us=0;
    Summary projection{},soil{},hash{},transaction{};
    Semantic semantic{};
    Snapshot before{},after{};
    std::uint64_t history_hash=0;
};
cybersand::WorldConfig world_config() {
    cybersand::WorldConfig c;
    c.chunk_size=128; c.backend=cybersand::SimulationBackend::SerialInPlace;
    c.worker_threads=1; c.maximum_chunk_count=512; c.initial_chunk_reserve=512;
    c.active_chunk_capacity=512; c.active_core_capacity=256; c.deferred_event_capacity=64;
    return c;
}
void seed(World& world,RectI64 patch) {
    // Explicit native walls make this local census closed even though the
    // underlying World coordinates are unbounded. No invisible crop walls.
    for (std::int64_t y=0;y<patch.height;++y) for (std::int64_t x=0;x<patch.width;++x) {
        const bool wall=x==0 || x==patch.width-1 || y==patch.height-1;
        if (!wall && y<64) continue;
        const auto material=wall?Material::GraniteBlock:Material::Sand;
        require(world.set_cell_state(patch.x+x,patch.y+y,material,
            static_cast<std::uint16_t>((x*11+y*7)&255),
            static_cast<std::uint8_t>((x*3+y*13)&255)),"native seeded tuple refused");
        world.set_temperature(patch.x+x,patch.y+y,static_cast<std::int16_t>(180+(x*7+y*11)%41));
    }
}
Result run(RectI64 bounds,RectI64 patch,unsigned assemblies,bool reverse_rows) {
    Result out; out.bounds=bounds; out.patch=patch; out.assemblies=assemblies;
    tm::LabConfig cfg; cfg.world_bounds=bounds; cfg.prepared_region=bounds;
    cfg.history_capacity=16384; cfg.examination_budget=4096; cfg.move_budget=8;
    cfg.scan_up=2; cfg.scan_down=32;
    const auto started=Clock::now();
    auto world=std::make_unique<World>(world_config());
    auto lab=std::make_unique<tm::TerrainLab>(*world,cfg);
    seed(*world,patch);
    out.setup_us=micros(started,Clock::now());
    out.resident_chunks=world->chunk_count(); out.active_before=world->active_chunk_count();
    out.cell_storage_bytes=world->resident_cell_bytes();
    out.native_storage_bytes=world->current_resident_storage_bytes();
    out.history_storage_bytes=lab->history_storage_bytes();
    require(out.resident_chunks==static_cast<std::size_t>(bounds.width*bounds.height/16384),
        "actual complete native residency mismatch");
    out.before=capture(*world,patch);
    std::vector<double> projection,soil,hash,total;
    for (auto* series:{&projection,&soil,&hash,&total}) series->reserve(turns-warmup);
    for (std::size_t turn=0;turn<turns;++turn) {
        const auto cycle=turn%256,route=cycle<128?cycle:255-cycle;
        const bool backward=cycle>=128;
        std::array<tm::FleetTrackRow,48> rows{};
        std::size_t count=0;
        for (unsigned assembly=0;assembly<assemblies;++assembly)
            for (unsigned station=0;station<6;++station) for (unsigned side=0;side<2;++side) {
                tm::TrackContactRow row;
                row.station=station; row.side=side; row.contact=true; row.native_support=true;
                row.x=static_cast<double>(patch.x+32+static_cast<std::int64_t>(route)*2+assembly*48+station*6);
                row.y=static_cast<double>(patch.y+64); row.length=4; row.width=1; row.load=100;
                row.relative_speed=backward?-30:30; row.belt_speed=backward?-90:90;
                rows[count++]={assembly+1,7,row};
            }
        if (reverse_rows) std::reverse(rows.begin(),rows.begin()+static_cast<std::ptrdiff_t>(count));
        const auto begin=Clock::now();
        const auto batch=tm::project_fleet_contacts({rows.data(),count},bounds);
        const auto after_projection=Clock::now();
        require(batch.status==tm::FleetStatus::Ok,"authored fleet admission failed");
        const auto response=tm::apply_fleet(*lab,batch,true);
        const auto after_soil=Clock::now();
        out.history_hash=lab->state_hash();
        const auto end=Clock::now();
        if (turn==0) out.cold_transaction_us=micros(begin,end);
        if (turn>=warmup) {
            projection.push_back(micros(begin,after_projection)); soil.push_back(micros(after_projection,after_soil));
            hash.push_back(micros(after_soil,end)); total.push_back(micros(begin,end));
        }
        require(response.ok && response.count==assemblies*6 && response.lost_cells==0 &&
            response.removed_cells==response.deposited_cells,"actual fleet accounting failed");
        auto& s=out.semantic;
        s.examinations+=response.examined_cells; s.relocations+=response.removed_cells;
        s.recovery_moves+=response.recovery.moved_cells;
        s.max_examinations=std::max(s.max_examinations,response.examined_cells);
        s.max_moves=std::max(s.max_moves,response.removed_cells);
        s.max_hash_columns=std::max(s.max_hash_columns,static_cast<std::uint32_t>(lab->hash_columns_last_call()));
        s.work_limited_turns+=response.work_limited?1U:0U;
        s.incomplete_turns+=response.metrics_complete?0U:1U;
        s.history_limited_turns+=response.history_limited?1U:0U;
        mix(s.response_hash,response.examined_cells); mix(s.response_hash,response.removed_cells);
        mix(s.response_hash,response.recovery.moved_cells); mix(s.response_hash,response.recovery.loaded_columns);
        mix(s.response_hash,response.recovery.columns_visited); mix(s.response_hash,response.recovery.deferred_ticks);
        mix(s.response_hash,response.work_limited); mix(s.response_hash,response.metrics_complete);
        for (std::size_t i=0;i<response.count;++i) {
            const auto& r=response.contacts[i];
            for (auto value:{r.supported_columns,r.pressure_q8,r.support_q8,r.traction_q8,r.traction_capacity_q8,
                r.resistance_q8,r.sinkage_q8,r.compaction_q8,r.examined_cells,r.removed_cells}) mix(s.response_hash,value);
        }
        for (std::uint32_t i=0;i<response.recovery.move_count;++i) {
            const auto& move=response.recovery.moves[i];
            mix(s.response_hash,static_cast<std::uint64_t>(move.sx-patch.x));
            mix(s.response_hash,static_cast<std::uint64_t>(move.sy-patch.y));
            mix(s.response_hash,static_cast<std::uint64_t>(move.dx-patch.x));
            mix(s.response_hash,static_cast<std::uint64_t>(move.dy-patch.y));
            mix(s.response_hash,static_cast<std::uint8_t>(move.material));
        }
    }
    out.active_after=world->active_chunk_count(); out.semantic.history_columns=lab->history_count();
    out.after=capture(*world,patch);
    require(out.before.payloads==out.after.payloads,"complete material/state/temperature custody failed");
    require(out.before.positions!=out.after.positions && out.semantic.relocations>0,"no actual native work occurred");
    require(out.semantic.max_examinations<=tm::kFleetBudget.examinations && out.semantic.max_moves<=tm::kFleetBudget.moves,
        "global fleet budget exceeded");
    require(out.semantic.history_limited_turns==0 && lab->history_storage_bytes()==out.history_storage_bytes &&
        world->chunk_count()==out.resident_chunks,"local work expanded residency or saturated history");
    require(world->completed_tick_index()==0 && !world->has_failed(),"terrain-only scope violated native clock/failure contract");
    out.projection=summarize(projection); out.soil=summarize(soil); out.hash=summarize(hash); out.transaction=summarize(total);
    return out;
}
void write_summary(std::ostream& out,const Summary& s) {
    out<<"{\"p50\":"<<s.p50<<",\"p95\":"<<s.p95<<",\"p99\":"<<s.p99<<",\"maximum\":"<<s.maximum<<'}';
}
void write_result(std::ostream& out,const Result& r) {
    const auto& s=r.semantic;
    out<<"{\"extent\":["<<r.bounds.width<<','<<r.bounds.height<<"],\"patch_origin\":["<<r.patch.x<<','<<r.patch.y
       <<"],\"assemblies\":"<<r.assemblies<<",\"contacts\":"<<r.assemblies*6
       <<",\"resident_chunks\":"<<r.resident_chunks<<",\"resident_positions\":"<<r.resident_chunks*16384
       <<",\"native_cell_storage_bytes\":"<<r.cell_storage_bytes<<",\"native_owned_storage_bytes\":"<<r.native_storage_bytes
       <<",\"history_reserved_bytes\":"<<r.history_storage_bytes<<",\"history_columns\":"<<s.history_columns
       <<",\"active_chunks_before\":"<<r.active_before<<",\"active_chunks_after\":"<<r.active_after
       <<",\"setup_us\":"<<r.setup_us<<",\"cold_transaction_us\":"<<r.cold_transaction_us
       <<",\"settled_projection_us\":"; write_summary(out,r.projection);
    out<<",\"settled_soil_us\":"; write_summary(out,r.soil);
    out<<",\"settled_history_hash_us\":"; write_summary(out,r.hash);
    out<<",\"settled_total_transaction_us\":"; write_summary(out,r.transaction);
    out<<",\"examinations\":"<<s.examinations<<",\"relocations\":"<<s.relocations<<",\"recovery_moves\":"<<s.recovery_moves
       <<",\"max_examinations_per_turn\":"<<s.max_examinations<<",\"max_moves_per_turn\":"<<s.max_moves
       <<",\"max_history_hash_columns\":"<<s.max_hash_columns<<",\"work_limited_turns\":"<<s.work_limited_turns
       <<",\"incomplete_turns\":"<<s.incomplete_turns<<",\"history_limited_turns\":"<<s.history_limited_turns
       <<",\"payload_cells\":"<<r.before.payloads.size()<<",\"response_hash\":\""<<std::hex<<s.response_hash
       <<"\",\"before_payload_hash\":\""<<r.before.payload_hash<<"\",\"after_payload_hash\":\""<<r.after.payload_hash
       <<"\",\"before_position_hash\":\""<<r.before.position_hash<<"\",\"after_position_hash\":\""<<r.after.position_hash
       <<"\",\"history_hash\":\""<<r.history_hash<<std::dec<<"\",\"exact_reversed_row_replay\":true,\"exact_translated_world_equivalence\":true}";
}
} // namespace
int main(int argc,char** argv) {
    try {
        require(argc==3 && std::string_view(argv[1])=="--output","usage: fleet_performance --output <new-json-file>");
        const std::filesystem::path path=argv[2];
        require(!std::filesystem::exists(path),"preserve existing performance evidence");
        std::vector<Result> results;
        results.reserve(9);
        for (unsigned assemblies:{1U,2U,4U}) {
            std::unique_ptr<Result> control;
            for (unsigned shape=0;shape<3;++shape) {
                const RectI64 bounds=shape==0?RectI64{0,0,512,256}:shape==1?RectI64{0,0,8192,1024}:RectI64{0,0,4096,2048};
                const RectI64 patch=shape==0?RectI64{0,0,512,160}:shape==1?RectI64{7680,768,512,160}:RectI64{3584,1792,512,160};
                auto measured=run(bounds,patch,assemblies,false);
                const auto replay=run(bounds,patch,assemblies,true);
                require(measured.semantic==replay.semantic && measured.after==replay.after && measured.history_hash==replay.history_hash,
                    "reversed input rows changed actual work or native/history continuation");
                if (control) require(measured.semantic==control->semantic && measured.before==control->before && measured.after==control->after,
                    "landscape extent/translated origin changed matched native work or exact tuples");
                else control=std::make_unique<Result>(measured);
                std::cout<<"PASS terrain-only "<<bounds.width<<'x'<<bounds.height<<" assemblies="<<assemblies
                         <<" native_ticks=0 transactions="<<turns<<" moves="<<measured.semantic.relocations
                         <<" p50_us="<<measured.transaction.p50<<" p95_us="<<measured.transaction.p95<<'\n';
                results.push_back(std::move(measured));
            }
        }
        std::ofstream out(path,std::ios::binary);
        require(bool(out),"cannot write fleet performance report");
        out.imbue(std::locale::classic()); out<<std::fixed<<std::setprecision(3);
        out<<"{\"schema\":\"mechanogenesis-terrain-fleet-performance-v1\",\"status\":\"pass\",\"turns\":"<<turns
           <<",\"warmup_turns\":"<<warmup<<",\"native_cellular_ticks\":0,\"rapier_steps\":0,\"rendered_frames\":0"
           <<",\"scope\":\"Terrain transactions only: actual complete native residency, local matter and explicit authored contacts. No simulation TPS, coupled physics throughput, rendering FPS or owner GPU claim.\""
           <<",\"timing_scope\":\"Projection, conservative fleet application/local recovery and incremental history hash measured independently. First transaction and World/Lab/reservation/seeding setup separate; 32 initial turns excluded from settled percentiles. Census, output and exact replay checks outside measured loop.\""
           <<",\"memory_scope\":\"Native owned-storage estimates and fixed soil allocations, not process RSS. No per-turn whole-world scan or copy.\""
           <<",\"global_examination_limit\":24576,\"global_move_limit\":48,\"rows\":[";
        for (std::size_t i=0;i<results.size();++i) { if (i) out<<','; write_result(out,results[i]); }
        out<<"]}\n"; out.flush(); require(bool(out),"fleet report write failed");
        return 0;
    } catch (const std::exception& e) {
        std::cerr<<"FAIL terrain fleet performance: "<<e.what()<<'\n'; return 1;
    }
}
