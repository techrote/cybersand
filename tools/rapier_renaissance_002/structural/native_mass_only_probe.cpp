#include "native_probe_common.hpp"
void rr002_phase(unsigned phase,std::uint64_t duration) noexcept {
    if(phase<phase_ns.size()){phase_ns[phase]+=duration;++phase_calls[phase];}
}
int main(int argc,char** argv) {
 try {
    const bool frame=argc==2&&std::string(argv[1])=="--frame";
    require(argc==1||frame,"only the registered --frame alternative is accepted");
    Limits limits;limits.max_area=16384;limits.max_total_area=65536;limits.max_shards=16;limits.max_shapes=512;
    Registry registry(limits);Fixture f;f.width=frame?32:64;f.height=frame?16:32;f.mask.resize(f.width*f.height);
    for(unsigned y=0;y<f.height;++y)for(unsigned x=0;x<f.width;++x)
        f.mask[y*f.width+x]=frame?(x==0||x==31||y==0||y==15):!(y%2&&x%2&&x>=1&&x<60);
    const auto handle=populate(registry,f);activate(registry,handle);auto* shard=registry.find(handle);
    std::vector<std::pair<unsigned,unsigned>> cargo;
    if(frame){cargo.emplace_back(15,1);cargo.emplace_back(16,1);}
    else{for(unsigned x=1;x<60;x+=2)cargo.emplace_back(x,1);cargo.emplace_back(1,3);cargo.emplace_back(3,3);}
    for(const auto& [x,y]:cargo)accepted(shard->set_cell(y*f.width+x,{Material::Sand,0,0,200},Role::Cargo,7),"initial Cargo in structural holes");
    accepted(registry.rebuild_geometry(handle,7),"active local Cargo publication");acknowledge(*shard);check_geometry(*shard,f.mask);
    const Geometry before=shard->geometry();
    const unsigned structural=frame?92:1568,shape_count=frame?4:512,total_mass=structural+cargo.size();
    require(before.shapes.size()==shape_count&&shard->counts().structural==structural&&shard->counts().cargo==cargo.size(),"known structure/Cargo counts");
    for(const auto& [x,y]:cargo)accepted(shard->set_cell(y*f.width+x,{Material::Empty,0,0,200},Role::Empty,8),"remove prescribed initial Cargo");
    for(const auto& [x,y]:cargo)accepted(shard->set_cell((f.height-(frame?1:0)-y)*f.width+x,{Material::Sand,0,0,200},Role::Cargo,8),"place prescribed final Cargo");
    accepted(registry.rebuild_geometry(handle,8),"mass-only publication");check_geometry(*shard,f.mask);
    const auto& after=shard->geometry();
    require(before.mask_digest==after.mask_digest&&before.shapes.size()==after.shapes.size(),"identical structural collision union");
    require(before.shape_digest!=after.shape_digest,"shape-publication digest also binds changed Cargo mass distribution");
    require(before.mass.mass==total_mass&&after.mass.mass==total_mass&&after.mass.com_y>before.mass.com_y,"constant mass and changed COM");
    if(frame)require(std::abs(before.mass.inertia-after.mass.inertia)<1e-8,"mirror Cargo preserves inertia as well as mass and shape");
    require(after.revision>before.revision,"mass-only geometry publication advances revision");
    std::cout<<std::setprecision(17)<<"{\"schema\":\"cybersand.rr002.structural.native-cargo-moments.v1\",\"ok\":true,\"before\":";
    print_geometry(before);std::cout<<",\"after\":";print_geometry(after);
    std::cout<<",\"family\":\""<<(frame?"cargo_frame":"cargo_shift")<<"\",\"counts\":{\"structural\":"<<structural<<",\"cargo\":"<<cargo.size()<<"},\"authority\":\"actual frozen Registry; independently constructed admitted states, not live World transport\"}\n";
    return 0;
 }catch(const std::exception& error){std::cerr<<error.what()<<'\n';return 1;}
}
