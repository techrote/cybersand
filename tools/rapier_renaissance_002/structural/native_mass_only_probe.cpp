#include "native_probe_common.hpp"
void rr002_phase(unsigned phase,std::uint64_t duration) noexcept {
    if(phase<phase_ns.size()){phase_ns[phase]+=duration;++phase_calls[phase];}
}
int main() {
 try {
    Limits limits;limits.max_area=16384;limits.max_total_area=65536;limits.max_shards=16;limits.max_shapes=512;
    Registry registry(limits);Fixture f;f.width=64;f.height=32;f.mask.resize(2048);
    for(unsigned y=0;y<32;++y)for(unsigned x=0;x<64;++x)
        f.mask[y*64+x]=!(y%2&&x%2&&x>=1&&x<60);
    const auto handle=populate(registry,f);activate(registry,handle);auto* shard=registry.find(handle);
    std::vector<std::pair<unsigned,unsigned>> cargo;
    for(unsigned x=1;x<60;x+=2)cargo.emplace_back(x,1);
    cargo.emplace_back(1,3);cargo.emplace_back(3,3);
    for(const auto& [x,y]:cargo)accepted(shard->set_cell(y*64+x,{Material::Sand,0,0,200},Role::Cargo,7),"initial Cargo in structural holes");
    accepted(registry.rebuild_geometry(handle,7),"active local Cargo publication");acknowledge(*shard);check_geometry(*shard,f.mask);
    const Geometry before=shard->geometry();
    require(before.shapes.size()==512&&shard->counts().structural==1568&&shard->counts().cargo==32,"known structure/Cargo counts");
    for(const auto& [x,y]:cargo)accepted(shard->set_cell(y*64+x,{Material::Empty,0,0,200},Role::Empty,8),"remove prescribed initial Cargo");
    for(const auto& [x,y]:cargo)accepted(shard->set_cell((32-y)*64+x,{Material::Sand,0,0,200},Role::Cargo,8),"place prescribed final Cargo");
    accepted(registry.rebuild_geometry(handle,8),"mass-only publication");check_geometry(*shard,f.mask);
    const auto& after=shard->geometry();
    require(before.mask_digest==after.mask_digest&&before.shapes.size()==after.shapes.size(),"identical structural collision union");
    require(before.shape_digest!=after.shape_digest,"shape-publication digest also binds changed Cargo mass distribution");
    require(before.mass.mass==1600&&after.mass.mass==1600&&after.mass.com_y>before.mass.com_y,"constant mass and changed COM");
    require(after.revision>before.revision,"mass-only geometry publication advances revision");
    std::cout<<std::setprecision(17)<<"{\"schema\":\"cybersand.rr002.structural.native-cargo-moments.v1\",\"ok\":true,\"before\":";
    print_geometry(before);std::cout<<",\"after\":";print_geometry(after);
    std::cout<<",\"counts\":{\"structural\":1568,\"cargo\":32},\"authority\":\"actual frozen Registry; independently constructed admitted states, not live World transport\"}\n";
    return 0;
 }catch(const std::exception& error){std::cerr<<error.what()<<'\n';return 1;}
}
