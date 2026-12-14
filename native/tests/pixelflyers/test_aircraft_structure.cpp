#include "cybersand/aircraft_structure.hpp"
#include <chrono>
#include <iostream>
#include <limits>
#include <random>
#include <stdexcept>

using namespace cybersand;
using namespace cybersand::aircraft;
namespace {
int checks = 0;
void require(bool value, const char* message) {
    ++checks;
    if (!value) throw std::runtime_error(message);
}
bool close(double a, double b, double epsilon = 1e-9) { return std::abs(a - b) <= epsilon * std::max(1., std::max(std::abs(a), std::abs(b))); }
std::vector<std::uint8_t> blank(int w, int h) { return std::vector<std::uint8_t>(std::size_t(w) * h, 0); }
void fill(std::vector<std::uint8_t>& cells, int width, Rect rect, Material material) {
    for (int y = rect.y; y < rect.y + rect.height; ++y)
        for (int x = rect.x; x < rect.x + rect.width; ++x)
            cells[std::size_t(y) * width + x] = static_cast<std::uint8_t>(material);
}
void check_exact(const Structure& structure) {
    const auto& state = structure.state();
    std::vector<std::uint8_t> coverage(state.cells.size(), 0);
    for (const auto& rect : structure.geometry().rectangles)
        for (int y = rect.y; y < rect.y + rect.height; ++y)
            for (int x = rect.x; x < rect.x + rect.width; ++x) {
                require(x >= 0 && y >= 0 && x < state.width && y < state.height, "collider within native grid");
                require(++coverage[std::size_t(y) * state.width + x] == 1, "colliders never overlap");
            }
    for (std::size_t i = 0; i < coverage.size(); ++i) require(bool(coverage[i]) == bool(state.cells[i]), "collider exactly matches material occupancy");
    require(structure.cell_balance_error() == 0, "material count conserved");
    require(close(structure.mass_balance_error(), 0.), "material mass accounted including native conversion");
}

void mass_and_surface_changes() {
    auto cells = blank(20, 10);
    fill(cells, 20, {2, 4, 16, 2}, Material::AluminiumPanel);
    fill(cells, 20, {6, 2, 9, 2}, Material::Plywood);
    Structure aircraft;
    require(aircraft.configure(20, 10, cells,
        {{"main_wing", RegionKind::Aerodynamic, {6, 2, 9, 2}},
         {"propulsion", RegionKind::Propulsion, {16, 4, 2, 2}}}, 0.00001).accepted, "configure material aircraft");
    check_exact(aircraft);
    const auto before = aircraft.geometry();
    require(before.components.size() == 1, "wing connects to fuselage");
    require(before.regions[0].area_fraction == 1., "initial wing has full authored area");
    require(aircraft.remove_rect({10, 2, 5, 2}).changed_cells == 10, "remove actual wing pixels");
    const auto& after = aircraft.geometry();
    require(after.mass < before.mass, "removed material reduces actual structural mass");
    require(after.center_of_mass.x < before.center_of_mass.x, "off-centre removal moves COM");
    require(!close(after.inertia, before.inertia), "real geometry updates inertia");
    require(close(after.regions[0].area_fraction, 8. / 18.), "aero availability derives exact occupancy");
    require(after.regions[0].center.x < before.regions[0].center.x, "surface force centroid follows remaining cells");
    require(aircraft.state().pending.size() == 10, "removed pixels remain in native transfer outbox");
    check_exact(aircraft);
    const auto revision = aircraft.revision(), rebuilds = aircraft.geometry_rebuilds();
    for (int i = 0; i < 10000; ++i) { (void)aircraft.geometry(); (void)aircraft.state(); }
    require(aircraft.revision() == revision && aircraft.geometry_rebuilds() == rebuilds, "unchanged reads never rebuild geometry");
    require(aircraft.remove_rect({10, 2, 5, 2}).changed_cells == 0 && aircraft.revision() == revision, "no-op removal does not revise");
    State persisted = aircraft.state();
    Structure reopened;
    require(reopened.restore(persisted).accepted, "damaged state and pending outbox reopen");
    require(reopened.state().cells == aircraft.state().cells && close(reopened.geometry().inertia, aircraft.geometry().inertia), "reopen recomputes same geometry/mass");
    require(!reopened.acknowledge(std::vector<std::uint64_t>{1, 1}).accepted, "duplicate transfer acknowledgement refused");
    require(!reopened.acknowledge(std::vector<std::uint64_t>{99}).accepted, "stale transfer acknowledgement refused");
    require(reopened.acknowledge(std::vector<std::uint64_t>{1, 3}).accepted && reopened.state().pending.size() == 8, "only actual acknowledged parcels transfer ownership");
    check_exact(reopened);
    persisted.released_cells = 1;
    require(!reopened.restore(persisted).accepted, "forged material ledger refuses before replacing live owner");
    require(reopened.state().pending.size() == 8, "failed restore leaves live state untouched");
}

void exact_mass_properties() {
    auto cells = blank(8, 6);
    fill(cells, 8, {0, 0, 8, 6}, Material::Wood);
    Structure body;
    require(body.configure(8, 6, cells, {}, .00001).accepted, "uniform slab configured");
    const auto mass = 48. * 720. * .00001;
    require(close(body.geometry().mass, mass), "native material density determines mass");
    require(close(body.geometry().center_of_mass.x, 0.) && close(body.geometry().center_of_mass.y, 0.), "centred slab COM exact");
    require(close(body.geometry().inertia, mass * (64. + 36.) / 12.), "unit-cell integration equals analytic rectangle inertia");
    require(body.geometry().rectangles.size() == 1, "uniform slab merges to one exact collider");
    cells = blank(2, 1); cells[0] = std::uint8_t(Material::Wood); cells[1] = std::uint8_t(Material::Metal);
    require(body.configure(2, 1, cells, {}, .00001).accepted, "mixed density body");
    const auto left = body.cell_mass(Material::Wood), right = body.cell_mass(Material::Metal);
    require(close(body.geometry().center_of_mass.x, (right - left) * .5 / (left + right)), "mixed material COM is density-weighted");
    check_exact(body);
}

void connectivity_and_capacity() {
    auto cells = blank(32, 12);
    fill(cells, 32, {2, 4, 28, 4}, Material::AluminiumPanel);
    Structure body;
    require(body.configure(32, 12, cells, {{"main_wing", RegionKind::Aerodynamic, {2, 4, 28, 4}}}, .00001).accepted, "fragment fixture configured");
    require(body.remove_rect({8, 4, 1, 4}).accepted && body.remove_rect({23, 4, 1, 4}).accepted, "two local cuts");
    require(body.geometry().components.size() == 3, "four-connected material topology finds three components");
    const auto area_fraction = body.geometry().regions[0].area_fraction;
    const auto count = body.geometry().occupied_cells;
    const auto revision = body.revision();
    require(body.extract_fragments(0).empty() && body.revision() == revision, "zero body budget preserves ownership");
    auto one = body.extract_fragments(1, 4);
    require(one.size() == 1 && body.geometry().components.size() == 2, "cap admits one fragment and retains the other");
    require(body.geometry().occupied_cells + one[0].geometry().occupied_cells == count, "fragment creates no duplicated/lost cells");
    require(body.material_at(16, 6) != Material::Empty, "centre component retained on principal body");
    check_exact(body); check_exact(one[0]);
    auto remaining = body.extract_fragments(8, 4);
    require(remaining.size() == 1 && body.geometry().components.size() == 1, "later capacity admits deferred component");
    check_exact(body); check_exact(remaining[0]);
    require(close(body.geometry().regions[0].area_fraction + one[0].geometry().regions[0].area_fraction +
        remaining[0].geometry().regions[0].area_fraction, area_fraction), "fragment ownership never duplicates original aerodynamic area");
    require(body.extract_fragments(8).empty(), "connected body has no hidden fragmentation");
    auto pathological = blank(64, 64);
    for (int y = 0; y < 64; ++y) for (int x = 0; x < 64; ++x)
        if ((x + y) % 2 == 0) pathological[std::size_t(y) * 64 + x] = std::uint8_t(Material::Wood);
    const auto retained = body.state().cells;
    require(!body.configure(64, 64, pathological, {}, .00001).accepted, "pathological geometry explicitly exceeds exact collider budget");
    require(body.state().cells == retained, "capacity refusal preserves existing material state");
    auto edge = blank(32, 32);
    for (int y = 0; y < 16; y += 2)
        for (int x = 0; x < 30; x += 2) fill(edge, 32, {x, y, 1, 1}, Material::Wood);
    for (int x = 0; x < 14; x += 2) fill(edge, 32, {x, 16, 1, 1}, Material::Wood);
    fill(edge, 32, {0, 18, 3, 1}, Material::Wood);
    require(body.configure(32, 32, edge, {}, .00001).accepted && body.geometry().rectangles.size() == 128, "exact collider capacity admitted");
    const auto edge_revision = body.revision();
    require(body.remove_rect({1, 18, 1, 1}).reason == "collider_rectangle_budget", "edit requiring 129th collider refuses atomically");
    require(body.state().cells == edge && body.revision() == edge_revision && body.state().pending.empty(), "refused geometry edit preserves cells, publication revision and ownership");
    check_exact(body);
}

void compartment_and_native_reactions() {
    auto cells = blank(12, 12);
    fill(cells, 12, {2, 2, 8, 8}, Material::GypsumBoard);
    fill(cells, 12, {4, 4, 4, 4}, Material::Empty);
    Structure tank;
    require(tank.configure(12, 12, cells, {{"payload", RegionKind::Compartment, {4, 4, 4, 4}}}, .00001).accepted, "sealed material compartment");
    require(!tank.geometry().regions[0].breached, "sealed interior does not reach exterior");
    require(!tank.react_contact(3, 4, Material::Fire, 0).accepted, "sealed interior face is not external fire contact");
    const auto reference = MaterialRules::pair_reaction(Material::Fire, Material::GypsumBoard, 0);
    require(reference && reference->source_product == Material::Fire && reference->target_product == Material::Dust, "native pair reference matches witness");
    const auto result = tank.react_contact(2, 5, Material::Fire, 0);
    require(result.accepted && result.changed_cells == 1 && result.reaction_rule == reference->rule_index, "actual native pair changes structural material");
    require(tank.material_at(2, 5) == Material::Empty && tank.state().pending.back().material == Material::Dust, "reaction product remains owned pending real World transfer");
    require(!tank.geometry().regions[0].breached, "one surface cell leaves inner containment intact");
    require(tank.react_contact(3, 5, Material::Fire, 0).accepted && tank.geometry().regions[0].breached, "progressive existing material reaction breaches containment");
    check_exact(tank);
    cells.assign(144, 0); fill(cells, 12, {2, 2, 3, 3}, Material::PolymerPanel);
    require(tank.configure(12, 12, cells, {}, .00001).accepted, "source-consuming reaction fixture");
    require(tank.react_contact(2, 2, Material::Fire, 0).reason == "source_product_requires_atomic_world_transfer", "no one-sided source-consuming chemistry");
    check_exact(tank);
}

void cached_contacts_and_preview() {
    auto cells = blank(7, 7);
    fill(cells, 7, {1, 1, 5, 5}, Material::GypsumBoard);
    fill(cells, 7, {2, 2, 3, 3}, Material::Empty);
    Structure owner;
    require(owner.configure(7,7,cells,{{"cargo",RegionKind::Compartment,{2,2,3,3}}},.00001).accepted,
        "cached contact fixture configures");
    require(owner.geometry().contact_probes.size() == 20, "only twenty exterior wall faces produce probes");
    for (const auto& probe : owner.geometry().contact_probes) {
        const auto x = probe.local_point.x + 3.;
        const auto y = probe.local_point.y + 3.;
        require(x == 0 || x == 6 || y == 0 || y == 6, "sealed interior cannot produce environmental probes");
        require(owner.state().cells[probe.cell] == std::uint8_t(Material::GypsumBoard), "probe points to actual native target material");
    }
    const auto before = owner.state();
    const auto rebuilds = owner.geometry_rebuilds();
    const auto preview = owner.preview_contact(1,3,Material::Fire,0);
    require(preview.accepted && preview.changed_cells == 1, "native preview identifies applicable existing reaction");
    require(owner.state().cells == before.cells && owner.state().revision == before.revision &&
        owner.state().pending.empty() && owner.geometry_rebuilds() == rebuilds,
        "preview cannot mutate structure or trigger geometry rebuild");
    require(!owner.preview_contact(1,3,Material::Fire,255).accepted, "native probability roll remains effective");
    require(owner.react_contact(1,3,Material::Fire,0).accepted && owner.geometry().regions[0].breached,
        "actual native reaction opens containment");
    bool interior = false;
    for (const auto& probe : owner.geometry().contact_probes)
        interior = interior || (probe.local_point.x == 0. && probe.local_point.y == -1.);
    require(interior, "revision rebuild exposes newly connected interior contact faces");
    require(owner.geometry_rebuilds() == rebuilds+1, "one material mutation causes one probe/connectivity rebuild");
    check_exact(owner);
}

Structure supported_fixture() {
    auto cells = blank(12, 8); fill(cells, 12, {1, 1, 10, 6}, Material::AluminiumPanel);
    Structure body;
    std::vector<Region> regions{{"main_wing",RegionKind::Aerodynamic,{1,1,4,3}},
        {"tail",RegionKind::Aerodynamic,{1,5,4,2}}, {"engine",RegionKind::Propulsion,{8,2,3,4}}};
    require(body.configure(12,8,cells,regions,.00001).accepted,"support fixture material configures");
    const auto before = body.geometry();
    SupportTopology support;
    support.roles.assign(cells.size(),0); support.bindings.assign(cells.size(),kNoSupportCell);
    for (int y=1; y<7; ++y) for (int x=1; x<11; ++x) {
        const auto index = std::uint16_t(y*12+x);
        support.roles[index] = std::uint8_t(y==4 ? SupportRole::Spar : SupportRole::Skin);
        if (y!=4) support.bindings[index] = std::uint16_t(4*12+x);
    }
    support.roles[4*12+6] = std::uint8_t(SupportRole::Core); support.anchors = {4*12+6};
    for (int x=2; x<6; ++x) {
        support.roles[5*12+x] = std::uint8_t(SupportRole::Linkage);
        support.bindings[5*12+x] = std::uint16_t(x==5 ? 4*12+6 : 5*12+x+1);
    }
    regions[0].root=4*12+3;
    regions[1].root=4*12+2; regions[1].linkage=5*12+2;
    regions[2].root=4*12+9;
    require(body.configure_support(std::move(support),regions).accepted,"authored support topology configures");
    require(body.state().version==2 && body.geometry().support_topology,"version two records support authority");
    require(close(before.mass,body.geometry().mass) && close(before.inertia,body.geometry().inertia) &&
        before.rectangles.size()==body.geometry().rectangles.size(),"support annotations add no matter mass or colliders");
    for (const auto& region:body.geometry().regions)
        require(close(region.supported_fraction,1.) && close(region.control_authority,1.),"intact regions retain reference authority");
    return body;
}

void authored_support_and_functional_loss() {
    auto body=supported_fixture();
    const auto saved=body.state();
    require(body.remove_rect({3,5,1,1}).accepted,"remove one actual linkage cell");
    require(body.geometry().components.size()==1,"linkage cut leaves material body connected");
    require(body.geometry().regions[1].root_connected && !body.geometry().regions[1].linkage_connected &&
        body.geometry().regions[1].area_fraction>.8 && body.geometry().regions[1].control_authority==0.,
        "occupied supported tail loses function through actual severed linkage");
    require(body.geometry().regions[0].supported_fraction==1.,"linkage loss does not erase passive wing support");
    check_exact(body);
    Structure reopened;
    require(reopened.restore(body.state()).accepted && !reopened.geometry().regions[1].linkage_connected,
        "reconstruction rederives severed linkage without healing");
    require(body.restore(saved).accepted,"reset fixture through native semantic reconstruction");
    require(body.remove_rect({5,4,1,1}).accepted,"remove one actual structural spar cell");
    const auto& wing=body.geometry().regions[0];
    require(body.geometry().components.size()==1 && wing.area_fraction==1. && wing.attached_fraction==1.,
        "skin bridge preserves material attachment and regional occupancy");
    require(wing.supported_fraction==0. && !wing.root_connected,"skin cannot transmit lost spar support");
    require(body.geometry().regions[2].control_authority==1.,"independent engine mount remains functional");
    check_exact(body);
    require(body.restore(saved).accepted,"restore for detached engine case");
    require(body.remove_rect({7,1,1,6}).accepted,"actual cut separates engine region");
    require(body.geometry().regions[2].area_fraction==1. && body.geometry().regions[2].attached_fraction==0. &&
        body.geometry().regions[2].control_authority==0.,"unadmitted detached engine contributes no parent authority");
    auto fragments=body.extract_fragments(1,4);
    require(fragments.size()==1 && fragments[0].state().version==2,"native extraction retains support state");
    require(fragments[0].state().support.anchors.empty() && fragments[0].geometry().regions[2].control_authority==0.,
        "detached engine cannot regenerate parent anchor or propulsion");
    check_exact(body); check_exact(fragments[0]);
    require(reopened.restore(fragments[0].state()).accepted && reopened.geometry().regions[2].control_authority==0.,
        "fragment reconstruction preserves disconnected functional state");
    auto invalid=saved;
    invalid.support.bindings[1*12+1]=1*12+2; invalid.support.bindings[1*12+2]=1*12+1;
    const auto retained=body.state().cells;
    require(body.restore(invalid).reason=="cyclic_support_binding" && body.state().cells==retained,
        "cyclic support refuses atomically");
    invalid=saved; invalid.support.anchors.push_back(invalid.support.anchors.front());
    require(!body.restore(invalid).accepted,"duplicate support anchors refuse");
    invalid=saved; invalid.regions[0].root=0;
    require(!body.restore(invalid).accepted,"support endpoint on unauthored empty cell refuses");
    invalid=saved; invalid.version=1;
    require(!body.restore(invalid).accepted,"version one cannot smuggle support metadata");
    auto legacy=blank(4,4); fill(legacy,4,{0,0,4,4},Material::Wood);
    require(body.configure(4,4,legacy,{{"main_wing",RegionKind::Aerodynamic,{0,0,4,4}}},.00001).accepted &&
        body.state().version==1 && !body.geometry().support_topology && body.geometry().regions[0].supported_fraction==1.,
        "legacy configure and restore retain original occupancy contract");
}

void source_bound_damage_and_breakup() {
    auto body=supported_fixture();
    Structure reconstructed;
    require(reconstructed.restore(body.state()).accepted && reconstructed.signature()==body.signature(),
        "content signature survives semantic reconstruction");
    const auto initial=body.state(); const auto initial_hash=body.signature();
    require(body.damage_disc({5.5,4.5},1.,1,body.revision()-1,body.signature()).reason=="stale_damage_source",
        "stale structural revision cannot apply impact damage");
    require(body.damage_disc({5.5,4.5},1.,1,body.revision(),body.signature()^1U).reason=="stale_damage_source",
        "wrong source signature cannot apply impact damage");
    require(!body.damage_disc({5.5,4.5},1.,65,body.revision(),body.signature()).accepted &&
        !body.damage_disc({5.5,4.5},17.,1,body.revision(),body.signature()).accepted &&
        !body.damage_disc({std::numeric_limits<double>::quiet_NaN(),4.5},1.,1,body.revision(),body.signature()).accepted,
        "bounded contact damage rejects invalid input and excess work");
    require(body.signature()==initial_hash && body.state().cells==initial.cells,"refused impacts preserve source and custody");
    auto changed=body.damage_disc({5.5,4.5},1.,1,body.revision(),body.signature());
    require(changed.accepted && changed.changed_cells==1 && body.state().cells[4*12+5]==0,
        "bounded impact removes nearest actual native cell only");
    require(body.geometry().regions[0].area_fraction==1. && body.geometry().regions[0].supported_fraction==0.,
        "actual bounded spar impact changes support while surface remains present");
    require(body.signature()!=initial_hash && body.state().pending.size()==1,"impact advances content identity and retains parcel");
    check_exact(body);
    require(body.restore(initial).accepted && body.remove_rect({7,1,1,6}).accepted,"prepare coherent engine breakup");
    const auto stamp=body.fragment_stamp(17); const auto source_hash=body.signature();
    require(body.fragment_stamp(0).generation==0,"unowned generation cannot reserve native breakup");
    require(body.extract_fragments_reserved(stamp,18,1,4).empty() && body.signature()==source_hash,
        "replacement generation refuses old fragment reservation");
    auto wrong=stamp; ++wrong.revision;
    require(body.extract_fragments_reserved(wrong,17,1,4).empty() && body.signature()==source_hash,
        "stale revision refuses native breakup");
    wrong=stamp; wrong.signature^=1U;
    require(body.extract_fragments_reserved(wrong,17,1,4).empty() && body.signature()==source_hash,
        "modified content signature refuses native breakup");
    require(body.extract_fragments_reserved(stamp,17,0,4).empty() && body.signature()==source_hash,
        "refused physical capacity cannot detach material");
    auto altered=body.state(); altered.mass_scale*=1.5;
    require(reconstructed.restore(altered).accepted && reconstructed.revision()==stamp.revision && reconstructed.signature()!=stamp.signature,
        "equal revision with different physical source does not alias");
    require(reconstructed.extract_fragments_reserved(stamp,17,1,4).empty(),"same-revision different-source reservation refuses");
    auto children=body.extract_fragments_reserved(stamp,17,1,4);
    require(children.size()==1 && body.signature()!=source_hash,"matching source-bound native breakup commits");
    check_exact(body); check_exact(children[0]);
    require(body.extract_fragments_reserved(stamp,17,1,4).empty(),"old breakup reservation cannot replay after adoption");
    require(children[0].damage_disc({9.5,3.5},2.,2,children[0].revision(),children[0].signature()).changed_cells==2,
        "moving child owner remains eligible for bounded second-impact material damage");
    check_exact(children[0]);
    auto damage=initial;
    require(body.restore(damage).accepted,"restore local impact endurance fixture");
    std::size_t removed=0;
    for (int i=0;i<25;++i) {
        const auto result=body.damage_disc({6,4},16.,3,body.revision(),body.signature());
        require(result.accepted && result.changed_cells<=3,"every repeated impact obeys finite cell budget");
        removed+=result.changed_cells; check_exact(body);
    }
    require(removed==60 && body.geometry().occupied_cells==0 && body.state().pending.size()==60,
        "complete local erosion retains every cell until acknowledged native return");
}

void malformed_and_random_edits() {
    auto cells = blank(48, 20); fill(cells, 48, {4, 6, 40, 8}, Material::AluminiumPanel);
    Structure body;
    require(body.configure(48, 20, cells, {}, .00001).accepted, "stress design");
    require(!body.configure(65, 20, cells, {}, .00001).accepted, "oversize grid refused");
    require(!body.configure(48, 20, cells, {}, std::numeric_limits<double>::quiet_NaN()).accepted, "nonfinite density scale refused");
    require(!body.remove_disc({0, 0}, std::numeric_limits<double>::infinity()).accepted, "nonfinite damage refused");
    auto invalid = cells; invalid[0] = 10;
    require(!body.configure(48, 20, invalid, {}, .00001).accepted, "unused material ID refused");
    invalid[0] = std::uint8_t(Material::Water);
    require(!body.configure(48, 20, invalid, {}, .00001).accepted, "free liquid not represented as structural solid");
    require(!body.configure(48, 20, cells, {{"x", RegionKind::Structure, {0, 0, 1, 1}}, {"x", RegionKind::Structure, {1, 1, 1, 1}}}, .00001).accepted, "duplicate region IDs refused");
    std::mt19937 random(0x41334f);
    std::uint64_t actual_mutations = 0, rejected = 0;
    const auto started = std::chrono::steady_clock::now();
    for (int iteration = 0; iteration < 4096; ++iteration) {
        if (iteration % 64 == 0) require(body.configure(48, 20, cells, {}, .00001).accepted, "reset stress owner");
        const auto result = body.remove_disc({double(random() % 48), double(random() % 20)}, double(random() % 4));
        actual_mutations += result.changed_cells > 0;
        rejected += !result.accepted;
        check_exact(body);
        if (iteration % 8 == 0) {
            State saved = body.state(); Structure reopened;
            require(reopened.restore(saved).accepted, "random damaged state reopens");
            require(reopened.state().cells == body.state().cells && close(reopened.geometry().mass, body.geometry().mass), "random restore invariant");
        }
    }
    const auto seconds = std::chrono::duration<double>(std::chrono::steady_clock::now() - started).count();
    std::cout << "{\"fixture\":\"native_structure_edit_stress\",\"operations\":4096,\"mutating_operations\":" << actual_mutations
              << ",\"capacity_refusals\":" << rejected << ",\"wall_seconds\":" << seconds << ",\"semantic_flight_steps\":0}\n";
}
}

int main() {
    try {
        exact_mass_properties(); mass_and_surface_changes(); connectivity_and_capacity(); compartment_and_native_reactions(); cached_contacts_and_preview(); authored_support_and_functional_loss(); source_bound_damage_and_breakup(); malformed_and_random_edits();
        std::cout << "{\"suite\":\"aircraft_structure\",\"passed\":true,\"assertions\":" << checks << "}\n";
        return 0;
    } catch (const std::exception& error) {
        std::cerr << "aircraft_structure FAIL after " << checks << " assertions: " << error.what() << '\n';
        return 1;
    }
}
