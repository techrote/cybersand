#include "native_probe_common.hpp"

void rr002_phase(unsigned phase,std::uint64_t duration) noexcept {
    if(phase<phase_ns.size()){phase_ns[phase]+=duration;++phase_calls[phase];}
}

int main(int argc,char** argv) {
 try {
    require(argc==7,"usage: native_geometry_probe fixture max_shapes max_area max_shards repetitions mode");
    const auto f=read_fixture(argv[1]);
    Limits limits;limits.max_shapes=std::stoul(argv[2]);limits.max_area=std::stoul(argv[3]);
    limits.max_shards=std::stoul(argv[4]);limits.max_total_area=65536;
    const unsigned repetitions=std::stoul(argv[5]);
    require(repetitions>=1&&repetitions<=101,"repetition bound");
    std::cout<<std::setprecision(17);
    for(unsigned repeat=0;repeat<repetitions;++repeat) {
        Registry registry(limits);
        auto begin=Clock::now();const auto handle=populate(registry,f);const auto preparation_ns=elapsed(begin);
        auto* shard=registry.find(handle);
        reset_phases();begin=Clock::now();const auto ready=registry.finish_preparation(handle);const auto initial_ns=elapsed(begin);
        const auto initial_phases=phase_ns;
        std::cout<<"{\"repeat\":"<<repeat<<",\"initial_outcome\":\""<<outcome_name(ready)<<"\",\"preparation_ns\":"<<preparation_ns
          <<",\"initial_geometry_ns\":"<<initial_ns<<",\"initial_phase_ns\":";print_phases(initial_phases);
        if(ready!=Outcome::Accepted) {
            require(ready==Outcome::Capacity,"expected bounded geometry refusal");
            require(!shard->owns_inventory(),"refused preparation owns no material");
            std::cout<<",\"ok\":true}\n";continue;
        }
        check_geometry(*shard,f.mask);const auto before=shard->geometry();
        activate(registry,handle);
        const auto memory=registry.memory_usage(),body_memory=shard->memory_usage();
        const auto clean_revision=shard->geometry().revision;
        begin=Clock::now();for(unsigned i=0;i<256;++i)accepted(registry.rebuild_geometry(handle,8),"clean no-op");
        const auto clean_ns=elapsed(begin);
        require(shard->geometry().revision==clean_revision,"clean calls preserve revision");
        auto first=std::find(f.mask.begin(),f.mask.end(),1)-f.mask.begin();
        accepted(shard->set_cell(first,{Material::RedBrick,0,0,201},Role::Structural,8),"same role material change");
        accepted(registry.rebuild_geometry(handle,8),"semantic-only rebuild");
        require(shard->geometry().revision==clean_revision,"same rigid role preserves geometry revision");
        const auto old_payload=shard->payload_digest();
        StructuralEditTiming timing;reset_phases();begin=Clock::now();
        const auto edited=registry.erase_structural_batch(handle,f.erases,9,&timing);
        const auto batch_ns=elapsed(begin);const auto batch_phases=phase_ns;
        auto expected=f.mask;
        if(edited==Outcome::Accepted) {
            for(auto at:f.erases)expected[at]=0;
            check_geometry(*shard,expected);acknowledge(*shard);
        } else {
            require(edited==Outcome::Capacity,"bounded edit refusal");
            require(shard->payload_digest()==old_payload&&shard->geometry().revision==clean_revision,"refusal atomicity");
            check_geometry(*shard,f.mask);
        }
        std::size_t retained=0;for(const auto& a:before.shapes)for(const auto& b:shard->geometry().shapes)if(a==b){++retained;break;}
        Registry sequential(limits);const auto sh=populate(sequential,f);activate(sequential,sh);
        auto* ss=sequential.find(sh);unsigned completed=0;Outcome sequential_outcome=Outcome::Accepted;
        auto sequential_expected=f.mask;
        begin=Clock::now();
        for(auto at:f.erases) {
            const auto revision=ss->geometry().revision,material_revision=ss->material_revision();
            sequential_outcome=sequential.erase_structural(sh,at,10+completed);
            if(sequential_outcome!=Outcome::Accepted) {
                require(sequential_outcome==Outcome::Capacity&&ss->geometry().revision==revision&&ss->material_revision()==material_revision,
                    "sequential capacity refusal preserves this transaction");
                break;
            }
            sequential_expected[at]=0;
            acknowledge(*ss);++completed;
        }
        const auto sequential_ns=elapsed(begin);
        check_geometry(*ss,sequential_expected);
        std::cout<<",\"clean256_ns\":"<<clean_ns<<",\"semantic_geometry_stable\":true,\"batch_outcome\":\""<<outcome_name(edited)
          <<"\",\"batch_ns\":"<<batch_ns<<",\"source_mutation_ns\":"<<timing.mutation_ns<<",\"source_geometry_ns\":"<<timing.geometry_ns
          <<",\"batch_phase_ns\":";print_phases(batch_phases);
        std::cout<<",\"sequential_ns\":"<<sequential_ns<<",\"sequential_completed\":"<<completed<<",\"sequential_outcome\":\""
          <<outcome_name(sequential_outcome)<<"\",\"sequential_equivalent_work\":"<<(edited==Outcome::Accepted&&completed==f.erases.size()?"true":"false")
          <<",\"retained_rectangles\":"<<retained<<",\"registry_retained_bytes\":"<<memory.retained_bytes
          <<",\"shard_retained_bytes\":"<<body_memory.retained_bytes<<",\"before\":";print_geometry(before);
        std::cout<<",\"after\":";print_geometry(shard->geometry());std::cout<<",\"ok\":true}\n";
    }
    return 0;
 } catch(const std::exception& error) {std::cerr<<error.what()<<'\n';return 1;}
}
