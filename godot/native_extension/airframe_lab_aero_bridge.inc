// AIRFRAME-DESTRUCTION-LAB-001: value-only aerodynamic and persistence bridge.
// Included after CyberAirframeLab's complete declaration. Native matter remains
// authoritative; this adapter never reads or writes a physics body or solver RID.
#include <initializer_list>

namespace airframe_aero_bridge_detail {

inline bool exact_fields(const Dictionary &value, std::initializer_list<const char *> fields) {
    if (value.size() != static_cast<int64_t>(fields.size())) return false;
    const Array keys = value.keys();
    for (int64_t i = 0; i < keys.size(); ++i) {
        if (keys[i].get_type() != Variant::STRING) return false;
        const String key = keys[i];
        bool found = false;
        for (const auto *candidate : fields) {
            if (key == String(candidate)) { found = true; break; }
        }
        if (!found) return false;
    }
    return true;
}

inline bool read_unsigned(const Dictionary &value, const char *key,
                          uint64_t low, uint64_t high, uint64_t &out) {
    if (!value.has(key)) return false;
    const Variant field = value[key];
    if (field.get_type() != Variant::INT && field.get_type() != Variant::FLOAT) return false;
    return integer(field, high, out) && out >= low;
}

inline bool read_side(const Dictionary &value, int &out) {
    if (!value.has("side")) return false;
    const Variant field = value["side"];
    if (field.get_type() != Variant::INT && field.get_type() != Variant::FLOAT) return false;
    double candidate = 0;
    if (!number(field, candidate) || !std::isfinite(candidate) ||
        candidate < -1. || candidate > 1. || std::floor(candidate) != candidate) return false;
    out = static_cast<int>(candidate);
    return true;
}

inline bool unsigned_value(const Variant &value, uint64_t high, uint64_t &out) {
    if (value.get_type() != Variant::INT && value.get_type() != Variant::FLOAT) return false;
    return integer(value, high, out);
}

} // namespace airframe_aero_bridge_detail

Dictionary CyberAirframeLab::aerodynamic_state() {
    const auto update = aerodynamics_.update(model_);
    if (!update.accepted) return refused(update.reason.c_str());
    const auto &state = aerodynamics_.state();
    Dictionary out;
    out["accepted"] = true;
    out["schema"] = static_cast<int64_t>(state.version);
    out["revision"] = static_cast<int64_t>(state.revision);
    out["signature"] = String::num_uint64(state.signature, 16);
    out["properties"] = properties(state.properties);
    out["reference_area"] = state.reference_area;
    out["effective_area"] = state.effective_area;
    out["left_effective_area"] = state.left_effective_area;
    out["right_effective_area"] = state.right_effective_area;
    out["propulsion_fraction"] = state.propulsion_fraction;
    out["rebuilds"] = static_cast<int64_t>(aerodynamics_.rebuilds());
    out["cache_hits"] = static_cast<int64_t>(aerodynamics_.cache_hits());
    out["scanned_cell_regions"] = static_cast<int64_t>(state.scanned_cell_regions);
    out["rebuild_microseconds"] = state.rebuild_microseconds;
    Array surfaces;
    for (const auto &surface : state.surfaces) {
        Dictionary row;
        row["id"] = String(surface.id.c_str());
        row["region_index"] = static_cast<int64_t>(surface.region_index);
        row["kind"] = static_cast<int64_t>(surface.kind);
        row["side"] = surface.side;
        row["initial_cells"] = static_cast<int64_t>(surface.initial_cells);
        row["retained_cells"] = static_cast<int64_t>(surface.retained_cells);
        row["supported_cells"] = static_cast<int64_t>(surface.supported_cells);
        row["original_perimeter"] = static_cast<int64_t>(surface.original_perimeter);
        row["newly_exposed_edges"] = static_cast<int64_t>(surface.newly_exposed_edges);
        row["reference_area"] = surface.reference_area;
        row["retained_area"] = surface.retained_area;
        row["effective_area"] = surface.effective_area;
        row["area_fraction"] = surface.area_fraction;
        row["supported_fraction"] = surface.supported_fraction;
        row["center"] = vec(surface.center);
        row["drag_center"] = vec(surface.drag_center);
        row["lift_modifier"] = surface.lift_modifier;
        row["drag_coefficient"] = surface.drag_coefficient;
        row["damage_drag_coefficient"] = surface.damage_drag_coefficient;
        row["stall_modifier"] = surface.stall_modifier;
        row["control_authority"] = surface.control_authority;
        row["thrust_fraction"] = surface.thrust_fraction;
        row["leading_edge_loss"] = surface.leading_edge_loss;
        row["trailing_edge_loss"] = surface.trailing_edge_loss;
        row["roughness"] = surface.roughness;
        row["span_fraction"] = surface.span_fraction;
        row["root_connected"] = surface.root_connected;
        row["linkage_connected"] = surface.linkage_connected;
        surfaces.push_back(row);
    }
    out["surfaces"] = surfaces;
    return out;
}

