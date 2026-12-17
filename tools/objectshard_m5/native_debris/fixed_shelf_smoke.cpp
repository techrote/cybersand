// Native-only fixed-shelf performance and exactness preflight; scripted owner, no Rapier.
#include "world_lane.hpp"
#include "cybersand/object_shard_coordinator.hpp"
#include <algorithm>
#include <array>
#include <charconv>
#include <string_view>
#include <chrono>
#include <cstdint>
#include <cstdlib>
#include <iostream>
#include <map>
#include <utility>
#include <stdexcept>
#include <vector>
using namespace m5_debris;
using namespace m5_debris::world_v2;
using cybersand::Material;
using cybersand::World;
namespace os = cybersand::object_shard;
namespace {
using Clock = std::chrono::steady_clock;
void require(bool b, const char* why) { if (!b) throw std::runtime_error(why); }
void mix(std::uint64_t& h, std::uint64_t x) { h = (h ^ x) * 1099511628211ULL; }
std::uint64_t ns(Clock::time_point from, Clock::time_point to) {
    return static_cast<std::uint64_t>(std::chrono::duration_cast<std::chrono::nanoseconds>(to-from).count());
}
struct Owner {
    bool capture{};
    std::uint64_t order=14695981039346656037ULL, proposals{}, commits{};
    static OwnerContactDecision propose(void* ptr, const OwnerContactRequest& r) noexcept {
        auto& o=*static_cast<Owner*>(ptr); ++o.proposals;
        if (o.capture) {
            mix(o.order, r.serial); mix(o.order, r.mask_id);
            mix(o.order, r.source.x); mix(o.order, r.source.y);
            mix(o.order, r.blocker.x); mix(o.order, r.blocker.y);
            mix(o.order, r.velocity.x); mix(o.order, r.velocity.y); mix(o.order, r.velocity_residual);
        }
        OwnerContactDecision d; d.disposition=OwnerContactDisposition::resolve; d.receipt=o.proposals;
        return d;
    }
    static bool commit(void* ptr, const OwnerContactRequest&, const OwnerContactDecision& d) noexcept {
        auto& o=*static_cast<Owner*>(ptr);
        if (d.receipt != o.commits+1) return false;
        ++o.commits; return true;
    }
};
struct Result {
    std::uint64_t trace{}, final_world{}, proposed{}, committed{}, asleep{};
    friend bool operator==(const Result&, const Result&)=default;
};
Result run(unsigned columns, unsigned rows, unsigned workers, unsigned arm, bool timed, bool sleep,
           unsigned warmup, unsigned count, unsigned repetition=0) {
    const int width=std::max(64,static_cast<int>(columns*2+16));
    const int height=std::max(64,static_cast<int>(rows+36));
    constexpr int first=8;
    const int mask_y=first+static_cast<int>(rows);
    cybersand::WorldConfig config; config.worker_threads=workers; World world(config);
    world.reserve_region({0,0,width,height}); world.reserve_temperature_region({0,0,width,height});
    world.set_simulation_region(cybersand::RectI64{0,0,width,height});
    world.configure_transient_obstacles({0,0,width,height},true);
    for(int x=0;x<width;++x) world.set(x,height-4,Material::Wall);
    (void)world.tick();
    os::Config cfg; cfg.scenario=0; cfg.world_bounds={0,0,static_cast<std::uint16_t>(width),static_cast<std::uint16_t>(height)};
    cfg.limits.max_area=4096; cfg.limits.max_total_area=4096; os::Coordinator coordinator(world,cfg);
    const unsigned population=columns*rows;
    Lane lane(world,42,width,height,population,Contact::finite,PeerSupport::provisional,
              RestSupport::completed_hard_below,GravityLaw::original_60_ballistic);
    require(lane.set_settlement_shortcuts(arm&1U,arm&2U),"shortcut configuration");
    require(!lane.debris_sleep() && lane.set_debris_sleep(sleep),"sleep configuration");
    Owner owner; owner.capture=!timed;
    require(lane.set_owner_contact_resolver(&owner,Owner::propose,Owner::commit),"scripted shelf owner");
    for(unsigned col=0;col<columns;++col) {
        const int x=first+static_cast<int>(2*col);
        for(unsigned row=0;row<rows;++row) world.set(x,first+static_cast<int>(row),Material::Wood);
        const std::uint16_t mask=col<columns/2?100:101;
        require(world.set_transient_obstacle(x,mask_y,mask),"scripted shelf mask");
        for(unsigned row=0;row<rows;++row)
            require(lane.admit({x,first+static_cast<int>(row)},{0,256})==Admission::accepted,"native admission");
    }
    const auto inventory=world.quantity_ledger().material_cells;
    const auto initial=world.completed_tick_index();
    std::uint64_t trace=14695981039346656037ULL; unsigned observed=0;
    std::vector<std::uint64_t> sample, begin_samples, native_samples, finish_samples;
    for(auto* series:{&sample,&begin_samples,&native_samples,&finish_samples}) series->reserve(count);
    std::uint64_t measured_owner_calls{}, measured_prediction{}, measured_chain{};
    for(unsigned i=0;i<warmup+count;++i) {
        if(timed && i==warmup) {
            measured_owner_calls=owner.proposals;
            measured_prediction=lane.stats().settle_predicted;
            measured_chain=lane.stats().settle_chain_reused;
        }
        const auto start=Clock::now();
        require(lane.begin_interval(4),"native interval begin");
        const auto tick=Clock::now(); const auto native=world.tick();
        const auto finish=Clock::now();
        require(lane.finish_interval(ns(tick,finish)),"native interval finish");
        const auto end=Clock::now();
        if(timed && i>=warmup) {
            sample.push_back(ns(start,end)); begin_samples.push_back(ns(start,tick));
            native_samples.push_back(ns(tick,finish)); finish_samples.push_back(ns(finish,end));
        }
        observed=std::max(observed,native.worker_threads_observed);
        require(world.completed_tick_index()==initial+i+1,"one native tick per interval");
        require(lane.active()==population&&lane.stats().revoked==0&&owner.proposals==owner.commits,
                "retained population and complete scripted owner transaction");
        if(!timed) {
            mix(trace,world.physical_state_hash()); mix(trace,owner.order);
            for(const auto& p:lane.completed(true).motion) {
                mix(trace,p.id);mix(trace,p.q.x);mix(trace,p.q.y);mix(trace,p.v.x);mix(trace,p.v.y);
                mix(trace,p.residual.velocity);mix(trace,p.residual.position);
            }
        }
    }
    require(world.quantity_ledger().material_cells==inventory,"material census preserved");
    require(lane.stats().owner_contacts>0,"owner path exercised");
    require((lane.stats().settle_predicted>0)==bool(arm&1U),"prediction arm exercised");
    require((lane.stats().settle_chain_reused>0)==bool(arm&2U),"chain arm exercised");
    if(sleep) require(lane.stats().asleep_now>0,"sleep arm exercised");
    if(timed) {
        auto percentile=[](std::vector<std::uint64_t>& v,unsigned n) {
            std::sort(v.begin(),v.end()); return v[(v.size()*n+99)/100-1];
        };
        const auto& s=lane.stats();
        std::cout<<"{\"case\":\"fixed-shelf\",\"pieces\":"<<population<<",\"workers\":"<<workers
                 <<",\"workers_observed\":"<<observed<<",\"segments\":4,\"arm\":"<<arm
                 <<",\"sleep\":"<<(sleep?"true":"false")<<",\"warmup\":"<<warmup<<",\"samples\":"<<sample.size()
                 <<",\"repetition\":"<<repetition<<",\"p50_ns\":"<<percentile(sample,50)
                 <<",\"p95_ns\":"<<percentile(sample,95)
                 <<",\"begin_p50_ns\":"<<percentile(begin_samples,50)<<",\"begin_p95_ns\":"<<percentile(begin_samples,95)
                 <<",\"world_p50_ns\":"<<percentile(native_samples,50)<<",\"world_p95_ns\":"<<percentile(native_samples,95)
                 <<",\"finish_p50_ns\":"<<percentile(finish_samples,50)<<",\"finish_p95_ns\":"<<percentile(finish_samples,95)
                 <<",\"owner_calls_sampled\":"<<owner.proposals-measured_owner_calls
                 <<",\"prediction_sampled\":"<<s.settle_predicted-measured_prediction
                 <<",\"chain_sampled\":"<<s.settle_chain_reused-measured_chain
                 <<",\"owner_calls_total\":"<<owner.proposals<<",\"asleep\":"<<s.asleep_now
                 <<",\"peer_dependency_visits\":"<<s.peer_dependency_visits<<",\"settle_predicted\":"<<s.settle_predicted
                 <<",\"settle_chain_reused\":"<<s.settle_chain_reused<<",\"contact_events\":"<<s.contact_events<<"}\n"<<std::flush;
    }
    const Result result{trace,world.physical_state_hash(),owner.proposals,owner.commits,lane.stats().asleep_now};
    if (sleep) {
        // Post-timing completed-sleeper inventory only, not a gravity omission receipt.
        auto motion=lane.completed(true).motion;
        std::sort(motion.begin(),motion.end(),[](const Piece& a,const Piece& b){return a.q.y>b.q.y;});
        std::map<std::pair<int,int>,std::uint16_t> root_by_cell;
        std::array<unsigned,2> roots{};
        unsigned direct=0;
        for(const auto& p:motion) if(p.asleep) {
            const auto c=floor_cell(p.q);
            const auto below=std::pair{c.x,c.y+1};
            auto root=p.support_mask;
            if(root) {
                ++direct;
                require(world.transient_obstacle_at(below.first,below.second)==root,"direct root matches native mask");
            } else {
                const auto dependency=root_by_cell.find(below);
                require(dependency!=root_by_cell.end(),"settled chain must reach exactly one witnessed root");
                root=dependency->second;
            }
            require(root==100||root==101,"unrecognized shelf root");
            require(root_by_cell.emplace(std::pair{c.x,c.y},root).second,"no double-counted native cell");
            ++roots[root-100];
        }
        require(roots[0]==(columns/2)*rows && roots[1]==(columns-columns/2)*rows && direct==columns,
                "exact two-shelf completed inventory");
        const auto before_sleep=lane.stats(); const std::array<std::uint16_t,1> moving{100};
        require(lane.set_moving_supports(moving),"bound first shelf motion");
        require(lane.begin_interval(4),"moving shelf begin");
        (void)world.tick();
        require(lane.finish_interval(),"moving shelf completion");
        require(lane.stats().asleep_now==roots[1]&&lane.stats().wakes-before_sleep.wakes==roots[0]&&
                world.quantity_ledger().material_cells==inventory,"selective chain wake and native material custody");
        std::cout<<"{\"case\":\"fixed-shelf-root-audit\",\"scope\":\"completed-asleep-inventory-not-load-application\","
                 <<"\"pieces\":"<<population<<",\"repetition\":"<<repetition<<",\"owner100\":"<<roots[0]
                 <<",\"owner101\":"<<roots[1]<<",\"direct\":"<<direct<<",\"wake100\":"<<roots[0]
                 <<",\"still_asleep101\":"<<roots[1]<<"}\n"<<std::flush;
    }
    return result;
}
}
int main(int argc,char** argv) {
    try {
        
        require(argc==2||argc==3,"usage: fixed-shelf-smoke SIDE [REPETITIONS]");
        auto integer=[](std::string_view input,unsigned minimum,unsigned maximum) {
            unsigned value{}; const auto [end,error]=std::from_chars(input.data(),input.data()+input.size(),value);
            require(error==std::errc{}&&end==input.data()+input.size()&&value>=minimum&&value<=maximum,"bounded positive integer");
            return value;
        };
        const auto side=integer(argv[1],4,128), repetitions=argc==3?integer(argv[2],1,6):1;
        constexpr unsigned warm=40,count=48;
        const auto reference=run(side,side,1,0,false,false,warm,count);
        for(unsigned workers:{1U,4U}) for(unsigned arm:{0U,1U,2U,3U})
            require(run(side,side,workers,arm,false,false,warm,count)==reference,"exactness failed");
        constexpr std::array<std::pair<unsigned,unsigned>,5> arms{{{1,0},{1,1},{1,2},{1,3},{4,3}}};
        for(unsigned repetition=0;repetition<repetitions;++repetition) {
            std::array<Result,5> outputs{};
            for(unsigned i=0;i<arms.size();++i) {
                const auto k=(i+repetition)%arms.size();
                const auto [workers,arm]=arms[k];
                outputs[k]=run(side,side,workers,arm,true,false,warm,count,repetition);
            }
            require(std::all_of(outputs.begin(),outputs.end(),[&](auto r){return r==outputs[0];})
                && outputs[0].final_world==reference.final_world,"timing arms differ in final world or owner counts");
            run(side,side,1,3,true,true,warm,count,repetition); // not a physics-equivalence arm
        }
        std::cout<<"{\"case\":\"fixed-shelf-total\",\"exactness_arms\":8,\"scope\":\"scripted-owner-native-only\",\"status\":\"PASS\"}\n";
    } catch(const std::exception& e) {std::cerr<<"FIXED_SHELF_FAILURE: "<<e.what()<<'\n'; return 1;}
}
