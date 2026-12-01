// Research-only native value bridge; live Rapier/scene ownership stays main-thread.
#include "cybersand/airframe_lab.hpp"
#include "cybersand/airframe_aerodynamics.hpp"
#include "cybersand/airframe_breakup.hpp"
#include "cybersand/airframe_scenarios.hpp"
#include "cybersand/airframe_fragment_damage.hpp"
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/godot.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/rect2i.hpp>
#include <godot_cpp/variant/vector2.hpp>
#include <cmath>
#include <optional>
using namespace godot;
namespace af = cybersand::airframe_lab;
namespace {
Vector2 vec(af::Point p) { return {real_t(p.x),real_t(p.y)}; }
Dictionary properties(const af::MassProperties& p) {
    Dictionary d; d["cells"]=int64_t(p.cells); d["mass"]=p.mass;
    d["center_of_mass"]=vec(p.center_of_mass); d["inertia"]=p.inertia; return d;
}
Array rectangles(const std::vector<af::Rect>& source) {
    Array out; for(const auto& r:source) out.push_back(Rect2i(r.x,r.y,r.width,r.height)); return out;
}
Dictionary receipt(const af::Result& r) {
    Dictionary d; d["accepted"]=r.accepted; d["reason"]=String(r.reason.c_str());
    d["changed_cells"]=int64_t(r.changed_cells); d["revision"]=int64_t(r.revision);
    Array ids; for(auto id:r.created_fragments) ids.push_back(int64_t(id));
    d["created_fragments"]=ids; return d;
}
Dictionary refused(const char* reason) { Dictionary d; d["accepted"]=false; d["reason"]=String(reason); return d; }
bool integer(const Variant& v,uint64_t high,uint64_t& out) {
    if(v.get_type()!=Variant::INT && v.get_type()!=Variant::FLOAT) return false;
    const double n=v;
    if(!std::isfinite(n)||n<0||n>double(high)||std::floor(n)!=n) return false;
    out=uint64_t(n); return true;
}
bool number(const Variant& v,double& out) {
    if(v.get_type()!=Variant::INT && v.get_type()!=Variant::FLOAT) return false;
    out=double(v); return std::isfinite(out);
}
}
class CyberAirframeLab : public RefCounted {
    GDCLASS(CyberAirframeLab,RefCounted)
    af::Model model_;
    af::Aerodynamics aerodynamics_;
    std::optional<af::BreakupPlan> pending_;
    uint64_t generation_=0;
    int fixture_=0;
protected:
    static void _bind_methods();
public:
    Dictionary configure(int64_t fixture);
    Dictionary snapshot() const;
    Dictionary damage_rect(Rect2i rect);
    Dictionary damage_disc(Vector2 point,double radius);
    Dictionary damage_cell(int64_t index,int64_t amount);
    Dictionary damage_scenario(String scenario);
    Dictionary apply_load(String name,double load);
    Dictionary aerodynamic_state();
    Dictionary forces(double q,double control);
    Dictionary save_state() const;
    Dictionary restore_state(Dictionary data);
    Dictionary prepare_breakup(bool catastrophic);
    Dictionary commit_breakup(int64_t generation,int64_t bodies,int64_t colliders,int64_t debris,bool ready);
    Dictionary demote_fragment(int64_t id);
    Dictionary acknowledge_debris(Array serials);
    Dictionary repair_fragments();
    Dictionary impact(Vector2 point,double impulse,double radius,int64_t fragment,bool water);
    Dictionary assess_demotion(int64_t id,double speed,double spin,int64_t quiet,bool supported) const;
};
void CyberAirframeLab::_bind_methods() {
    ClassDB::bind_method(D_METHOD("configure","fixture"),&CyberAirframeLab::configure);
    ClassDB::bind_method(D_METHOD("snapshot"),&CyberAirframeLab::snapshot);
    ClassDB::bind_method(D_METHOD("damage_rect","rect"),&CyberAirframeLab::damage_rect);
    ClassDB::bind_method(D_METHOD("damage_disc","point","radius"),&CyberAirframeLab::damage_disc);
    ClassDB::bind_method(D_METHOD("damage_cell","index","amount"),&CyberAirframeLab::damage_cell);
    ClassDB::bind_method(D_METHOD("damage_scenario","scenario"),&CyberAirframeLab::damage_scenario);
    ClassDB::bind_method(D_METHOD("apply_load","region","load"),&CyberAirframeLab::apply_load);
    ClassDB::bind_method(D_METHOD("aerodynamic_state"),&CyberAirframeLab::aerodynamic_state);
    ClassDB::bind_method(D_METHOD("forces","dynamic_pressure","control"),&CyberAirframeLab::forces);
    ClassDB::bind_method(D_METHOD("save_state"),&CyberAirframeLab::save_state);
    ClassDB::bind_method(D_METHOD("restore_state","state"),&CyberAirframeLab::restore_state);
    ClassDB::bind_method(D_METHOD("prepare_breakup","catastrophic"),&CyberAirframeLab::prepare_breakup);
    ClassDB::bind_method(D_METHOD("commit_breakup","generation","bodies","colliders","debris","ready"),&CyberAirframeLab::commit_breakup);
    ClassDB::bind_method(D_METHOD("demote_fragment","id"),&CyberAirframeLab::demote_fragment);
    ClassDB::bind_method(D_METHOD("acknowledge_debris","serials"),&CyberAirframeLab::acknowledge_debris);
    ClassDB::bind_method(D_METHOD("repair_fragments"),&CyberAirframeLab::repair_fragments);
    ClassDB::bind_method(D_METHOD("impact","point","impulse","radius","fragment","water"),&CyberAirframeLab::impact);
    ClassDB::bind_method(D_METHOD("assess_demotion","id","speed","spin","quiet","supported"),&CyberAirframeLab::assess_demotion);
}
Dictionary CyberAirframeLab::configure(int64_t fixture) {
    if(fixture<0||fixture>3||generation_>=af::kMaximumSerial) return refused("fixture_or_generation");
    auto r=model_.restore(af::make_fixture(static_cast<af::Fixture>(fixture)));
    if(r.accepted){fixture_=int(fixture);++generation_;pending_.reset();}
    return receipt(r);
}
Dictionary CyberAirframeLab::damage_rect(Rect2i r) {
    pending_.reset(); return receipt(model_.remove_rect({r.position.x,r.position.y,r.size.x,r.size.y}));
}
Dictionary CyberAirframeLab::damage_disc(Vector2 p,double radius) {
    pending_.reset(); return receipt(model_.remove_disc({p.x,p.y},radius));
}
Dictionary CyberAirframeLab::damage_cell(int64_t index,int64_t amount) {
    if(index<0||index>=int64_t(model_.state().cells.size())||amount<0||amount>65535) return refused("invalid_damage");
    const af::Damage d{uint16_t(index),uint16_t(amount)};pending_.reset();return receipt(model_.damage(std::span(&d,1)));
}
Dictionary CyberAirframeLab::damage_scenario(String scenario) {
    pending_.reset(); const auto name=scenario.utf8(); return receipt(af::apply_scenario(model_,name.get_data()));
}
Dictionary CyberAirframeLab::apply_load(String name,double load) {
    auto id=name.utf8();
    for(size_t i=0;i<model_.state().regions.size();++i) if(model_.state().regions[i].id==id.get_data()){
        const auto r=model_.apply_load(i,load); Dictionary d=receipt(r.mutation);
        d["critical_cell"]=int(r.critical_cell);d["load"]=r.load;d["capacity"]=r.capacity;
        d["utilization"]=r.utilization;d["path_cells"]=int64_t(r.path_cells);pending_.reset();return d;
    }
    return refused("unknown_region");
}
Dictionary CyberAirframeLab::demote_fragment(int64_t id) {
    if(id<1) return refused("invalid_fragment");pending_.reset();
    return receipt(model_.demote_fragment(model_.snapshot().revision,uint64_t(id)));
}
Dictionary CyberAirframeLab::acknowledge_debris(Array serials) {
    if(serials.size()>int64_t(af::kMaximumCells)) return refused("parcel_capacity");
    std::vector<uint64_t> ids;ids.reserve(size_t(serials.size()));
    for(int64_t i=0;i<serials.size();++i){uint64_t id;if(!integer(serials[i],af::kMaximumSerial,id)) return refused("invalid_serial");ids.push_back(id);}
    pending_.reset();return receipt(model_.acknowledge_debris(model_.snapshot().revision,ids));
}
#include "airframe_lab_snapshot_bridge.inc"
#include "airframe_lab_aero_bridge.inc"
#include "airframe_lab_breakup_bridge.inc"
void initialize_airframe_lab(ModuleInitializationLevel level) {
    if(level==MODULE_INITIALIZATION_LEVEL_SCENE) ClassDB::register_class<CyberAirframeLab>();
}
void uninitialize_airframe_lab(ModuleInitializationLevel) {}
extern "C" GDExtensionBool GDE_EXPORT airframe_lab_library_init(GDExtensionInterfaceGetProcAddress get_proc,
        GDExtensionClassLibraryPtr library,GDExtensionInitialization* initialization) {
    GDExtensionBinding::InitObject init(get_proc,library,initialization);
    init.register_initializer(initialize_airframe_lab);init.register_terminator(uninitialize_airframe_lab);
    init.set_minimum_library_initialization_level(MODULE_INITIALIZATION_LEVEL_SCENE);return init.init();
}