Dictionary CyberAirframeLab::forces(double q, double control) {
    const auto update = aerodynamics_.update(model_);
    if (!update.accepted) return refused(update.reason.c_str());
    if (!std::isfinite(control) || control < -1. || control > 1.) return refused("control_range");
    af::AerodynamicProxyInput input;
    input.dynamic_pressure = q;
    for (const auto &surface : aerodynamics_.state().surfaces) {
        if (surface.kind == af::RegionKind::Control)
            input.control[surface.region_index] = control * (surface.side == 0 ? 1 : surface.side);
    }
    const auto sample = aerodynamics_.neutral_forces(input);
    Dictionary out;
    out["accepted"] = sample.valid;
    out["reason"] = String(sample.reason.c_str());
    out["revision"] = static_cast<int64_t>(sample.revision);
    out["signature"] = String::num_uint64(sample.signature, 16);
    out["force"] = vec(sample.total_force);
    out["total_force"] = vec(sample.total_force);
    out["torque"] = sample.total_torque;
    out["total_torque"] = sample.total_torque;
    out["lift"] = vec(sample.lift);
    out["drag"] = vec(sample.drag);
    out["control"] = vec(sample.control);
    Array surfaces;
    for (std::size_t i = 0; i < sample.surface_count; ++i) {
        const auto &force = sample.surfaces[i];
        Dictionary row;
        row["id"] = String(aerodynamics_.state().surfaces[force.region_index].id.c_str());
        row["region_index"] = static_cast<int64_t>(force.region_index);
        row["lift_point"] = vec(force.lift_point);
        row["drag_point"] = vec(force.drag_point);
        row["lift"] = vec(force.lift);
        row["drag"] = vec(force.drag);
        row["control"] = vec(force.control);
        row["total"] = vec(force.total);
        row["torque"] = force.torque;
        row["lift_coefficient"] = force.lift_coefficient;
        row["drag_coefficient"] = force.drag_coefficient;
        row["stall_fraction"] = force.stall_fraction;
        surfaces.push_back(row);
    }
    out["surfaces"] = surfaces;
    return out;
}

