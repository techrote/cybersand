#pragma once

#include "cybersand/aircraft_structure.hpp"
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/classes/ref.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/color.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <godot_cpp/variant/packed_int64_array.hpp>
#include <godot_cpp/variant/rect2i.hpp>
#include <godot_cpp/variant/vector2.hpp>
#include <godot_cpp/variant/vector2i.hpp>

namespace godot {

// Exclusive-owner value adapter. Snapshot/export return copies; no native
// storage, physics object or world authority is exposed to scripts.
class CyberAircraftStructure final : public RefCounted {
    GDCLASS(CyberAircraftStructure, RefCounted)
    using Core = cybersand::aircraft::Structure;
    using State = cybersand::aircraft::State;
    using Region = cybersand::aircraft::Region;
    using RegionKind = cybersand::aircraft::RegionKind;
    Core owner_;

public:
    std::int64_t interface_version() const { return 1; }
    std::int64_t get_revision() const { return static_cast<std::int64_t>(owner_.revision()); }
    Dictionary configure(Vector2i size, const PackedByteArray& cells, const Array& regions, double mass_scale) {
        if (cells.size() > static_cast<std::int64_t>(cybersand::aircraft::kMaximumCells)) return refusal("cell_capacity");
        std::vector<Region> definitions;
        if (!parse_regions(regions, definitions)) return refusal("invalid_regions");
        return receipt(owner_.configure(size.x, size.y,
            std::span<const std::uint8_t>(cells.ptr(), static_cast<std::size_t>(cells.size())),
            std::move(definitions), mass_scale));
    }
    Dictionary remove_rect(Rect2i rect) {
        return receipt(owner_.remove_rect({rect.position.x, rect.position.y, rect.size.x, rect.size.y}));
    }
    Dictionary configure_support(const Dictionary& encoded) {
        cybersand::aircraft::SupportTopology topology;
        if (!owner_.configured() || !parse_support(encoded, topology) ||
            encoded.get("regions", Variant()).get_type() != Variant::ARRAY) return refusal("invalid_support_topology");
        const Array regions = encoded["regions"];
        auto definitions = owner_.state().regions;
        if (regions.size() != static_cast<std::int64_t>(definitions.size())) return refusal("invalid_support_regions");
        for (std::int64_t i = 0; i < regions.size(); ++i) {
            if (regions[i].get_type() != Variant::DICTIONARY) return refusal("invalid_support_region");
            const Dictionary item = regions[i];
            if (item.get("id", Variant()).get_type() != Variant::STRING ||
                String(item["id"]) != String::utf8(definitions[static_cast<std::size_t>(i)].id.c_str())) return refusal("invalid_support_region_identity");
            std::int64_t root = 0, linkage = 0;
            if (!integer(item.get("root", Variant()), -1, 4095, root) ||
                !integer(item.get("linkage", Variant()), -1, 4095, linkage)) return refusal("invalid_region_support");
            definitions[static_cast<std::size_t>(i)].root = support_index(root);
            definitions[static_cast<std::size_t>(i)].linkage = support_index(linkage);
        }
        return receipt(owner_.configure_support(std::move(topology), definitions));
    }
    Dictionary remove_disc(Vector2 center, double radius) {
        return receipt(owner_.remove_disc({center.x, center.y}, radius));
    }
    Dictionary damage_disc(Vector2 center, double radius, std::int64_t maximum_cells,
        std::int64_t expected_revision, const String& expected_signature) {
        if (maximum_cells < 1 || maximum_cells > 64 || expected_revision < 1 ||
            expected_signature != String::num_uint64(owner_.signature(),16).lpad(16,"0")) return refusal("stale_or_invalid_damage_source");
        return receipt(owner_.damage_disc({center.x,center.y},radius,static_cast<std::size_t>(maximum_cells),
            static_cast<std::uint64_t>(expected_revision),owner_.signature()));
    }
    Dictionary react_contact(Vector2i cell, std::int64_t source, std::int64_t roll) {
        if (source < 0 || source > 255 || roll < 0 || roll > 255) return refusal("invalid_contact");
        return receipt(owner_.react_contact(cell.x, cell.y, static_cast<cybersand::Material>(source),
            static_cast<std::uint8_t>(roll)));
    }
    Dictionary preview_contact(Vector2i cell, std::int64_t source, std::int64_t roll) const {
        if (source < 0 || source > 255 || roll < 0 || roll > 255) return refusal("invalid_contact");
        return receipt(owner_.preview_contact(cell.x, cell.y, static_cast<cybersand::Material>(source),
            static_cast<std::uint8_t>(roll)));
    }
    Array contact_candidates(std::int64_t maximum, std::int64_t cursor) const {
        Array result;
        if (!owner_.configured() || maximum < 0 || maximum > 8 || cursor < 0) return result;
        const auto& probes = owner_.geometry().contact_probes;
        const auto count = std::min(probes.size(), static_cast<std::size_t>(maximum));
        if (!count) return result;
        const auto first = static_cast<std::uint64_t>(cursor) % probes.size();
        for (std::size_t i = 0; i < count; ++i) {
            const auto& probe = probes[(first + i) % probes.size()];
            Dictionary item;
            item["cell"] = Vector2i(probe.cell % owner_.state().width, probe.cell / owner_.state().width);
            item["local_point"] = vector(probe.local_point);
            item["target"] = static_cast<std::int64_t>(owner_.state().cells[probe.cell]);
            item["revision"] = static_cast<std::int64_t>(owner_.revision());
            result.append(item);
        }
        return result;
    }
    Dictionary acknowledge_materials(const PackedInt64Array& serials) {
        if (serials.size() > static_cast<std::int64_t>(cybersand::aircraft::kMaximumPending)) return refusal("ack_capacity");
        std::vector<std::uint64_t> values;
        values.reserve(static_cast<std::size_t>(serials.size()));
        for (std::int64_t i = 0; i < serials.size(); ++i) {
            if (serials[i] < 1) return refusal("invalid_ack");
            values.push_back(static_cast<std::uint64_t>(serials[i]));
        }
        return receipt(owner_.acknowledge(values));
    }
    Array extract_fragments(std::int64_t maximum, std::int64_t minimum_cells) {
        Array result;
        if (maximum < 0 || maximum > static_cast<std::int64_t>(cybersand::aircraft::kMaximumFragments) ||
            minimum_cells < 1 || minimum_cells > static_cast<std::int64_t>(cybersand::aircraft::kMaximumCells)) return result;
        auto fragments = owner_.extract_fragments(static_cast<std::size_t>(maximum), static_cast<std::size_t>(minimum_cells));
        for (auto& fragment : fragments) {
            Ref<CyberAircraftStructure> handle;
            handle.instantiate();
            handle->owner_ = std::move(fragment);
            result.append(handle);
        }
        return result;
    }
    Dictionary prepare_fragments(std::int64_t generation, std::int64_t maximum, std::int64_t minimum_cells) const {
        if (!owner_.configured() || generation < 1 || generation > static_cast<std::int64_t>(cybersand::aircraft::kMaximumSerial) ||
            maximum < 0 || maximum > 8 || minimum_cells < 1 || minimum_cells > 4096) return refusal("invalid_fragment_reservation");
        Ref<CyberAircraftStructure> staged; staged.instantiate(); staged->owner_ = owner_;
        const Array children = staged->extract_fragments(maximum,minimum_cells);
        Array states;
        for (std::int64_t i=0; i<children.size(); ++i) {
            const Ref<CyberAircraftStructure> child = children[i];
            states.append(child->export_state());
        }
        Dictionary result;
        result["accepted"] = true; result["version"] = 1;
        result["generation"] = generation; result["revision"] = static_cast<std::int64_t>(owner_.revision());
        result["signature"] = String::num_uint64(owner_.signature(),16).lpad(16,"0");
        result["maximum"] = maximum; result["minimum_cells"] = minimum_cells;
        result["parent_state"] = staged->export_state(); result["fragment_states"] = states;
        return result;
    }
    Dictionary adopt_fragments(const Dictionary& plan, std::int64_t current_generation) {
        std::int64_t maximum=0, minimum=0, generation=0;
        if (!integer(plan.get("maximum",Variant()),0,8,maximum) ||
            !integer(plan.get("minimum_cells",Variant()),1,4096,minimum) ||
            !integer(plan.get("generation",Variant()),1,cybersand::aircraft::kMaximumSerial,generation) ||
            generation != current_generation) return refusal("stale_fragment_generation");
        // The complete freshly derived plan is compared, including every
        // candidate parent/child material byte. A caller may inspect copies for
        // physical admission, but editing one cannot change what gets adopted.
        const Dictionary expected = prepare_fragments(generation,maximum,minimum);
        if (!bool(expected.get("accepted",false)) || !expected.recursive_equal(plan,0))
            return refusal("stale_or_modified_fragment_plan");
        Core candidate = owner_;
        auto fragments = candidate.extract_fragments_reserved(owner_.fragment_stamp(generation),generation,
            static_cast<std::size_t>(maximum),static_cast<std::size_t>(minimum));
        const Array planned = expected["fragment_states"];
        if (fragments.size() != static_cast<std::size_t>(planned.size())) return refusal("fragment_preparation_changed");
        Array handles;
        for (auto& fragment : fragments) {
            Ref<CyberAircraftStructure> handle; handle.instantiate(); handle->owner_=std::move(fragment);
            handles.append(handle);
        }
        owner_ = std::move(candidate);
        Dictionary result; result["accepted"]=true; result["fragments"]=handles;
        result["revision"]=static_cast<std::int64_t>(owner_.revision());
        result["signature"]=String::num_uint64(owner_.signature(),16).lpad(16,"0");
        return result;
    }
    Array pending_parcels(std::int64_t maximum) const {
        Array answer;
        if (!owner_.configured() || maximum < 0 || maximum > static_cast<std::int64_t>(cybersand::aircraft::kMaximumPending)) return answer;
        const auto& pending = owner_.state().pending;
        const auto count = std::min(pending.size(), static_cast<std::size_t>(maximum));
        for (std::size_t i = 0; i < count; ++i) {
            const auto& parcel = pending[i];
            Dictionary entry;
            entry["serial"] = static_cast<std::int64_t>(parcel.serial);
            entry["material"] = static_cast<std::int64_t>(parcel.material);
            entry["cell"] = Vector2i(parcel.index % owner_.state().width, parcel.index / owner_.state().width);
            entry["local_position"] = vector(owner_.local_point(parcel.index));
            entry["mass"] = owner_.cell_mass(parcel.material);
            answer.append(entry);
        }
        return answer;
    }

