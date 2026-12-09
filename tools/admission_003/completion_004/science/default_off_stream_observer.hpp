#pragma once
// Included only by the private, instrumented original default-off apparatus.
// Capture all original physical-hash bytes without changing a live World.
#include "cybersand/sha256.hpp"
#include "completion004_stream_observer.hpp"
#include <cstdlib>
#include <filesystem>
#include <fstream>
#include <iomanip>
#include <iostream>
#include <span>
#include <sstream>
#include <stdexcept>

namespace completion004_observer {
bool active=false;
std::vector<std::uint8_t> bytes;
std::size_t policy_begin=0, policy_end=0;
unsigned policy_marks=0;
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

namespace completion004_default_off {
inline std::string hex64(std::uint64_t value) {
    std::ostringstream out;
    out<<std::hex<<std::setfill('0')<<std::setw(16)<<value;
    return out.str();
}
inline std::uint64_t fnv(std::span<const std::uint8_t> data) {
    std::uint64_t value=1469598103934665603ULL;
    for(auto byte:data){value^=byte;value*=1099511628211ULL;}
    return value;
}
inline std::string sha(std::span<const std::uint8_t> data) {
    return cybersand::Sha256::hex(cybersand::Sha256::of(data));
}
inline void capture(const cybersand::World& world,std::uint64_t raw,std::uint64_t tick) {
    using namespace completion004_observer;
    bytes.clear(); bytes.reserve(64U*1024U*1024U); policy_marks=0;active=true;
#if defined(SCIENCE_CURRENT)
    const auto serial=cybersand::PhysicalStateHashOracle::read(world);
#else
    const auto serial=world.physical_state_hash();
#endif
    active=false;
    if(policy_marks!=2 || policy_end!=policy_begin+32 || policy_end>bytes.size()
       || raw!=serial || serial!=fnv(bytes)) throw std::runtime_error("incomplete physical byte capture");
    const auto& policy=world.liquid_solver_policy().policy_hash();
    if(!std::equal(policy.begin(),policy.end(),bytes.begin()+policy_begin))
        throw std::runtime_error("policy marker differs from actual policy identity");
    const cybersand::Sha256::Digest historical{
        0x4b,0x79,0x22,0xad,0x7b,0xad,0xb4,0x43,0x55,0x6d,0x82,0xea,0x0c,0x62,0x4c,0x25,
        0x9d,0xa7,0xb7,0x5e,0x85,0xf9,0x2f,0x87,0xcd,0xab,0x21,0x6f,0x95,0xca,0xb5,0x3a};
    auto copied=bytes;
    std::copy(historical.begin(),historical.end(),copied.begin()+policy_begin);
    const char* folder=std::getenv("COMPLETION004_CAUSAL_RAW");
    if(folder && *folder) {
        const auto path=std::filesystem::path(folder)/("tick"+std::to_string(tick)+".physical.bin");
        std::ofstream file(path,std::ios::binary);
        file.write(reinterpret_cast<const char*>(bytes.data()),bytes.size());
        if(!file.good()) throw std::runtime_error("physical witness write failed");
    }
    std::cerr<<"PHYSICAL_CAUSAL {\"tick\":"<<tick<<",\"bytes\":"<<bytes.size()
             <<",\"policy_begin\":"<<policy_begin<<",\"policy_end\":"<<policy_end
             <<",\"physical\":\""<<hex64(raw)<<"\",\"projected_physical\":\""<<hex64(fnv(copied))
             <<"\",\"content\":\""<<hex64(world.content_hash())
             <<"\",\"policy\":\""<<cybersand::Sha256::hex(policy)
             <<"\",\"stream_sha256\":\""<<sha(bytes)<<"\",\"projected_sha256\":\""<<sha(copied)
             <<"\",\"prefix_sha256\":\""<<sha({bytes.data(),policy_begin})
             <<"\",\"suffix_sha256\":\""<<sha({bytes.data()+policy_end,bytes.size()-policy_end})<<"\"}\n";
}
}
