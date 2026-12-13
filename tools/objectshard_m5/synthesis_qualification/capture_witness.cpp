// Actual shared Registry capture; legacy activation receipts are synthetic.
// This value witness is not evidence of a World debit or physical installation.
#include "cybersand/object_shard.hpp"
#include <array>
#include <cstdlib>
#include <iomanip>
#include <iostream>
using namespace cybersand;
using namespace cybersand::object_shard;

void require(bool valid) {
    if (!valid) { std::cerr << "capture witness failed\n"; std::exit(1); }
}
void activate(Registry& registry,Handle handle) {
    require(registry.finish_preparation(handle)==Outcome::Accepted);
    require(registry.reserve_physics(handle)==Outcome::Accepted);
    require(registry.commit(handle)==Outcome::Accepted);
    require(registry.advance(handle,Phase::CommittedInactive,Phase::TerrainInstalled)==Outcome::Accepted);
    require(registry.advance(handle,Phase::TerrainInstalled,Phase::MaskApplied)==Outcome::Accepted);
    require(registry.advance(handle,Phase::MaskApplied,Phase::ReadyToActivate)==Outcome::Accepted);
    auto* shard=registry.find(handle);
    const auto& geometry=shard->geometry();
    require(shard->acknowledge_geometry(geometry.revision,geometry.mask_digest,geometry.shape_digest)==Outcome::Accepted);
    require(registry.advance(handle,Phase::ReadyToActivate,Phase::Active)==Outcome::Accepted);
}
void bounds(const Bounds& value) {
    std::cout << '[' << value.x << ',' << value.y << ',' << value.width << ',' << value.height << ']';
}
int main() {
    Registry registry;
    Handle parent;
    require(registry.prepare({20,30,8,3},1,parent)==Outcome::Accepted);
    auto* source=registry.find(parent);
    require(source!=nullptr);
    for (std::uint32_t i=0;i<8;++i)
        require(source->set_cell(i,{Material::Wood,static_cast<std::uint16_t>(i),0,
            static_cast<std::int16_t>(i==7?-200:200)},Role::Structural,1)==Outcome::Accepted);
    activate(registry,parent);
    const std::array<std::uint32_t,3> cut{3,4,5};
    require(registry.erase_structural_batch(parent,cut,2)==Outcome::Accepted);
    require(source->set_cell(14,{Material::Sand,0,0,205},Role::Cargo,2)==Outcome::Accepted);
    require(source->set_cell(15,{Material::Fire,0,3,500},Role::Product,2)==Outcome::Accepted);
    require(registry.rebuild_geometry(parent,2)==Outcome::Accepted);
    const auto& geometry=source->geometry();
    require(source->acknowledge_geometry(geometry.revision,geometry.mask_digest,geometry.shape_digest)==Outcome::Accepted);
    FragmentCapture capture;
    require(registry.capture_fragment(parent,2,capture)==Outcome::Accepted);
    std::cout << std::setprecision(17)
        << "{\"schema\":\"cybersand.m5.capture-value-witness.v1\","
        << "\"case_id\":\"M5-SYNTH-SUPPLEMENT-CANONICAL-CAPTURE-001\","
        << "\"scope\":\"native_registry_value_only\",\"physical_receipts\":\"SYNTHETIC\","
        << "\"capture\":{\"source_bounds\":";
    bounds(capture.source_bounds);
    std::cout << ",\"bounds\":"; bounds(capture.bounds);
    std::cout << ",\"component_root\":" << capture.component_root
        << ",\"component_digest\":\"" << capture.component_digest
        << "\",\"parent_payload_digest\":\"" << capture.payload_digest
        << "\",\"mass\":[" << capture.mass.mass << ',' << capture.mass.com_x
        << ',' << capture.mass.com_y << ',' << capture.mass.inertia << "],\"atoms\":[";
    bool first=true;
    for (const auto& atom:capture.atoms) {
        if (!first) std::cout << ',';
        first=false;
        std::cout << "{\"source_index\":" << atom.source_index << ",\"local_index\":" << atom.local_index
            << ",\"material\":" << static_cast<int>(atom.payload.material)
            << ",\"state_a\":" << atom.payload.state_a << ",\"state_b\":" << static_cast<int>(atom.payload.state_b)
            << ",\"temperature\":" << atom.payload.temperature << ",\"role\":" << static_cast<int>(atom.role)
            << ",\"incarnation\":" << atom.schedule.incarnation << ",\"birth_tick\":" << atom.schedule.birth_tick
            << ",\"next_due_tick\":" << atom.schedule.next_due_tick << '}';
    }
    std::cout << "]}}\n";
}
