#include "micro_destination.hpp"
#include <cassert>
#include <iostream>
using namespace cybersand;
using namespace cybersand::object_shard;
using namespace cybersand::object_shard::m5;
// Diagnostic empty-space driver; NOT a World or authoritative transition source.
struct FixtureDriver final:MicroDriver {
    std::optional<Capture> installed;std::optional<Reservation> reservation;PhysicalState state;
    std::optional<InstallObservation> install_exact(const Capture& c,const Reservation& r)override{
        if(installed)return {};
        installed=c;reservation=r;state=c.proposed_child;Receipt out;
        out.transaction=r.transaction;out.reservation_generation=r.reservation_generation;out.owner=r.destination;
        out.kind=ReceiptKind::DestinationInstalled;out.frontier=c.source.frontier;out.frontier.body_generation=r.destination.handle.generation;
        out.material_revision=r.material_revision;out.geometry_revision=r.geometry_revision;out.committed_cells=static_cast<std::uint32_t>(installed->atoms.size());return InstallObservation{out,state,installed->atoms};
    }
    std::optional<PhysicalState> advance(const OwnerKey& owner,const Frontier& f,double dt)override{
        if(!installed||reservation->destination!=owner)return {};
        state.world_com_x+=state.vx*dt;state.world_com_y+=state.vy*dt;state.angle+=state.omega*dt;
        state.storage_origin_x=state.world_com_x-std::cos(state.angle)*state.properties.com_x+std::sin(state.angle)*state.properties.com_y;
        state.storage_origin_y=state.world_com_y-std::sin(state.angle)*state.properties.com_x-std::cos(state.angle)*state.properties.com_y;
        state.completed_tick=f.completed_tick;return state;
    }
    bool retire_after_credit(const OwnerKey& owner)override{if(!installed||reservation->destination!=owner)return false;installed.reset();reservation.reset();return true;}
};
int main(){
    FixtureDriver driver;MicroDestination d(driver,8,1);Capture c;
    c.source.owner={{1,1,1},Representation::Rigid,1};c.source.frontier={10,20,1,4,4};
    c.completed_parent={0,0,0,0.5,0.5,3,4,2,{2,0.5,0.5,1},10,false,false};
    c.proposed_child={1,0,0,2,0.5,3,7,2,{2,1,0.5,5./6},10,false,false};
    for(int i=0;i<2;i++){Atom a;a.source_index=i;a.source_x=i;a.destination_x=i;a.payload={static_cast<Material>(7),71,3,234};a.schedule={2,11,1};a.role=Role::Structural;c.atoms.push_back(a);}
    Reservation r;r.transaction=1;r.reservation_generation=1;r.capability_version=1;r.destination={{2,1,1},Representation::Microfragment,1};
    r.material_revision=1;r.geometry_revision=1;r.reserved_cells=2;r.reserved_storage_area=2;r.reserved_shapes=2;
    auto yes=[](const Capture&,const Reservation&){return true;};auto no=[](const Capture&,const Reservation&){return false;};
    auto accepted=[](const Receipt&){return true;};auto refused=[](const Receipt&){return false;};
    auto step_ok=[](const CompletedMicro& c,const Frontier& next,double duration){return c.frontier.completed_tick+1==next.completed_tick&&close_value(duration,1./60);};
    auto step_no=[](const CompletedMicro&,const Frontier&,double){return false;};
    auto credit_ok=[](const CompletedMicro& c,const Receipt& receipt){return c.frontier.completed_tick==receipt.frontier.completed_tick;};
    auto credit_no=[](const CompletedMicro&,const Receipt&){return false;};
    Capture bad=c;bad.atoms[1].destination_x=0;assert(!d.reserve(bad,r,yes));
    bad=c;bad.proposed_child.vy=4;assert(!d.reserve(bad,r,yes));
    assert(!d.reserve(c,r,no));assert(d.reserve(c,r,yes));assert(d.reserved_cells()==2&&!d.observe(1));
    assert(!d.reserve(c,r,yes));assert(!d.install(1,1));assert(!d.accept_source_commit(1,2,yes));assert(!d.accept_source_commit(1,1,no));
    assert(d.accept_source_commit(1,1,yes));assert(!d.cancel(1,1));assert(d.install(1,1));assert(!d.install(1,1));assert(!d.observe(1));
    assert(!d.acknowledge_installed(1,1,refused));assert(d.acknowledge_installed(1,1,accepted));auto before=d.observe(1);assert(before&&before->atoms.size()==2);
    assert(before->atoms[0].payload==c.atoms[0].payload&&before->atoms[1].schedule.next_due_tick==11);
    Frontier f=before->frontier,to=f;to.completed_tick++;to.pose_serial+=4;OwnerKey stale=r.destination;stale.handle.generation++;
    assert(!d.advance(1,stale,f,to,1./60,step_ok));assert(!d.advance(1,r.destination,f,to,1./60,step_no));assert(d.advance(1,r.destination,f,to,1./60,step_ok));
    auto after=d.observe(1);assert(after&&close_value(after->state.world_com_x,2+3./60)&&close_value(after->state.world_com_y,.5+7./60));
    assert(before->state.completed_tick==10&&after->state.completed_tick==11);assert(!d.advance(1,r.destination,f,to,1./60,step_ok));
    assert(d.prepare_retirement(1,r.destination,to));assert(!d.observe(1));
    Receipt credit;credit.transaction=10;credit.reservation_generation=1;credit.owner={{3,1,1},Representation::Debris,1};credit.kind=ReceiptKind::DestinationInstalled;credit.frontier=to;credit.committed_cells=2;
    Receipt stale_credit=credit;stale_credit.frontier.completed_tick--;
    assert(!d.acknowledge_release(1,r.destination,to,stale_credit,credit_ok));
    assert(!d.acknowledge_release(1,r.destination,to,credit,credit_no));
    assert(d.acknowledge_release(1,r.destination,to,credit,credit_ok));assert(!driver.installed&&d.reserved_cells()==0);
    r.transaction=2;assert(!d.reserve(c,r,yes));r.destination.handle.generation=2;assert(d.reserve(c,r,yes));assert(d.cancel(2,1));
    assert(!d.reserve(c,r,yes));assert(d.reserved_cells()==0);
    std::cout<<"M5-supp-destination-fixture: PASS; local driver/callback contract only, native authority NOT_RUN\n";
}