    Dictionary snapshot() const {
        Dictionary answer;
        answer["configured"] = owner_.configured();
        if (!owner_.configured()) return answer;
        const auto& state = owner_.state();
        const auto& geometry = owner_.geometry();
        answer["revision"] = static_cast<std::int64_t>(state.revision);
        answer["signature"] = String::num_uint64(owner_.signature(),16).lpad(16,"0");
        answer["size"] = Vector2i(state.width, state.height);
        answer["cells"] = bytes(state.cells);
        answer["mass"] = geometry.mass;
        answer["mass_scale"] = state.mass_scale;
        answer["density_sum"] = geometry.density_sum;
        answer["center_of_mass"] = vector(geometry.center_of_mass);
        answer["inertia"] = geometry.inertia;
        answer["occupied_cells"] = geometry.occupied_cells;
        answer["initial_cells"] = owner_.initial_cells();
        answer["initial_mass"] = owner_.initial_mass();
        answer["occupancy_fraction"] = owner_.initial_cells() ? double(geometry.occupied_cells) / owner_.initial_cells() : 0.;
        answer["pending_material_cells"] = static_cast<std::int64_t>(state.pending.size());
        answer["pending_material_mass"] = owner_.pending_mass();
        answer["released_material_cells"] = static_cast<std::int64_t>(state.released_cells);
        answer["released_material_mass"] = state.released_mass;
        answer["detached_material_cells"] = static_cast<std::int64_t>(state.detached_cells);
        answer["detached_material_mass"] = state.detached_mass;
        answer["converted_mass_delta"] = state.converted_mass_delta;
        answer["mass_balance_error"] = owner_.mass_balance_error();
        answer["cell_balance_error"] = owner_.cell_balance_error();
        answer["geometry_rebuilds"] = static_cast<std::int64_t>(owner_.geometry_rebuilds());
        answer["geometry_update_us"] = owner_.last_update_microseconds();
        answer["contact_probe_count"] = static_cast<std::int64_t>(geometry.contact_probes.size());
        answer["primary_component"] = static_cast<std::int64_t>(geometry.primary_component);
        answer["support_topology"] = geometry.support_topology;
        answer["supported_cells"] = bytes(geometry.supported);
        Array rectangles, components, regions, surfaces, compartments, render;
        for (const auto& rect : geometry.rectangles) rectangles.append(rectangle(rect, state));
        for (std::size_t i = 0; i < geometry.components.size(); ++i) {
            const auto& component = geometry.components[i];
            Dictionary item;
            item["occupied_cells"] = static_cast<std::int64_t>(component.cells.size());
            item["mass"] = component.mass; item["center"] = vector(component.center);
            item["primary"] = i == geometry.primary_component;
            components.append(item);
        }
        double propulsion_sum = 0; std::size_t propulsion_count = 0;
        double control_authority = 1.; bool tail_control = false;
        for (const auto& observed : geometry.regions) {
            Dictionary item;
            item["id"] = String::utf8(observed.definition.id.c_str());
            item["kind"] = kind_name(observed.definition.kind);
            const auto& rect = observed.definition.bounds;
            item["rect"] = Rect2i(rect.x, rect.y, rect.width, rect.height);
            item["center"] = vector(observed.center);
            item["area_fraction"] = observed.area_fraction;
            item["supported_fraction"] = observed.supported_fraction;
            item["supported_cells"] = observed.supported_cells;
            item["attached_fraction"] = observed.attached_fraction;
            item["attached_cells"] = observed.attached_cells;
            item["drag_center"] = vector(observed.drag_center);
            item["root_connected"] = observed.root_connected;
            item["linkage_connected"] = observed.linkage_connected;
            item["control_authority"] = observed.control_authority;
            item["occupied_cells"] = observed.occupied_cells;
            item["authored_cells"] = observed.initial_cells;
            item["breached"] = observed.breached;
            regions.append(item);
            if (observed.definition.kind == RegionKind::Aerodynamic) surfaces.append(item);
            if (observed.definition.kind == RegionKind::Compartment) compartments.append(item);
            if (observed.definition.kind == RegionKind::Propulsion) {
                propulsion_sum += geometry.support_topology ? observed.control_authority : observed.area_fraction;
                ++propulsion_count;
            }
            if (observed.definition.id == "tail" && geometry.support_topology) {
                control_authority = observed.control_authority; tail_control = true;
            }
        }
        for (int y = 0; y < state.height; ++y) for (int x = 0; x < state.width;) {
            const auto id = state.cells[std::size_t(y) * state.width + x];
            if (!id) { ++x; continue; }
            const int begin = x;
            while (x < state.width && state.cells[std::size_t(y) * state.width + x] == id) ++x;
            auto item = rectangle({begin, y, x - begin, 1}, state);
            item["material"] = static_cast<std::int64_t>(id);
            item["color"] = material_color(id);
            render.append(item);
        }
        answer["collision_rects"] = rectangles;
        answer["components"] = components;
        answer["component_count"] = components.size();
        answer["regions"] = regions;
        answer["aerodynamic_surfaces"] = surfaces;
        answer["compartments"] = compartments;
        answer["propulsion_fraction"] = propulsion_count ? propulsion_sum / propulsion_count : 1.;
        if (geometry.support_topology) {
            answer["control_authority"] = tail_control ? control_authority : (propulsion_count ? propulsion_sum / propulsion_count : 1.);
            answer["control_authority_source"] = "native_support_topology";
        }
        answer["material_runs"] = render;
        return answer;
    }