Dictionary CyberAirframeLab::save_state() const {
    if (!model_.configured()) return refused("not_configured");
    const auto &state = model_.state();
    Dictionary out;
    out["schema"] = 1;
    out["fixture"] = fixture_;
    out["version"] = static_cast<int64_t>(state.version);
    out["width"] = state.width;
    out["height"] = state.height;
    out["mass_scale"] = state.mass_scale;
    out["revision"] = static_cast<int64_t>(state.revision);
    out["next_fragment_id"] = static_cast<int64_t>(state.next_fragment_id);
    out["next_parcel_serial"] = static_cast<int64_t>(state.next_parcel_serial);
    Array authored, cells, regions, anchors;
    for (const auto &cell : state.authored) {
        Array row;
        row.push_back(static_cast<int64_t>(cell.material));
        row.push_back(static_cast<int64_t>(cell.role));
        row.push_back(static_cast<int64_t>(cell.strength));
        row.push_back(static_cast<int64_t>(cell.region_mask));
        row.push_back(static_cast<int64_t>(cell.support));
        authored.push_back(row);
    }
    for (const auto &cell : state.cells) {
        Array row;
        row.push_back(static_cast<int64_t>(cell.strength));
        row.push_back(static_cast<int64_t>(cell.custody));
        row.push_back(static_cast<int64_t>(cell.fragment_id));
        row.push_back(static_cast<int64_t>(cell.parcel_serial));
        cells.push_back(row);
    }
    for (const auto &region : state.regions) {
        Dictionary row;
        row["id"] = String(region.id.c_str());
        row["kind"] = static_cast<int64_t>(region.kind);
        row["side"] = region.side;
        Array bounds;
        bounds.push_back(region.bounds.x);
        bounds.push_back(region.bounds.y);
        bounds.push_back(region.bounds.width);
        bounds.push_back(region.bounds.height);
        row["bounds"] = bounds;
        row["root"] = static_cast<int64_t>(region.root);
        row["linkage"] = static_cast<int64_t>(region.linkage);
        regions.push_back(row);
    }
    for (const auto anchor : state.anchors) anchors.push_back(static_cast<int64_t>(anchor));
    out["authored"] = authored;
    out["cells"] = cells;
    out["regions"] = regions;
    out["anchors"] = anchors;
    return out;
}

