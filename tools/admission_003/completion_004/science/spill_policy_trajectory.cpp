// Additive COMPLETION-004 scientific observer. Never an acceptance replacement.
// The original spill fixtures and all production World state remain unchanged.
// A private exported source copy observes the original serial physical-hash
// byte writer. This file independently reconstructs FNV and the policy-only
// copied-byte projection; it never substitutes any bytes inside a live World.
#include "cybersand/world.hpp"
#include "cybersand/sha256.hpp"
#include "completion004_stream_observer.hpp"

#include <algorithm>
#include <array>
#include <cstdint>
#include <filesystem>
#include <fstream>
#include <iomanip>
#include <iostream>
#include <span>
#include <sstream>
#include <stdexcept>
#include <string>
#include <vector>

namespace completion004_observer {
bool active = false;
std::vector<std::uint8_t> bytes;
std::size_t policy_begin = 0;
std::size_t policy_end = 0;
unsigned policy_marks = 0;
}

#if defined(SCIENCE_CURRENT)
namespace cybersand {
class PhysicalStateHashOracle {
public:
    static std::uint64_t read(const World& world) {
        return world.physical_state_hash_oracle(std::nullopt);
    }
};
}
#endif

namespace {
using namespace cybersand;
constexpr std::uint64_t kInitial = 1469598103934665603ULL;
constexpr std::uint64_t kPrime = 1099511628211ULL;
const Sha256::Digest kHistoricalPolicy{
    0x4b,0x79,0x22,0xad,0x7b,0xad,0xb4,0x43,0x55,0x6d,0x82,0xea,0x0c,0x62,0x4c,0x25,
    0x9d,0xa7,0xb7,0x5e,0x85,0xf9,0x2f,0x87,0xcd,0xab,0x21,0x6f,0x95,0xca,0xb5,0x3a};

void require(bool condition, const std::string& message) {
    if (!condition) throw std::runtime_error(message);
}
std::string hex64(std::uint64_t n) {
    std::ostringstream out;
    out << std::hex << std::setfill('0') << std::setw(16) << n;
    return out.str();
}
std::string digest(std::span<const std::uint8_t> bytes) {
    return Sha256::hex(Sha256::of(bytes));
}
std::uint64_t fnv(std::span<const std::uint8_t> bytes) {
    auto h = kInitial;
    for (const auto value : bytes) { h ^= value; h *= kPrime; }
    return h;
}
void rect(World& world, int x, int y, int width, int height, Material material) {
    for (int yy = y; yy < y + height; ++yy)
        for (int xx = x; xx < x + width; ++xx) world.set(xx, yy, material);
}
void box(World& world, int width, int height) {
    rect(world,0,0,width,1,Material::Wall);
    rect(world,0,height-1,width,1,Material::Wall);
    rect(world,0,0,1,height,Material::Wall);
    rect(world,width-1,0,1,height,Material::Wall);
}
WorldConfig config(unsigned workers, unsigned substeps, bool spill=false, bool ballistic=false) {
    WorldConfig result;
    result.worker_threads=workers;
    result.parallel_job_threshold=2;
    result.maximum_chunk_count=128;
    result.active_chunk_capacity=128;
    result.wave_flow.enabled=true;
    result.wave_flow.substeps=static_cast<std::uint8_t>(substeps);
#if !defined(SCIENCE_HISTORICAL_BASE)
    result.wave_flow.spill.enabled=spill;
#else
    require(!spill,"historical base has no spill law");
#endif
    result.ballistic_water.enabled=ballistic;
    return result;
}

std::uint64_t observe(World& world, const std::string& key, int last_tick,
                     const std::filesystem::path& output, std::uint64_t expected_physical,
                     std::uint64_t expected_state, std::uint64_t expected_content=0) {
    require(!world.has_failed(),"failed World at "+key);
    const auto raw=world.physical_state_hash();
    const auto state=world.state_hash(), content=world.content_hash();
    const auto policy=world.liquid_solver_policy().policy_hash();
    auto& b=completion004_observer::bytes;
    b.clear();
    completion004_observer::policy_marks=0;
    completion004_observer::active=true;
#if defined(SCIENCE_CURRENT)
    const auto serial=PhysicalStateHashOracle::read(world);
#else
    const auto serial=world.physical_state_hash();
#endif
    completion004_observer::active=false;
    const auto begin=completion004_observer::policy_begin;
    const auto end=completion004_observer::policy_end;
    require(completion004_observer::policy_marks==2 && end==begin+32 && end<=b.size(),
            "unproved physical policy boundary at "+key);
    require(std::equal(policy.begin(),policy.end(),b.begin()+static_cast<std::ptrdiff_t>(begin)),
            "physical stream does not contain actual policy at marked boundary");
    require(raw==serial && serial==fnv(b),"independent serial reconstruction differs at "+key);
    const auto prefix=digest(std::span<const std::uint8_t>(b.data(),begin));
    const auto suffix=digest(std::span<const std::uint8_t>(b.data()+end,b.size()-end));
    const auto actual_sha=digest(b);
    auto projected=b;
    std::copy(kHistoricalPolicy.begin(),kHistoricalPolicy.end(),projected.begin()+static_cast<std::ptrdiff_t>(begin));
    const auto projected_fnv=fnv(projected);
    const auto projected_sha=digest(projected);
    const auto tick=world.tick_index();
    if (tick==0 || tick==static_cast<unsigned>(last_tick)) {
        const auto name=key+"-tick"+std::to_string(tick)+".physical.bin";
        std::ofstream stream(output/name,std::ios::binary);
        stream.write(reinterpret_cast<const char*>(b.data()),static_cast<std::streamsize>(b.size()));
        require(stream.good(),"raw physical stream write failed");
    }
    const auto q=world.quantity_ledger();
    const auto wave=world.wave_flow_diagnostics();
    std::cout << "{\"case\":\"" << key << "\",\"tick\":" << tick
              << ",\"completed_tick\":" << world.completed_tick_index()
              << ",\"physical\":\"" << hex64(raw) << "\",\"diagnostic_policy_projected\":\"" << hex64(projected_fnv)
              << "\",\"state\":\"" << hex64(state) << "\",\"content\":\"" << hex64(content)
              << "\",\"policy\":\"" << Sha256::hex(policy)
              << "\",\"stream_sha256\":\"" << actual_sha << "\",\"projected_stream_sha256\":\"" << projected_sha
              << "\",\"prefix_sha256\":\"" << prefix << "\",\"suffix_sha256\":\"" << suffix
              << "\",\"stream_bytes\":" << b.size() << ",\"policy_begin\":" << begin << ",\"policy_end\":" << end
              << ",\"water_visible\":" << q.water_visible << ",\"water_overfill\":" << q.water_overfill
              << ",\"water_ballistic\":" << q.water_ballistic << ",\"wave_moved_units\":" << wave.moved_units
              << ",\"body_contacts\":" << world.transient_contact_count(1)
              << ",\"body_impulse_x\":" << world.transient_contact_impulse_x(1)
              << ",\"body_impulse_y\":" << world.transient_contact_impulse_y(1);
    if (tick==static_cast<unsigned>(last_tick)) {
        std::cout << ",\"expected_physical\":\"" << hex64(expected_physical)
                  << "\",\"actual_original_pin_pass\":" << (raw==expected_physical ? "true":"false")
                  << ",\"diagnostic_projected_pin_pass\":" << (projected_fnv==expected_physical ? "true":"false");
        require(projected_fnv==expected_physical,"diagnostic projection differs from original pin at "+key);
        require(state==expected_state,"original state pin differs at "+key);
        if (expected_content) require(content==expected_content,"original content pin differs at "+key);
    }
    std::cout << "}\n";
    return projected_fnv;
}

struct Golden { int scene; unsigned substeps,workers; std::uint64_t physical,state,content; };
constexpr Golden kBaseLaw[]={
    {0,1,1,0x844fd61f59021a8aULL,0x25901bdfd968b993ULL,0xfa45619fc83ac4cdULL},
    {0,1,4,0x844fd61f59021a8aULL,0x25901bdfd968b993ULL,0xfa45619fc83ac4cdULL},
    {0,3,1,0xa9660fab732c5bbcULL,0xbd2b22d4a5f6e80aULL,0x118ec4257a1028e8ULL},
    {0,3,4,0xa9660fab732c5bbcULL,0xbd2b22d4a5f6e80aULL,0x118ec4257a1028e8ULL},
    {1,1,1,0xe411c9c748147d80ULL,0xb1348ae054c63cbdULL,0x43999505777f49f3ULL},
    {1,1,4,0xe411c9c748147d80ULL,0xb1348ae054c63cbdULL,0x43999505777f49f3ULL},
    {1,3,1,0xad40bf19f78ae119ULL,0x37e3ba858b0b0eeeULL,0xb64234684900bc53ULL},
    {1,3,4,0xad40bf19f78ae119ULL,0x37e3ba858b0b0eeeULL,0xb64234684900bc53ULL},
    {2,1,1,0x9d9ec4def35afb59ULL,0xb0dbf26da7078a1fULL,0x47e48c201bf2b286ULL},
    {2,1,4,0x9d9ec4def35afb59ULL,0xb0dbf26da7078a1fULL,0x47e48c201bf2b286ULL},
    {2,3,1,0x1b1d302b9af3c235ULL,0x8b462a09edafdf3cULL,0x10d5344ac7d6afd8ULL},
    {2,3,4,0x1b1d302b9af3c235ULL,0x8b462a09edafdf3cULL,0x10d5344ac7d6afd8ULL},
};
void base(const std::filesystem::path& output) {
    for (const auto& g:kBaseLaw) {
        auto cfg=config(g.workers,g.substeps);
#if defined(SCIENCE_CURRENT)
        if (g.workers==4) {
            cfg.wave_flow.spill.fall=7;
            cfg.wave_flow.spill.launch_budget=9;
            cfg.wave_flow.spill.sheet_rate=127;
            cfg.wave_flow.spill.full_face=1;
            cfg.wave_flow.spill.deep_draw=64;
            cfg.wave_flow.spill.coyote_ticks=8;
        }
#endif
        World w(cfg); const int n=300; box(w,n,n);
        if (g.scene==0) {
            rect(w,1,120,90,179,Material::Water);
            for (int x=150;x<260;x+=7)
                (void)w.set_cell_state(x,40+x%23,Material::Water,static_cast<std::uint16_t>(30+x%200),0);
        } else if (g.scene==1) {
            rect(w,1,140,150,3,Material::Wall);
            rect(w,1,90,150,50,Material::Water);
            rect(w,1,260,298,39,Material::Water);
        } else {
            rect(w,1,200,298,99,Material::Water);
            rect(w,20,180,40,20,Material::Water);
            w.set_simulation_region(RectI64{0,0,192,n});
        }
        const auto key="base-s"+std::to_string(g.scene)+"-sub"+std::to_string(g.substeps)+"-w"+std::to_string(g.workers);
        observe(w,key,400,output,g.physical,g.state,g.content);
        for (int t=0;t<400;++t) { (void)w.tick(); observe(w,key,400,output,g.physical,g.state,g.content); }
    }
}
#if !defined(SCIENCE_HISTORICAL_BASE)
void stream(const std::filesystem::path& output) {
    struct Pin {int ballistic,share;std::uint64_t physical,state;};
    constexpr Pin pins[]={
        {0,0,0x52e829f3cb1be141ULL,0xf005b77dbc1b9234ULL},
        {0,64,0x53e78f8bcb64f901ULL,0x3607e6cf5512cff4ULL},
        {1,0,0x52796ca29d7a2ec9ULL,0xd23bc389f5766534ULL},
        {1,64,0x8739a49c8ea34e20ULL,0xc897f8bd4d68bdf8ULL},
    };
    for (const auto& pin:pins) {
        auto cfg=config(4,1,true,pin.ballistic!=0);
        cfg.wave_flow.spill.stream_share=pin.share;
#if defined(SCIENCE_CURRENT)
        cfg.wave_flow.spill.stream_draw=0;
#endif
        World w(cfg); box(w,384,320);
        rect(w,1,120,139,4,Material::Wall);
        rect(w,1,60,139,60,Material::Water);
        const auto key="stream-b"+std::to_string(pin.ballistic)+"-share"+std::to_string(pin.share)+"-w4";
        observe(w,key,120,output,pin.physical,pin.state);
        for (int t=0;t<120;++t) { (void)w.tick(); observe(w,key,120,output,pin.physical,pin.state); }
    }
}
#endif
}

int main(int argc,char** argv) {
    try {
        require(argc==3,"usage: observer base|stream output-directory");
        const std::string family=argv[1];
        const std::filesystem::path output=argv[2];
        std::filesystem::create_directories(output);
        completion004_observer::bytes.reserve(16U*1024U*1024U);
        if (family=="base") base(output);
#if !defined(SCIENCE_HISTORICAL_BASE)
        else if (family=="stream") stream(output);
#endif
        else throw std::runtime_error("unregistered family");
        return 0;
    } catch(const std::exception& e) {
        completion004_observer::active=false;
        std::cerr << "SCIENTIFIC OBSERVER FAILURE: " << e.what() << '\n';
        return 1;
    }
}