    Dictionary export_state() const {
        Dictionary answer;
        if (!owner_.configured()) return answer;
        const auto& state = owner_.state();
        Array dimensions; dimensions.append(state.width); dimensions.append(state.height);
        answer["version"] = state.version; answer["size"] = dimensions;
        answer["mass_scale"] = state.mass_scale;
        answer["cells"] = integers(state.cells); answer["original_cells"] = integers(state.original_cells);
        answer["revision"] = static_cast<std::int64_t>(state.revision);
        answer["next_serial"] = static_cast<std::int64_t>(state.next_serial);
        answer["released_cells"] = static_cast<std::int64_t>(state.released_cells);
        answer["detached_cells"] = static_cast<std::int64_t>(state.detached_cells);
        answer["converted_void_cells"] = static_cast<std::int64_t>(state.converted_void_cells);
        answer["released_mass"] = state.released_mass; answer["detached_mass"] = state.detached_mass;
        answer["converted_mass_delta"] = state.converted_mass_delta;
        Array regions, pending;
        for (const auto& region : state.regions) {
            Dictionary item; Array rect;
            rect.append(region.bounds.x); rect.append(region.bounds.y); rect.append(region.bounds.width); rect.append(region.bounds.height);
            item["id"] = String::utf8(region.id.c_str()); item["kind"] = kind_name(region.kind); item["rect"] = rect;
            item["authored_cells"] = region.authored_cells;
            if (state.version == 2) {
                item["root"] = region.root == cybersand::aircraft::kNoSupportCell ? -1 : static_cast<std::int64_t>(region.root);
                item["linkage"] = region.linkage == cybersand::aircraft::kNoSupportCell ? -1 : static_cast<std::int64_t>(region.linkage);
            }
            regions.append(item);
        }
        for (const auto& parcel : state.pending) {
            Dictionary item; item["serial"] = static_cast<std::int64_t>(parcel.serial);
            item["index"] = parcel.index; item["material"] = static_cast<std::int64_t>(parcel.material);
            pending.append(item);
        }
        answer["regions"] = regions; answer["pending"] = pending;
        if (state.version == 2) {
            Dictionary support; Array bindings, anchors;
            support["roles"] = integers(state.support.roles);
            for (const auto target : state.support.bindings)
                bindings.append(target == cybersand::aircraft::kNoSupportCell ? -1 : static_cast<std::int64_t>(target));
            for (const auto anchor : state.support.anchors) anchors.append(static_cast<std::int64_t>(anchor));
            support["bindings"] = bindings; support["anchors"] = anchors;
            answer["support"] = support;
        }
        return answer;
    }

