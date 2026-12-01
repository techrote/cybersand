Dictionary CyberAirframeLab::snapshot() const {
    if(!model_.configured()) return refused("unconfigured");
    const auto& s=model_.snapshot(); Dictionary d;
    d["accepted"]=true;d["width"]=s.width;d["height"]=s.height;d["revision"]=int64_t(s.revision);
    d["signature"]=String::num_uint64(s.signature,16);d["generation"]=int64_t(generation_);
    d["fixture"]=fixture_;d["properties"]=properties(s.properties);d["rectangles"]=rectangles(s.rectangles);
    d["primary_component"]=int(s.primary_component);
    Array cells;
    for(const auto& c:s.cells){
        Dictionary r;r["index"]=int(c.index);r["center"]=vec(c.center);r["material"]=int(c.material);
        r["role"]=int(c.role);r["region_mask"]=int(c.region_mask);r["initial_strength"]=int(c.initial_strength);
        r["strength"]=int(c.strength);r["custody"]=int(c.custody);r["fragment_id"]=int64_t(c.fragment_id);
        r["mass"]=c.mass;r["present"]=c.present;r["attached"]=c.attached;r["supported"]=c.supported;
        r["component"]=int(c.component);cells.push_back(r);
    }
    d["cells"]=cells;Array regions;
    for(const auto& r:s.regions){
        Dictionary row;row["id"]=String(r.definition.id.c_str());row["kind"]=int(r.definition.kind);
        row["side"]=r.definition.side;const auto& b=r.definition.bounds;
        row["bounds"]=Rect2i(b.x,b.y,b.width,b.height);row["root"]=int(r.definition.root);row["linkage"]=int(r.definition.linkage);
        row["initial_cells"]=int64_t(r.initial_cells);row["current_cells"]=int64_t(r.current_cells);
        row["attached_cells"]=int64_t(r.attached_cells);row["supported_cells"]=int64_t(r.supported_cells);
        row["root_connected"]=r.root_connected;row["linkage_connected"]=r.linkage_connected;
        row["strength_fraction"]=r.strength_fraction;row["center"]=vec(r.center);regions.push_back(row);
    }
    d["regions"]=regions;Array components;
    for(const auto& c:s.components){
        Dictionary row=properties(c.properties);row["properties"]=properties(c.properties);row["id"]=int(c.id);
        row["primary"]=c.primary;row["contains_anchor"]=c.contains_anchor;
        Array indices;for(auto i:c.cells) indices.push_back(int(i));row["indices"]=indices;
        components.push_back(row);
    }
    d["components"]=components;Array fragments;
    for(const auto& f:s.fragments){
        Dictionary row=properties(f.properties);row["properties"]=properties(f.properties);row["id"]=int64_t(f.id);
        row["component_id"]=f.cells.empty()?-1:int(f.cells.front());row["rectangles"]=rectangles(f.rectangles);
        const auto integrity=af::inspect_fragment_integrity(model_,f.id);row["coherent"]=integrity.coherent;
        row["components"]=int64_t(integrity.components);fragments.push_back(row);
    }
    d["fragments"]=fragments;Array parcels;
    for(const auto& p:s.pending_debris){
        Dictionary row;row["serial"]=int64_t(p.serial);row["index"]=int(p.index);row["material"]=int(p.material);
        row["source_fragment_id"]=int64_t(p.source_fragment_id);row["center"]=vec(p.center);row["mass"]=p.mass;parcels.push_back(row);
    }
    d["pending_debris"]=parcels;Dictionary ledger;const auto& l=s.ledger;
    ledger["initial_cells"]=int64_t(l.initial_cells);ledger["airframe_cells"]=int64_t(l.airframe_cells);
    ledger["fragment_cells"]=int64_t(l.fragment_cells);ledger["debris_cells"]=int64_t(l.debris_cells);
    ledger["returned_cells"]=int64_t(l.returned_cells);ledger["cell_error"]=l.cell_error;
    ledger["initial_mass"]=l.initial_mass;ledger["airframe_mass"]=l.airframe_mass;ledger["fragment_mass"]=l.fragment_mass;
    ledger["debris_mass"]=l.debris_mass;ledger["returned_mass"]=l.returned_mass;ledger["mass_error"]=l.mass_error;d["ledger"]=ledger;
    Dictionary work;work["rebuilds"]=int64_t(s.work.rebuilds);work["scanned_cells"]=int64_t(s.work.scanned_cells);
    work["connectivity_visits"]=int64_t(s.work.connectivity_visits);work["dirty_cells"]=int64_t(s.work.dirty_cells);
    work["rebuild_microseconds"]=s.work.rebuild_microseconds;d["work"]=work;
    d["crash_stage"]=String(af::crash_stage_name(af::crash_stage(s)));d["stage"]=d["crash_stage"];
    return d;
}
