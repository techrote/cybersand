#include "carrier_destination.hpp"
#include <iostream>
using namespace m5_debris;
using namespace m5_debris::world_v2;
using cybersand::Material;
namespace os=cybersand::object_shard;
static void check(bool x,const char* what){if(!x)throw std::runtime_error(what);}
static Capture fixture(std::uint64_t world){
    Capture c;c.source.owner={{17,1,4},Representation::Rigid,world};c.component_identity=1;
    c.source.frontier.body_generation=4;c.source.material_revision=9;
    c.completed_parent.world_com_x=8.5;c.completed_parent.world_com_y=8.5;
    c.completed_parent.vy=120;c.completed_parent.omega=1.5;
    Atom a;a.source_index=5;a.source_x=8;a.source_y=8;a.destination_x=8;a.destination_y=8;
    a.payload={Material::RedBrick,0,0,200};a.schedule={0,1,1};a.role=os::Role::Structural;
    c.atoms.push_back(a);return c;
}
// The source fixture owns these atoms until debit, not the destination.
// The bool attestation is deliberately NOT a Registry production capability.
struct ReferenceSource {
    std::vector<Atom> inventory;
    DebitWitness debit(const Capture& c,const Reservation& r){
        check(inventory.size()==c.atoms.size()&&atom_digest(inventory)==atom_digest(c.atoms),"reference source exact inventory");
        DebitWitness witness;auto& x=witness.receipt;
        x.transaction=r.transaction;x.reservation_generation=r.reservation_generation;
        x.owner=c.source.owner;x.kind=ReceiptKind::SourceGeometryInstalled;
        x.frontier=c.source.frontier;x.material_revision=c.source.material_revision+1;
        x.committed_cells=static_cast<std::uint32_t>(inventory.size());
        witness.exact_atoms_digest=atom_digest(inventory);
        inventory.clear();witness.exact_debit_confirmed=true;return witness;
    }
};
int main(){
    try{
        cybersand::World w;w.reserve_region({0,0,64,64});
        for(int x=0;x<64;++x)w.set(x,30,Material::Wall);
        const auto world=w.material_audition_world_id();
        auto c=fixture(world);
        ReferenceSource source{c.atoms};
        CarrierDestination dest({{17,2,1},Representation::Debris,world},1,64,64);
        auto blocked=[](Pos){return true;};auto free=[](Pos){return false;};
        check(!dest.reserve(c,1,w.hard_surface_revision(),blocked)&&source.inventory.size()==1,"refusal no debit");
        auto too_many=c;too_many.atoms.push_back(too_many.atoms.front());
        check(!dest.reserve(too_many,1,w.hard_surface_revision(),free),"capacity");
        auto r=dest.reserve(c,1,w.hard_surface_revision(),free);check(bool(r)&&dest.inventory()==0,"reservation no credit");
        check(!dest.install_after_debit(*r,DebitWitness{}),"no proof no credit");
        check(dest.cancel(*r)&&!dest.cancel(*r),"cancel exactly once");
        check(!dest.reserve(c,1,w.hard_surface_revision(),free),"transaction ABA");
        r=dest.reserve(c,2,w.hard_surface_revision(),free);check(bool(r),"fresh reservation");
        auto receipt=source.debit(c,*r);
        check(bool(dest.install_after_debit(*r,receipt))&&source.inventory.empty()&&dest.inventory()==1,"exact committed custody");
        check(!dest.cancel(*r)&&!dest.install_after_debit(*r,receipt),"postcommit cancellation/duplicate refusal");
        check(!dest.advance_against_world(w),"no manufactured interval");
        for(int i=0;i<30;++i){
            (void)w.tick();check(dest.advance_against_world(w),"actual World read-only carrier interval");
            check(!dest.advance_against_world(w),"duplicate interval refusal");
        }
        check(dest.completed_motion().size()==1&&dest.completed_motion()[0].motion.parked,"actual terrain collision");
        check(!dest.prepare_deposition(blocked)&&dest.inventory()==1,"occupied deposition retained");
        auto atoms=dest.prepare_deposition(free);
        check(bool(atoms)&&atoms->size()==1&&atoms->front().payload==c.atoms.front().payload,"exact prepared deposition");
        check(dest.reject_deposition_without_credit(*r)&&dest.inventory()==1,"explicit pre-credit refusal");
        atoms=dest.prepare_deposition(free);check(bool(atoms),"deposition retry");
        // Reference destination credit is independent from actual World.
        // No World paint/erase or claim that real native credit exists.
        std::vector<Atom> credited=*atoms;
        Receipt credit;credit.transaction=r->transaction;credit.reservation_generation=r->reservation_generation;
        credit.owner={{17,3,1},Representation::Lattice,world};credit.kind=ReceiptKind::DestinationInstalled;
        credit.frontier.completed_tick=w.completed_tick_index();credit.committed_cells=1;
        credit.payload_digest=atom_digest(credited);
        check(dest.acknowledge_credit(*r,credit)&&dest.inventory()==0&&credited.size()==1,"acknowledged retirement");
        check(!dest.acknowledge_credit(*r,credit),"duplicate retirement");
        check(w.stored_material(credited.front().destination_x,credited.front().destination_y)==Material::Empty,
              "reference credit must not paint native World");
        auto c2=c;c2.source.frontier.completed_tick=w.completed_tick_index();
        c2.completed_parent.completed_tick=w.completed_tick_index();c2.proposed_child.completed_tick=w.completed_tick_index();
        ReferenceSource source2{c2.atoms};
        auto r2=dest.reserve(c2,3,w.hard_surface_revision(),free);check(bool(r2),"fresh batch");
        auto proof=source2.debit(c2,*r2);proof.exact_atoms_digest^=1;
        check(!dest.install_after_debit(*r2,proof)&&dest.stage()==Stage::Quarantined&&!dest.cancel(*r2),"postdebit quarantine");
        std::cout<<"{\"case\":\"carrier-reference-contract\",\"scope\":\"reference\",\"status\":\"PASS\",\"actual_world_read_only_intervals\":30,\"actual_native_credit\":false}\n";
    }catch(const std::exception& e){std::cerr<<e.what()<<'\n';return 1;}
}