    Dictionary restore_state(const Dictionary& encoded) {
        State candidate;
        std::int64_t value = 0;
        if (!integer(encoded.get("version", Variant()), 1, 2, value)) return refusal("invalid_version");
        candidate.version = static_cast<std::uint32_t>(value);
        if (candidate.version == 2 && (encoded.get("support", Variant()).get_type() != Variant::DICTIONARY ||
            !parse_support(encoded["support"], candidate.support))) return refusal("invalid_support_topology");
        if (candidate.version == 1 && encoded.has("support")) return refusal("legacy_support_metadata");
        if (encoded.get("size", Variant()).get_type() != Variant::ARRAY) return refusal("invalid_dimensions");
        const Array dimensions = encoded["size"];
        if (dimensions.size() != 2 || !integer(dimensions[0], 1, 64, value)) return refusal("invalid_dimensions");
        candidate.width = static_cast<int>(value);
        if (!integer(dimensions[1], 1, 64, value)) return refusal("invalid_dimensions");
        candidate.height = static_cast<int>(value);
        if (!number(encoded.get("mass_scale", Variant()), 1e-9, .01, candidate.mass_scale) ||
            !parse_bytes(encoded.get("cells", Variant()), candidate.cells) ||
            !parse_bytes(encoded.get("original_cells", Variant()), candidate.original_cells)) return refusal("invalid_material_state");
        if (encoded.get("regions", Variant()).get_type() != Variant::ARRAY ||
            !parse_regions(encoded["regions"], candidate.regions)) return refusal("invalid_regions");
        for (const char* key : {"revision", "next_serial", "released_cells", "detached_cells", "converted_void_cells"}) {
            const bool serial = String(key) == "revision" || String(key) == "next_serial";
            if (!integer(encoded.get(key, Variant()), serial ? 1 : 0,
                serial ? static_cast<std::int64_t>(cybersand::aircraft::kMaximumSerial) : 4096, value)) return refusal("invalid_ledger_integer");
            if (String(key) == "revision") candidate.revision = value;
            else if (String(key) == "next_serial") candidate.next_serial = value;
            else if (String(key) == "released_cells") candidate.released_cells = value;
            else if (String(key) == "detached_cells") candidate.detached_cells = value;
            else candidate.converted_void_cells = value;
        }
        if (!number(encoded.get("released_mass", Variant()), 0, 1e9, candidate.released_mass) ||
            !number(encoded.get("detached_mass", Variant()), 0, 1e9, candidate.detached_mass) ||
            !number(encoded.get("converted_mass_delta", Variant()), -1e9, 1e9, candidate.converted_mass_delta)) return refusal("invalid_mass_ledger");
        if (encoded.get("pending", Variant()).get_type() != Variant::ARRAY) return refusal("invalid_pending");
        const Array pending = encoded["pending"];
        if (pending.size() > static_cast<std::int64_t>(cybersand::aircraft::kMaximumPending)) return refusal("pending_capacity");
        for (std::int64_t i = 0; i < pending.size(); ++i) {
            if (pending[i].get_type() != Variant::DICTIONARY) return refusal("invalid_pending_parcel");
            const Dictionary entry = pending[i]; cybersand::aircraft::Parcel parcel;
            if (!integer(entry.get("serial", Variant()), 1, cybersand::aircraft::kMaximumSerial, value)) return refusal("invalid_parcel_serial");
            parcel.serial = value;
            if (!integer(entry.get("index", Variant()), 0, 4095, value)) return refusal("invalid_parcel_index");
            parcel.index = static_cast<std::uint16_t>(value);
            if (!integer(entry.get("material", Variant()), 1, 255, value)) return refusal("invalid_parcel_material");
            parcel.material = static_cast<cybersand::Material>(value); candidate.pending.push_back(parcel);
        }
        return receipt(owner_.restore(std::move(candidate)));
    }

protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("interface_version"), &CyberAircraftStructure::interface_version);
        ClassDB::bind_method(D_METHOD("get_revision"), &CyberAircraftStructure::get_revision);
        ClassDB::bind_method(D_METHOD("configure", "size", "cells", "regions", "mass_scale"), &CyberAircraftStructure::configure);
        ClassDB::bind_method(D_METHOD("configure_support", "topology"), &CyberAircraftStructure::configure_support);
        ClassDB::bind_method(D_METHOD("snapshot"), &CyberAircraftStructure::snapshot);
        ClassDB::bind_method(D_METHOD("export_state"), &CyberAircraftStructure::export_state);
        ClassDB::bind_method(D_METHOD("restore_state", "state"), &CyberAircraftStructure::restore_state);
        ClassDB::bind_method(D_METHOD("remove_rect", "rect"), &CyberAircraftStructure::remove_rect);
        ClassDB::bind_method(D_METHOD("remove_disc", "center", "radius"), &CyberAircraftStructure::remove_disc);
        ClassDB::bind_method(D_METHOD("damage_disc", "center", "radius", "maximum_cells", "expected_revision", "expected_signature"), &CyberAircraftStructure::damage_disc);
        ClassDB::bind_method(D_METHOD("react_contact", "cell", "material", "roll"), &CyberAircraftStructure::react_contact);
        ClassDB::bind_method(D_METHOD("preview_contact", "cell", "material", "roll"), &CyberAircraftStructure::preview_contact);
        ClassDB::bind_method(D_METHOD("contact_candidates", "maximum", "cursor"), &CyberAircraftStructure::contact_candidates);
        ClassDB::bind_method(D_METHOD("pending_parcels", "maximum"), &CyberAircraftStructure::pending_parcels);
        ClassDB::bind_method(D_METHOD("acknowledge_materials", "serials"), &CyberAircraftStructure::acknowledge_materials);
        ClassDB::bind_method(D_METHOD("extract_fragments", "maximum", "minimum_cells"), &CyberAircraftStructure::extract_fragments);
        ClassDB::bind_method(D_METHOD("prepare_fragments", "generation", "maximum", "minimum_cells"), &CyberAircraftStructure::prepare_fragments);
        ClassDB::bind_method(D_METHOD("adopt_fragments", "plan", "generation"), &CyberAircraftStructure::adopt_fragments);
    }