Dictionary CyberAirframeLab::restore_state(Dictionary saved) {
    using namespace airframe_aero_bridge_detail;
    if (generation_ >= af::kMaximumSerial) return refused("generation_exhausted");
    if (!exact_fields(saved, {"schema", "fixture", "version", "width", "height", "mass_scale", "revision",
            "next_fragment_id", "next_parcel_serial", "authored", "cells", "regions", "anchors"}))
        return refused("save_fields");

    af::State state;
    uint64_t value = 0, fixture = 0;
    if (!read_unsigned(saved, "schema", 1, 1, value) ||
        !read_unsigned(saved, "fixture", 0, 3, fixture) ||
        !read_unsigned(saved, "version", 1, 1, value)) return refused("save_schema");
    state.version = static_cast<uint32_t>(value);
    if (!read_unsigned(saved, "width", 1, af::kMaximumSide, value)) return refused("save_width");
    state.width = static_cast<int>(value);
    if (!read_unsigned(saved, "height", 1, af::kMaximumSide, value)) return refused("save_height");
    state.height = static_cast<int>(value);
    if (!number(saved["mass_scale"], state.mass_scale) || !std::isfinite(state.mass_scale) ||
        state.mass_scale < 1e-9 || state.mass_scale > .01) return refused("save_mass_scale");
    if (!read_unsigned(saved, "revision", 1, af::kMaximumSerial, value)) return refused("save_revision");
    state.revision = value;
    if (!read_unsigned(saved, "next_fragment_id", 1, af::kMaximumSerial, value)) return refused("save_fragment_id");
    state.next_fragment_id = value;
    if (!read_unsigned(saved, "next_parcel_serial", 1, af::kMaximumSerial, value)) return refused("save_parcel_serial");
    state.next_parcel_serial = value;

    for (const auto *key : {"authored", "cells", "regions", "anchors"})
        if (saved[key].get_type() != Variant::ARRAY) return refused("save_array_type");
    const Array authored = saved["authored"], cells = saved["cells"],
        regions = saved["regions"], anchors = saved["anchors"];
    const auto count = static_cast<std::size_t>(state.width) * state.height;
    if (count > af::kMaximumCells || authored.size() != static_cast<int64_t>(count) ||
        cells.size() != static_cast<int64_t>(count) ||
        regions.size() > static_cast<int64_t>(af::kMaximumRegions) ||
        anchors.size() > static_cast<int64_t>(af::kMaximumAnchors)) return refused("save_capacity");
    state.authored.reserve(count);
    state.cells.reserve(count);
    constexpr uint64_t authored_limits[5] = {255, 8, 65535, 65535, 65535};
    const uint64_t cell_limits[4] = {65535, 4, af::kMaximumSerial, af::kMaximumSerial};
    for (std::size_t i = 0; i < count; ++i) {
        if (authored[static_cast<int64_t>(i)].get_type() != Variant::ARRAY ||
            cells[static_cast<int64_t>(i)].get_type() != Variant::ARRAY) return refused("save_cell_row");
        const Array original = authored[static_cast<int64_t>(i)], current = cells[static_cast<int64_t>(i)];
        if (original.size() != 5 || current.size() != 4) return refused("save_cell_width");
        uint64_t a[5]{}, c[4]{};
        for (int64_t j = 0; j < 5; ++j)
            if (!unsigned_value(original[j], authored_limits[j], a[j])) return refused("save_authored_value");
        for (int64_t j = 0; j < 4; ++j)
            if (!unsigned_value(current[j], cell_limits[j], c[j])) return refused("save_current_value");
        state.authored.push_back({static_cast<uint8_t>(a[0]), static_cast<af::Role>(a[1]),
            static_cast<uint16_t>(a[2]), static_cast<uint16_t>(a[3]), static_cast<uint16_t>(a[4])});
        state.cells.push_back({static_cast<uint16_t>(c[0]), static_cast<af::Custody>(c[1]), c[2], c[3]});
    }
    state.regions.reserve(static_cast<std::size_t>(regions.size()));
    for (int64_t i = 0; i < regions.size(); ++i) {
        if (regions[i].get_type() != Variant::DICTIONARY) return refused("save_region_type");
        const Dictionary row = regions[i];
        if (!exact_fields(row, {"id", "kind", "side", "bounds", "root", "linkage"}))
            return refused("save_region_fields");
        af::Region region;
        if (row["id"].get_type() != Variant::STRING) return refused("save_region_id");
        const String name = row["id"];
        if (name.length() < 1 || name.length() > 64) return refused("save_region_id");
        region.id = name.utf8().get_data();
        if (!read_unsigned(row, "kind", 0, 6, value)) return refused("save_region_kind");
        region.kind = static_cast<af::RegionKind>(value);
        if (!read_side(row, region.side)) return refused("save_region_side");
        if (!read_unsigned(row, "root", 0, 65535, value)) return refused("save_region_root");
        region.root = static_cast<uint16_t>(value);
        if (!read_unsigned(row, "linkage", 0, 65535, value)) return refused("save_region_linkage");
        region.linkage = static_cast<uint16_t>(value);
        if (row["bounds"].get_type() != Variant::ARRAY) return refused("save_region_bounds");
        const Array bounds = row["bounds"];
        if (bounds.size() != 4) return refused("save_region_bounds");
        uint64_t b[4]{};
        for (int64_t j = 0; j < 4; ++j)
            if (!unsigned_value(bounds[j], af::kMaximumSide, b[j])) return refused("save_region_bounds");
        if (!b[2] || !b[3]) return refused("save_region_bounds");
        region.bounds = {static_cast<int>(b[0]), static_cast<int>(b[1]), static_cast<int>(b[2]), static_cast<int>(b[3])};
        state.regions.push_back(std::move(region));
    }
    state.anchors.reserve(static_cast<std::size_t>(anchors.size()));
    for (int64_t i = 0; i < anchors.size(); ++i) {
        if (!unsigned_value(anchors[i], count - 1, value)) return refused("save_anchor");
        state.anchors.push_back(static_cast<uint16_t>(value));
    }

    // Rebuild into fresh native owners first. Material, bounds, support chains,
    // identities and exact custody are validated by Model, and any ambiguous
    // aerodynamic overlap refuses before replacing the previous live values.
    af::Model staged_model;
    const auto mutation = staged_model.restore(std::move(state));
    if (!mutation.accepted) return receipt(mutation);
    af::Aerodynamics staged_aerodynamics;
    const auto aerodynamic_update = staged_aerodynamics.update(staged_model);
    if (!aerodynamic_update.accepted) return refused(aerodynamic_update.reason.c_str());
    model_ = std::move(staged_model);
    aerodynamics_ = std::move(staged_aerodynamics);
    fixture_ = static_cast<int>(fixture);
    ++generation_;
    pending_.reset();
    Dictionary out = receipt(mutation);
    out["generation"] = static_cast<int64_t>(generation_);
    return out;
}
