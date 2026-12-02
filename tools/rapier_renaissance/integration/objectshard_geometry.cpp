// Research apparatus: compile against the exact inspected ObjectShard source.
// It exercises native storage/geometry only, without World, Godot or Rapier.
#include "cybersand/object_shard.hpp"
#include <algorithm>
#include <chrono>
#include <cstdint>
#include <iostream>
#include <map>
#include <set>
#include <stdexcept>
#include <string>
#include <tuple>
#include <vector>

namespace os = cybersand::object_shard;
using Clock = std::chrono::steady_clock;
using Key = std::tuple<unsigned,unsigned,unsigned,unsigned>;
std::uint64_t ns(Clock::time_point start) {
    return std::chrono::duration_cast<std::chrono::nanoseconds>(Clock::now()-start).count();
}
void require(os::Outcome actual, os::Outcome expected = os::Outcome::Accepted) {
    if (actual != expected) throw std::runtime_error(os::outcome_name(actual));
}
std::uint32_t hash(std::uint32_t x) {
    x ^= x >> 16; x *= 0x7feb352dU; x ^= x >> 15; x *= 0x846ca68bU; return x ^ (x >> 16);
}
bool occupied(const std::string& fixture, unsigned x, unsigned y, unsigned n) {
    if (fixture=="solid") return true;
    if (fixture=="stripes") return x%8<2;
    if (fixture=="lattice") return x%8==0 || y%8==0;
    if (fixture=="checkerboard") return (x+y)%2==0;
    if (fixture=="eroded") return hash(y*n+x+0x93471U)%13!=0;
    if (fixture=="diagonal") return x==y || x+1==y;
    throw std::runtime_error("unknown fixture");
}
std::set<Key> keys(std::span<const os::Rect> rectangles) {
    std::set<Key> result;
    for (auto r:rectangles) result.emplace(r.x,r.y,r.width,r.height);
    return result;
}
std::size_t common(const std::set<Key>& a,const std::set<Key>& b) {
    std::size_t count=0; for(const auto& key:a) count+=b.contains(key); return count;
}
bool exact_cover(const std::vector<std::uint8_t>& mask,unsigned n,std::span<const os::Rect> rectangles) {
    std::vector<unsigned> counts(mask.size());
    for(auto r:rectangles) {
        if(!r.width || !r.height || r.x+r.width>n || r.y+r.height>n) return false;
        for(unsigned y=r.y;y<r.y+r.height;++y) for(unsigned x=r.x;x<r.x+r.width;++x) ++counts[y*n+x];
    }
    for(std::size_t i=0;i<mask.size();++i) if(counts[i]!=mask[i]) return false;
    return true;
}
// Independent representation experiment: the same exact run-cover idea with
// fixed tile boundaries. This is not a proposed production implementation.
std::vector<os::Rect> tiled_cover(const std::vector<std::uint8_t>& mask,unsigned n,unsigned tile) {
    std::vector<os::Rect> result;
    for(unsigned ty=0;ty<n;ty+=tile) for(unsigned tx=0;tx<n;tx+=tile) {
        std::map<std::pair<unsigned,unsigned>,std::size_t> previous;
        for(unsigned y=ty;y<std::min(n,ty+tile);++y) {
            std::map<std::pair<unsigned,unsigned>,std::size_t> current;
            for(unsigned x=tx;x<std::min(n,tx+tile);) {
                if(!mask[y*n+x]) {++x;continue;}
                const auto begin=x;
                while(x<std::min(n,tx+tile) && mask[y*n+x]) ++x;
                const auto span=std::make_pair(begin,x-begin);
                auto found=previous.find(span);
                if(found!=previous.end()) {++result[found->second].height;current[span]=found->second;}
                else {current[span]=result.size();result.push_back({static_cast<std::uint16_t>(begin),static_cast<std::uint16_t>(y),static_cast<std::uint16_t>(x-begin),1});}
            }
            previous=std::move(current);
        }
    }
    return result;
}
void activate(os::Registry& registry,os::Handle handle) {
    auto* shard=registry.find(handle);const auto& g=shard->geometry();
    require(shard->acknowledge_geometry(g.revision,g.mask_digest,g.shape_digest));
    require(registry.reserve_physics(handle)); require(registry.commit(handle));
    require(registry.advance(handle,os::Phase::CommittedInactive,os::Phase::TerrainInstalled));
    require(registry.advance(handle,os::Phase::TerrainInstalled,os::Phase::MaskApplied));
    require(registry.advance(handle,os::Phase::MaskApplied,os::Phase::ReadyToActivate));
    require(registry.advance(handle,os::Phase::ReadyToActivate,os::Phase::Active));
}
void row(const std::string& fixture,unsigned n,unsigned cap,int repeat,const std::string& phase,
         os::Outcome outcome,std::uint64_t duration,const os::Shard& shard,std::size_t retained,
         std::size_t before,std::size_t tile_shapes,std::size_t tile_retained,int correct,
         std::uint64_t mutation_ns=0,std::uint64_t geometry_ns=0) {
    const auto& g=shard.geometry();
    std::cout<<fixture<<','<<n<<','<<cap<<','<<repeat<<','<<phase<<','<<os::outcome_name(outcome)<<','
        <<duration<<','<<g.shapes.size()<<','<<shard.counts().structural<<','<<g.islands<<','
        <<retained<<','<<before<<','<<tile_shapes<<','<<tile_retained<<','<<correct<<','
        <<shard.memory_usage().retained_bytes<<','<<mutation_ns<<','<<geometry_ns<<','
        <<g.mask_digest<<','<<g.shape_digest<<'\n';
}
int main(int argc,char** argv) try {
    const int repeats=argc>1?std::stoi(argv[1]):20;
    std::cout<<"fixture,n,shape_cap,repeat,phase,outcome,elapsed_ns,shapes,structural,islands,retained_shapes,before_shapes,tile16_shapes,tile16_retained,exact_cover,shard_retained_bytes,mutation_ns,geometry_ns,mask_digest,shape_digest\n";
    for(unsigned n:{32U,64U,128U,256U}) for(unsigned cap:{256U,4096U})
    for(const std::string fixture:{"solid","stripes","lattice","checkerboard","eroded","diagonal"}) {
        // Repetitions -3..-1 are retained warm-ups, never silently removed.
        for(int repeat=-3;repeat<repeats;++repeat) {
            os::Limits limits; limits.max_shards=1;limits.max_area=n*n;limits.max_total_area=n*n;limits.max_shapes=cap;
            os::Registry registry(limits,1,1);os::Handle handle;
            require(registry.prepare({0,0,static_cast<std::uint16_t>(n),static_cast<std::uint16_t>(n)},0,handle));
            auto* shard=registry.find(handle);std::vector<std::uint8_t> mask(n*n);
            for(unsigned y=0;y<n;++y) for(unsigned x=0;x<n;++x) if(occupied(fixture,x,y,n)) {
                mask[y*n+x]=1;require(shard->set_cell(y*n+x,{cybersand::Material::Concrete,0,0,200},os::Role::Structural,0));
            }
            auto start=Clock::now();auto outcome=registry.finish_preparation(handle);const auto creation_ns=ns(start);
            auto tiled=tiled_cover(mask,n,16);
            if(outcome!=os::Outcome::Accepted) {
                // -1 means not evaluated: capacity refusal is not a successful
                // exact-cover validation of unpublished geometry.
                row(fixture,n,cap,repeat,"initial_cover",outcome,creation_ns,*shard,0,0,tiled.size(),0,-1);
                continue;
            }
            bool correct=exact_cover(mask,n,shard->geometry().shapes) && exact_cover(mask,n,tiled);
            if(!correct) throw std::runtime_error("initial cover mismatch");
            const auto original=keys(shard->geometry().shapes),original_tiled=keys(tiled);
            row(fixture,n,cap,repeat,"initial_cover",outcome,creation_ns,*shard,0,0,tiled.size(),0,correct);
            activate(registry,handle);
            start=Clock::now();
            for(unsigned i=0;i<100;++i) require(registry.rebuild_geometry(handle,1));
            const auto nochange_ns=ns(start);
            row(fixture,n,cap,repeat,"clean_geometry_100_calls",os::Outcome::Accepted,nochange_ns,*shard,original.size(),original.size(),tiled.size(),tiled.size(),true);
            // A small contiguous edit centered in the body; retain explicit
            // capacity refusals and verify that they leave payload unchanged.
            std::vector<std::uint32_t> edits;
            for(unsigned y=n/2;y<std::min(n,n/2+4);++y) for(unsigned x=n/2;x<std::min(n,n/2+4);++x)
                if(mask[y*n+x]) edits.push_back(y*n+x);
            if(edits.empty()) for(unsigned i=0;i<n*n;++i) if(mask[i]) {edits.push_back(i);break;}
            const auto payload_before=shard->payload_digest();
            os::StructuralEditTiming timing;
            start=Clock::now();outcome=registry.erase_structural_batch(handle,edits,1,&timing);const auto edit_ns=ns(start);
            if(outcome==os::Outcome::Accepted) for(auto at:edits) mask[at]=0;
            else if(payload_before!=shard->payload_digest()) throw std::runtime_error("refusal mutated payload");
            tiled=tiled_cover(mask,n,16);
            correct=exact_cover(mask,n,shard->geometry().shapes) && exact_cover(mask,n,tiled);
            if(!correct) throw std::runtime_error("edited cover mismatch");
            row(fixture,n,cap,repeat,"localized_4x4_erase",outcome,edit_ns,*shard,
                common(original,keys(shard->geometry().shapes)),original.size(),tiled.size(),
                common(original_tiled,keys(tiled)),correct,timing.mutation_ns,timing.geometry_ns);
        }
    }
    return 0;
} catch(const std::exception& error) {std::cerr<<"apparatus failure: "<<error.what()<<'\n';return 2;}