private:
    static std::uint16_t support_index(std::int64_t value) {
        return value < 0 ? cybersand::aircraft::kNoSupportCell : static_cast<std::uint16_t>(value);
    }
    static bool parse_support(const Dictionary& value, cybersand::aircraft::SupportTopology& output) {
        if (value.size() != 3 && !(value.size() == 4 && value.has("regions"))) return false;
        if (!parse_bytes(value.get("roles", Variant()), output.roles) ||
            value.get("bindings", Variant()).get_type() != Variant::ARRAY ||
            value.get("anchors", Variant()).get_type() != Variant::ARRAY) return false;
        const Array bindings = value["bindings"], anchors = value["anchors"];
        if (bindings.size() > 4096 || anchors.size() > 16) return false;
        for (std::int64_t i = 0; i < bindings.size(); ++i) {
            std::int64_t target = 0;
            if (!integer(bindings[i], -1, 4095, target)) return false;
            output.bindings.push_back(support_index(target));
        }
        for (std::int64_t i = 0; i < anchors.size(); ++i) {
            std::int64_t anchor = 0;
            if (!integer(anchors[i], 0, 4095, anchor)) return false;
            output.anchors.push_back(static_cast<std::uint16_t>(anchor));
        }
        return true;
    }
    static Vector2 vector(cybersand::aircraft::Point point) { return Vector2(point.x, point.y); }
    static PackedByteArray bytes(const std::vector<std::uint8_t>& values) {
        PackedByteArray result; result.resize(static_cast<std::int64_t>(values.size()));
        std::copy(values.begin(), values.end(), result.ptrw()); return result;
    }
    static Array integers(const std::vector<std::uint8_t>& values) {
        Array result; result.resize(static_cast<std::int64_t>(values.size()));
        for (std::size_t i = 0; i < values.size(); ++i) result[static_cast<std::int64_t>(i)] = values[i];
        return result;
    }
    static Dictionary rectangle(cybersand::aircraft::Rect rect, const State& state) {
        Dictionary item;
        item["center"] = Vector2(rect.x + rect.width * .5 - state.width * .5, rect.y + rect.height * .5 - state.height * .5);
        item["size"] = Vector2(rect.width, rect.height); return item;
    }
    static Color material_color(std::uint8_t id) {
        const auto rgba = cybersand::material_definition(static_cast<cybersand::Material>(id)).rgba;
        return Color(rgba[0] / 255., rgba[1] / 255., rgba[2] / 255., rgba[3] / 255.);
    }
    static String kind_name(RegionKind kind) {
        switch (kind) {
            case RegionKind::Aerodynamic: return "aerodynamic";
            case RegionKind::Propulsion: return "propulsion";
            case RegionKind::Compartment: return "compartment";
            default: return "structure";
        }
    }
    static bool number(Variant input, double low, double high, double& output) {
        if (input.get_type() != Variant::INT && input.get_type() != Variant::FLOAT) return false;
        output = double(input); return std::isfinite(output) && output >= low && output <= high;
    }
    static bool integer(Variant input, std::int64_t low, std::int64_t high, std::int64_t& output) {
        double value = 0;
        if (!number(input, double(low), double(high), value) || std::trunc(value) != value) return false;
        output = static_cast<std::int64_t>(value); return true;
    }
    static bool parse_bytes(Variant value, std::vector<std::uint8_t>& output) {
        if (value.get_type() != Variant::ARRAY) return false;
        const Array array = value;
        if (array.size() > static_cast<std::int64_t>(cybersand::aircraft::kMaximumCells)) return false;
        output.reserve(static_cast<std::size_t>(array.size()));
        for (std::int64_t i = 0; i < array.size(); ++i) {
            std::int64_t id = 0; if (!integer(array[i], 0, 255, id)) return false;
            output.push_back(static_cast<std::uint8_t>(id));
        }
        return true;
    }
    static bool parse_regions(const Array& values, std::vector<Region>& output) {
        if (values.size() > static_cast<std::int64_t>(cybersand::aircraft::kMaximumRegions)) return false;
        for (std::int64_t i = 0; i < values.size(); ++i) {
            if (values[i].get_type() != Variant::DICTIONARY) return false;
            const Dictionary value = values[i]; Region region;
            if (value.get("id", Variant()).get_type() != Variant::STRING || value.get("kind", Variant()).get_type() != Variant::STRING) return false;
            const String name = value["id"], kind = value["kind"];
            // Keep the GLIBCXX_3.4.30 floor. Pointer assignment can import
            // std::string::_M_replace_cold from 3.4.31. Preserve one excess
            // byte so the core still rejects IDs beyond its 64-byte limit.
            const auto utf8 = name.utf8();
            for (const char *c = utf8.get_data(); *c && region.id.size() <= 64; ++c) {
                region.id.push_back(*c);
            }
            if (kind == "aerodynamic") region.kind = RegionKind::Aerodynamic;
            else if (kind == "propulsion") region.kind = RegionKind::Propulsion;
            else if (kind == "compartment") region.kind = RegionKind::Compartment;
            else if (kind != "structure") return false;
            const Variant rectangle = value.get("rect", Variant());
            if (rectangle.get_type() == Variant::RECT2I) {
                const Rect2i rect = rectangle; region.bounds = {rect.position.x, rect.position.y, rect.size.x, rect.size.y};
            } else if (rectangle.get_type() == Variant::ARRAY) {
                const Array rect = rectangle;
                if (rect.size() != 4) return false;
                std::int64_t values[4]{};
                for (int j = 0; j < 4; ++j) if (!integer(rect[j], 0, 64, values[j])) return false;
                region.bounds = {int(values[0]), int(values[1]), int(values[2]), int(values[3])};
            } else return false;
            if (value.has("authored_cells")) {
                std::int64_t count = 0;
                if (!integer(value["authored_cells"], 0, 4096, count)) return false;
                region.authored_cells = static_cast<std::uint32_t>(count);
            }
            if (value.has("root") || value.has("linkage")) {
                std::int64_t root = 0, linkage = 0;
                if (!integer(value.get("root", -1), -1, 4095, root) ||
                    !integer(value.get("linkage", -1), -1, 4095, linkage)) return false;
                region.root = support_index(root); region.linkage = support_index(linkage);
            }
            output.push_back(std::move(region));
        }
        return true;
    }
    static Dictionary refusal(const char* reason) {
        Dictionary result; result["accepted"] = false; result["reason"] = String(reason); return result;
    }
    static Dictionary receipt(const cybersand::aircraft::Result& result) {
        Dictionary answer; answer["accepted"] = result.accepted;
        answer["reason"] = String::utf8(result.reason.c_str()); answer["changed_cells"] = result.changed_cells;
        answer["removed_mass"] = result.removed_mass; answer["revision"] = static_cast<std::int64_t>(result.revision);
        answer["reaction_rule"] = result.reaction_rule; return answer;
    }
};

} // namespace godot
