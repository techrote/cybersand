// Included inside namespace godot. Only the exclusive native owner calls
// transfers, once per semantic tick. Getters are pure copied observations.
namespace {
bool pixelboat_number(const Dictionary& d,const char* key,double low,double high,double& out) {
    const Variant value=d.get(key,Variant());
    if (value.get_type()!=Variant::FLOAT && value.get_type()!=Variant::INT) return false;
    out=static_cast<double>(value);
    return std::isfinite(out) && out>=low && out<=high;
}
std::int64_t pixelboat_integer(const Dictionary& d,const char* key) {
    const Variant value=d.get(key,Variant());
    return value.get_type()==Variant::INT ? static_cast<std::int64_t>(value) : -1;
}
}
bool CyberNativeCellWorld::parse_pixelboat_flood(WorkbenchBody& next,const WorkbenchBody& previous,
        const Dictionary& row,bool live) {
    if (!row.has("pixelboat_flood")) return !live || !previous.flood.enabled;
    if (!next.hydro.enabled || !next.dynamic_mass || row["pixelboat_flood"].get_type()!=Variant::DICTIONARY) return false;
    const Dictionary value=row["pixelboat_flood"];
    if (value.size()!=5 || pixelboat_integer(value,"version")!=1 ||
        value.get("bilge",Variant()).get_type()!=Variant::BOOL) return false;
    const auto mask=pixelboat_integer(value,"valve_mask");
    double ingress=0,bilge=0;
    if (mask<0 || mask>7 || !pixelboat_number(value,"ingress_per_second",0,32,ingress) ||
        !pixelboat_number(value,"bilge_per_second",0,64,bilge)) return false;
    if (live && !previous.flood.enabled) return false;
    next.flood={true,static_cast<bool>(value["bilge"]),static_cast<std::int32_t>(mask),ingress,bilge};
    return true;
}
void CyberNativeCellWorld::pixelboat_flooding_before_tick() {
    if (!world_ || world_->has_failed() || !workbench_ || !workbench_->valid ||
        world_->pressure_flow_enabled() ||
        world_->completed_tick_index()-workbench_->prepared_tick>1U) return;
    const auto tick=world_->completed_tick_index();
    const auto quantum=world_->config().water_experiment_policy.maximum();
    if (!quantum) return;
    bool changed=false;
    for (std::size_t id=1;id<workbench_->sample.owners.size();++id) {
        const auto& owner=workbench_->sample.owners[id];
        if (!owner.instance || !owner.flood.enabled) continue;
        const auto& body=workbench_->sample.proxies[owner.first];
        auto& state=workbench_->floods[id];
        if (!state.instance) {state.instance=owner.instance;state.quantum=quantum;}
        if (state.instance!=owner.instance || state.quantum!=quantum || state.last_tick==tick) continue;
        state.last_tick=tick; state.last_dt=body.dt;
        state.last_ingress=state.last_discharge=0; state.incoming_momentum=Vector2();
        const auto angle=static_cast<real_t>(body.rotation);
        const Vector2 origin=body.com-owner.hydro_com_offset.rotated(angle);
        double left=128,right=-128;
        for (int proxy=owner.first;proxy<owner.first+owner.count;++proxy) {
            const auto& g=workbench_->sample.geometry[proxy];
            left=std::min(left,g[0]+owner.hydro_com_offset.x-g[2]*.5);
            right=std::max(right,g[0]+owner.hydro_com_offset.x+g[2]*.5);
        }
        const auto world_point=[&](double x,double y) {
            const auto p=origin+sampled_vec(x,y).rotated(angle);
            return Vector2i(static_cast<int>(std::floor(p.x)),static_cast<int>(std::floor(p.y)));
        };
        const auto velocity=[&](int x,int y,std::uint32_t amount) {
            Vector2 out;
            if (world_->wave_flow_enabled()) {
                const double flux=.5*(static_cast<double>(world_->wave_flow_flux(x-1,y))+world_->wave_flow_flux(x,y));
                const double speed=flux/4096./std::max(1.,std::min(static_cast<double>(amount),static_cast<double>(quantum)))*
                    world_->config().wave_flow.substeps/body.dt;
                out.x=static_cast<real_t>(std::clamp(speed,-2./body.dt,2./body.dt));
            } else if (world_->inertial_family(cybersand::Material::Water)) {
                const auto cell=world_->inertial_cell(x,y);
                if (cell.available) out=sampled_vec(cell.vx/(16.*body.dt),cell.vy/(16.*body.dt));
            }
            return out;
        };
        for (std::size_t compartment=0;compartment<2;++compartment) {
            auto& credit=state.ingress_credit[compartment];
            if ((owner.flood.valve_mask&(1<<compartment))==0) {credit=0;continue;}
            credit=std::min(2.*quantum,credit+owner.flood.ingress_per_second*.5*quantum*body.dt);
            auto budget=static_cast<std::uint32_t>(credit);
            budget=static_cast<std::uint32_t>(std::min<std::uint64_t>(budget,state.water.room(compartment,quantum)));
            const auto point=world_point(compartment==0?left-1.5:right+1.5,3.);
            bool wet=false;
            for (int dy=-1;dy<=1 && budget;++dy) for (int dx=-1;dx<=1 && budget;++dx) {
                const auto x=point.x+dx,y=point.y+dy;
                if (!in_bounds(x,y) || world_->transient_obstacle_at(x,y) ||
                    world_->stored_material(x,y)!=cybersand::Material::Water) continue;
                wet=true;
                const auto available=world_->whole_cell_water_enabled()?quantum:world_->stored_state_a(x,y);
                auto amount=std::min<std::uint32_t>(budget,available);
                if (world_->whole_cell_water_enabled()) amount=budget>=available?available:0;
                if (!amount) continue;
                const auto incoming=velocity(x,y,available);
                const auto remainder=static_cast<std::uint16_t>(available-amount);
                const auto b=world_->stored_state_b(x,y);
                if (!world_->set_cell_state(x,y,remainder?cybersand::Material::Water:cybersand::Material::Empty,remainder,remainder?b:0)) continue;
                const auto accepted=state.water.receive(compartment,amount,quantum);
                if (accepted!=amount) throw std::runtime_error("Pixelboat reservoir capacity accounting failed");
                state.incoming_momentum+=incoming*static_cast<real_t>(amount);
                credit-=amount; budget-=amount; state.last_ingress+=amount;
                state.cumulative_ingress+=amount;changed=true;
            }
            if (!wet) ++state.dry_intakes;
        }
        for (std::size_t compartment=0;compartment<2;++compartment) {
            auto& credit=state.bilge_credit[compartment];
            if (!owner.flood.bilge) {credit=0;continue;}
            credit=std::min(2.*quantum,credit+owner.flood.bilge_per_second*.5*quantum*body.dt);
            auto budget=static_cast<std::uint32_t>(std::min<std::uint64_t>(
                static_cast<std::uint32_t>(credit),state.water.quantity(compartment)));
            const auto point=world_point(compartment==0?left-2.5:right+2.5,-9.);
            bool outlet=false;
            for (int dy=-1;dy<=1 && budget;++dy) for (int dx=-1;dx<=1 && budget;++dx) {
                const auto x=point.x+dx,y=point.y+dy;
                if (!in_bounds(x,y) || world_->transient_obstacle_at(x,y)) continue;
                const auto material=world_->stored_material(x,y);
                if (material!=cybersand::Material::Empty && material!=cybersand::Material::Water) continue;
                const std::uint32_t old=material==cybersand::Material::Water?world_->stored_state_a(x,y):0U;
                const auto limit=world_->wave_flow_enabled()?static_cast<std::uint32_t>(world_->config().wave_flow.maximum_mass):quantum;
                if (old>=limit) continue;
                auto amount=std::min<std::uint32_t>(budget,limit-old);
                if (world_->whole_cell_water_enabled()) amount=old==0 && budget>=quantum?quantum:0;
                if (!amount) continue;
                const auto b=material==cybersand::Material::Water?world_->stored_state_b(x,y):0U;
                if (!world_->set_cell_state(x,y,cybersand::Material::Water,static_cast<std::uint16_t>(old+amount),static_cast<std::uint8_t>(b))) continue;
                if (state.water.drain(compartment,amount)!=amount)
                    throw std::runtime_error("Pixelboat bilge quantity accounting failed");
                credit-=amount;budget-=amount;state.last_discharge+=amount;state.cumulative_discharge+=amount;
                changed=outlet=true;
            }
            if (budget && !outlet) ++state.blocked_outlets;
        }
        // Bit 2 opens the independent internal equalization manifold. Its
        // metered pump transfers only between the two existing local owners;
        // ingress/discharge counters and external World revision are unchanged.
        if ((owner.flood.valve_mask&4)!=0) {
            const auto budget=static_cast<std::uint32_t>(std::clamp(12.*quantum*body.dt,0.,static_cast<double>(quantum)));
            state.water.equalize(quantum,budget);
        }
        state.water.relax(std::sin(body.rotation),std::cos(body.rotation),quantum,tick);
        ++state.revision;
    }
    if (changed) ++revision_;
}
Dictionary CyberNativeCellWorld::pixelboat_flood_result(std::size_t id) const {
    Dictionary out;
    if (!workbench_ || id>=workbench_->sample.owners.size()) return out;
    const auto& owner=workbench_->sample.owners[id];
    if (!owner.instance || !owner.flood.enabled) return out;
    const auto& state=workbench_->floods[id];
    const auto quantum=state.instance?state.quantum:(world_?world_->config().water_experiment_policy.maximum():state.quantum);
    const auto mass=state.water.mass_properties(quantum,owner.hydro.density);
    out["version"]=1;out["generation"]=static_cast<std::int64_t>(liquid_policy_session_generation_);
    out["revision"]=static_cast<std::int64_t>(state.revision);out["instance_id"]=owner.instance;
    out["mass"]=mass.mass;out["center_of_mass_local"]=sampled_vec(mass.x,mass.y);out["inertia"]=mass.inertia;
    out["added_mass"]=state.last_ingress*owner.hydro.density/quantum;
    out["removed_mass"]=state.last_discharge*owner.hydro.density/quantum;
    out["incoming_velocity"]=state.last_ingress?state.incoming_momentum/static_cast<real_t>(state.last_ingress):Vector2();
    out["incoming_velocity_estimated"]=true;
    out["quantity"]=static_cast<std::int64_t>(state.water.quantity());
    out["capacity"]=static_cast<std::int64_t>(cybersand::pixelboat::kCellCount*quantum);
    out["quantity_per_cell"]=quantum;out["compartment_columns"]=14;out["compartment_rows"]=6;
    out["grid_origin"]=Vector2(-14,-3);
    PackedInt32Array amounts;for (std::size_t c=0;c<2;++c) amounts.push_back(static_cast<std::int32_t>(state.water.quantity(c)));
    out["compartment_quantities"]=amounts;
    out["valve_mask"]=owner.flood.valve_mask;out["bilge"]=owner.flood.bilge;
    out["ingress_per_second"]=owner.flood.ingress_per_second;out["bilge_per_second"]=owner.flood.bilge_per_second;
    out["last_ingress"]=state.last_ingress;out["last_discharge"]=state.last_discharge;
    out["cumulative_ingress"]=static_cast<std::int64_t>(state.cumulative_ingress);
    out["cumulative_discharge"]=static_cast<std::int64_t>(state.cumulative_discharge);
    out["ingress_total"]=static_cast<std::int64_t>(state.cumulative_ingress);
    out["discharge_total"]=static_cast<std::int64_t>(state.cumulative_discharge);
    out["water_density"]=owner.hydro.density;
    out["dry_intakes"]=static_cast<std::int64_t>(state.dry_intakes);out["blocked_outlets"]=static_cast<std::int64_t>(state.blocked_outlets);
    out["transfer_cells_per_second"]=(static_cast<double>(state.last_ingress)-state.last_discharge)/(quantum*state.last_dt);
    PackedByteArray occupancy;occupancy.resize(cybersand::pixelboat::kCellCount);
    for (std::size_t i=0;i<state.water.cells.size();++i)
        occupancy.set(static_cast<int64_t>(i),static_cast<std::uint8_t>(state.water.cells[i]*255U/quantum));
    out["occupancy"]=occupancy;
    return out;
}
Dictionary CyberNativeCellWorld::get_pixelboat_flooding_state() const {
    Dictionary out;out["version"]=1;out["generation"]=static_cast<std::int64_t>(liquid_policy_session_generation_);
    out["tick"]=world_?static_cast<std::int64_t>(world_->completed_tick_index()):0;
    out["cell_count"]=static_cast<std::int64_t>(cybersand::pixelboat::kCellCount);
    Array owners;std::uint64_t total=0;
    if (workbench_) for (std::size_t id=1;id<workbench_->sample.owners.size();++id) {
        auto row=pixelboat_flood_result(id);if (row.is_empty()) continue;
        const auto& state=workbench_->floods[id];PackedInt32Array cells;
        for (auto q:state.water.cells) cells.push_back(q);
        row["cells"]=cells;
        PackedFloat64Array ingress,bilge;
        for (double v:state.ingress_credit) ingress.push_back(v);
        for (double v:state.bilge_credit) bilge.push_back(v);
        row["ingress_credit"]=ingress;row["bilge_credit"]=bilge;
        owners.push_back(row);total+=state.water.quantity();
    }
    out["owners"]=owners;out["quantity"]=static_cast<std::int64_t>(total);
    return out;
}
bool CyberNativeCellWorld::restore_pixelboat_flooding_value(Workbench& target,const Dictionary& saved,std::uint16_t quantum) {
    if (!quantum || pixelboat_integer(saved,"version")!=1 ||
        pixelboat_integer(saved,"cell_count")!=static_cast<std::int64_t>(cybersand::pixelboat::kCellCount) ||
        saved.get("owners",Variant()).get_type()!=Variant::ARRAY) return false;
    const Array rows=saved["owners"];
    std::size_t expected=0;
    for (std::size_t id=1;id<target.sample.owners.size();++id) {
        if (target.floods[id].revision || target.floods[id].water.quantity()) return false;
        if (target.sample.owners[id].flood.enabled) ++expected;
    }
    if (static_cast<std::size_t>(rows.size())!=expected) return false;
    // Stage all owners before changing any target authority. This is called on
    // a prepared World before adoption, paired with its exact external cells.
    auto prepared=std::make_unique<decltype(target.floods)>();
    std::array<bool,kWorkbenchBodies+1> seen{};
    std::uint64_t total=0;
    for (int row_index=0;row_index<rows.size();++row_index) {
        if (rows[row_index].get_type()!=Variant::DICTIONARY) return false;
        const Dictionary row=rows[row_index];const auto instance=pixelboat_integer(row,"instance_id");
        std::size_t id=1;while (id<target.sample.owners.size() && target.sample.owners[id].instance!=instance) ++id;
        if (id>=target.sample.owners.size() || seen[id] || !target.sample.owners[id].flood.enabled ||
            pixelboat_integer(row,"quantity_per_cell")!=quantum ||
            row.get("cells",Variant()).get_type()!=Variant::PACKED_INT32_ARRAY ||
            row.get("ingress_credit",Variant()).get_type()!=Variant::PACKED_FLOAT64_ARRAY ||
            row.get("bilge_credit",Variant()).get_type()!=Variant::PACKED_FLOAT64_ARRAY) return false;
        const PackedInt32Array cells=row["cells"];
        const PackedFloat64Array ingress=row["ingress_credit"],bilge=row["bilge_credit"];
        if (cells.size()!=static_cast<std::int64_t>(cybersand::pixelboat::kCellCount) || ingress.size()!=2 || bilge.size()!=2) return false;
        auto& state=(*prepared)[id];state.instance=instance;state.quantum=quantum;
        for (std::size_t i=0;i<state.water.cells.size();++i) {
            const auto q=cells[static_cast<std::int64_t>(i)];
            if (q<0 || q>quantum) return false;
            state.water.cells[i]=static_cast<std::uint16_t>(q);
        }
        // A coherent cell grid and ledger are insufficient if a saved loading
        // row advertises unrelated mass/COM. Verify derived properties before
        // a physical owner can adopt them at the prepared boundary.
        const auto properties=state.water.mass_properties(quantum,target.sample.owners[id].hydro.density);
        const auto near=[](double a,double b) {
            return std::isfinite(a) && std::isfinite(b) && std::abs(a-b)<=1e-6*std::max({1.,std::abs(a),std::abs(b)});
        };
        double mass=0,inertia=0,density=0;
        if (!pixelboat_number(row,"mass",0,1000000,mass) || !pixelboat_number(row,"inertia",0,100000000,inertia) ||
            !pixelboat_number(row,"water_density",0,1000000,density) ||
            !near(mass,properties.mass) || !near(inertia,properties.inertia) ||
            !near(density,target.sample.owners[id].hydro.density) ||
            pixelboat_integer(row,"quantity")!=static_cast<std::int64_t>(state.water.quantity()) ||
            row.get("center_of_mass_local",Variant()).get_type()!=Variant::VECTOR2) return false;
        const Vector2 center=row["center_of_mass_local"];
        if (!center.is_finite() || !near(center.x,properties.x) || !near(center.y,properties.y)) return false;
        total+=state.water.quantity();
        for (int c=0;c<2;++c) {
            if (!std::isfinite(ingress[c]) || !std::isfinite(bilge[c]) || ingress[c]<0 || bilge[c]<0 ||
                ingress[c]>2.*quantum || bilge[c]>2.*quantum) return false;
            state.ingress_credit[c]=ingress[c];state.bilge_credit[c]=bilge[c];
        }
        const auto revision=pixelboat_integer(row,"revision"),added=pixelboat_integer(row,"cumulative_ingress"),
            removed=pixelboat_integer(row,"cumulative_discharge");
        if (revision<0 || added<0 || removed<0 || removed>added ||
            static_cast<std::uint64_t>(added-removed)!=state.water.quantity()) return false;
        state.revision=static_cast<std::uint64_t>(revision);
        state.cumulative_ingress=static_cast<std::uint64_t>(added);
        state.cumulative_discharge=static_cast<std::uint64_t>(removed);
        seen[id]=true;
    }
    if (pixelboat_integer(saved,"quantity")<0 || static_cast<std::uint64_t>(pixelboat_integer(saved,"quantity"))!=total) return false;
    target.floods=std::move(*prepared);return true;
}
Dictionary CyberNativeCellWorld::restore_pixelboat_flooding_state(const Dictionary& saved) {
    Dictionary out;bool accepted=false;
    if (world_ && !world_->has_failed() && workbench_)
        accepted=restore_pixelboat_flooding_value(*workbench_,saved,world_->config().water_experiment_policy.maximum());
    out["accepted"]=accepted;out["refusal"]=accepted?"":"Fresh matched compartment owners and paired native checkpoint required.";
    out["generation"]=static_cast<std::int64_t>(liquid_policy_session_generation_);return out;
}
