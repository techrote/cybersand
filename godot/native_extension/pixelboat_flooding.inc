// Included inside namespace godot. Only the exclusive native owner calls
// transfers, once per semantic tick. Getters are pure copied observations.
namespace {
constexpr std::array<const char*,11> kPixelboatTransferKeys{{"legacy_ingress","legacy_discharge",
    "valve_ingress","ballast_ingress","ballast_discharge","bilge_discharge","emergency_discharge",
    "breach_ingress","breach_discharge","trim_transfer","manifold_transfer"}};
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
    const auto version=pixelboat_integer(value,"version");
    if ((version!=1 && version!=2) || value.size()!=(version==1?5:18) ||
        value.get("bilge",Variant()).get_type()!=Variant::BOOL) return false;
    const auto mask=pixelboat_integer(value,"valve_mask");
    double ingress=0,bilge=0;
    if (mask<0 || mask>7 || !pixelboat_number(value,"ingress_per_second",0,32,ingress) ||
        !pixelboat_number(value,"bilge_per_second",0,64,bilge)) return false;
    if (live && !previous.flood.enabled) return false;
    PixelboatFloodConfig config;
    config.enabled=true;config.bilge=static_cast<bool>(value["bilge"]);
    config.valve_mask=static_cast<std::int32_t>(mask);
    config.ingress_per_second=ingress;config.bilge_per_second=bilge;
    if (version==2) {
        double ax=0,ay=0,bx=0,by=0,depth=0;
        if (!pixelboat_number(value,"breach_a",0,1,config.breaches[0]) ||
            !pixelboat_number(value,"breach_b",0,1,config.breaches[1]) ||
            !pixelboat_number(value,"breach_a_x",-64,64,ax) || !pixelboat_number(value,"breach_a_y",-64,64,ay) ||
            !pixelboat_number(value,"breach_b_x",-64,64,bx) || !pixelboat_number(value,"breach_b_y",-64,64,by) ||
            !pixelboat_number(value,"tank_fill",-1,1,config.tank_fill) ||
            (config.tank_fill<0 && config.tank_fill!= -1) ||
            !pixelboat_number(value,"tank_trim",-1,1,config.tank_trim) ||
            !pixelboat_number(value,"tank_rate",0,64,config.tank_rate) ||
            !pixelboat_number(value,"depth_target",0,16384,depth) ||
            value.get("emergency_blow",Variant()).get_type()!=Variant::BOOL ||
            value.get("damage_enabled",Variant()).get_type()!=Variant::BOOL ||
            value.get("depth_hold",Variant()).get_type()!=Variant::BOOL) return false;
        config.marine=true;
        config.emergency_blow=static_cast<bool>(value["emergency_blow"]);
        config.damage_enabled=static_cast<bool>(value["damage_enabled"]);
        config.breach_points={sampled_vec(ax,ay),sampled_vec(bx,by)};
    }
    next.flood=config;
    return true;
}
void CyberNativeCellWorld::pixelboat_flooding_before_tick() {
    if (!world_ || world_->has_failed() || !workbench_ || !workbench_->valid ||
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
        // Every transfer has one authoritative external write and one exact
        // reservoir receipt. Bounded searches are shared by valves, pumps and
        // damage; no controller can claim an unavailable amount of Water.
        const auto intake=[&](std::size_t compartment,Vector2i point,std::uint32_t budget,PixelboatTransfer stream) {
            std::uint32_t transferred=0;
            budget=static_cast<std::uint32_t>(std::min<std::uint64_t>(budget,state.water.room(compartment,quantum)));
            bool wet=false;
            for (int dy=-1;dy<=1 && budget;++dy) for (int dx=-1;dx<=1 && budget;++dx) {
                const auto x=point.x+dx,y=point.y+dy;
                if (!in_bounds(x,y) || world_->transient_obstacle_at(x,y) ||
                    world_->stored_material(x,y)!=cybersand::Material::Water) continue;
                wet=true;
                const auto sample=cybersand::marine_water::observe(*world_,x,y,body.dt);
                const auto incoming=sampled_vec(sample.vx,sample.vy);
                const auto amount=world_->withdraw_water_quantity(x,y,budget);
                if (!amount) continue;
                if (state.water.receive(compartment,amount,quantum)!=amount)
                    throw std::runtime_error("Pixelboat reservoir capacity accounting failed");
                state.incoming_momentum+=incoming*static_cast<real_t>(amount);
                budget-=amount;transferred+=amount;state.last_ingress+=amount;
                state.cumulative_ingress+=amount;changed=true;
                state.transfer_ledger[stream]+=amount;
            }
            if (!wet) ++state.dry_intakes;
            return transferred;
        };
        const auto discharge=[&](std::size_t compartment,Vector2i point,std::uint32_t budget,PixelboatTransfer stream) {
            std::uint32_t transferred=0;
            budget=static_cast<std::uint32_t>(std::min<std::uint64_t>(budget,state.water.quantity(compartment)));
            bool outlet=false;
            for (int dy=-1;dy<=1 && budget;++dy) for (int dx=-1;dx<=1 && budget;++dx) {
                const auto x=point.x+dx,y=point.y+dy;
                if (!in_bounds(x,y) || world_->transient_obstacle_at(x,y)) continue;
                const auto material=world_->stored_material(x,y);
                if (material!=cybersand::Material::Empty && material!=cybersand::Material::Water) continue;
                const double outlet_vx=body.velocity.x-body.angular_velocity*(y+.5-body.com.y);
                const auto flow=static_cast<std::int16_t>(std::clamp(outlet_vx*body.dt*
                    cybersand::PressureFlowParameters::kFlowScale,-32768.,32767.));
                const auto amount=world_->deposit_water_quantity(x,y,budget,flow);
                if (!amount) continue;
                if (state.water.drain(compartment,amount)!=amount)
                    throw std::runtime_error("Pixelboat discharge quantity accounting failed");
                budget-=amount;transferred+=amount;state.last_discharge+=amount;state.cumulative_discharge+=amount;
                state.transfer_ledger[stream]+=amount;
                changed=outlet=true;
            }
            if (budget && !outlet) ++state.blocked_outlets;
            return transferred;
        };
        const bool controlled=owner.flood.marine && owner.flood.tank_fill>=0;
        const auto targets=cybersand::pixelboat::ballast_targets(owner.flood.tank_fill,owner.flood.tank_trim,quantum);
        const bool target_pending=state.water.quantity(0)!=targets[0] || state.water.quantity(1)!=targets[1];
        if (controlled && target_pending && owner.flood.tank_rate>0 && !owner.flood.bilge && !owner.flood.emergency_blow) {
            // One installed pump has one total rate budget. Re-trim existing
            // tank Water internally before exchanging only the net requested
            // inventory with World. Full exterior PF cells cannot block this
            // internal circuit or cause an artificial intake/discharge cycle.
            state.tank_credit=std::min(2.*quantum,state.tank_credit+owner.flood.tank_rate*quantum*body.dt);
            auto budget=static_cast<std::uint32_t>(state.tank_credit);
            for (std::size_t from=0;from<2 && budget;++from) {
                const std::size_t to=1U-from;
                const auto source=state.water.quantity(from),destination=state.water.quantity(to);
                if (source<=targets[from] || destination>=targets[to]) continue;
                const auto amount=static_cast<std::uint32_t>(std::min({static_cast<std::uint64_t>(budget),
                    source-targets[from],targets[to]-destination}));
                const auto moved=state.water.transfer(from,to,amount,quantum);
                state.transfer_ledger[kTrimTransfer]+=moved;
                budget-=moved;state.tank_credit-=moved;
            }
            const auto target_total=targets[0]+targets[1];
            for (std::size_t compartment=0;compartment<2 && budget;++compartment) {
                const auto total=state.water.quantity(),quantity=state.water.quantity(compartment);
                std::uint32_t moved=0;
                if (total<target_total && quantity<targets[compartment]) {
                    auto amount=static_cast<std::uint32_t>(std::min({static_cast<std::uint64_t>(budget),
                        target_total-total,targets[compartment]-quantity}));
                    const auto peer=state.water.quantity(1);
                    if (compartment==0 && peer<targets[1]) {
                        const auto need=targets[0]-quantity,other=targets[1]-peer;
                        amount=static_cast<std::uint32_t>(std::min<std::uint64_t>(amount,
                            static_cast<std::uint64_t>(budget)*need/(need+other)));
                    }
                    moved=intake(compartment,world_point(compartment==0?left-1.5:right+1.5,3.),amount,kBallastIngress);
                } else if (total>target_total && quantity>targets[compartment]) {
                    auto amount=static_cast<std::uint32_t>(std::min({static_cast<std::uint64_t>(budget),
                        total-target_total,quantity-targets[compartment]}));
                    const auto peer=state.water.quantity(1);
                    if (compartment==0 && peer>targets[1]) {
                        const auto excess=quantity-targets[0],other=peer-targets[1];
                        amount=static_cast<std::uint32_t>(std::min<std::uint64_t>(amount,
                            static_cast<std::uint64_t>(budget)*excess/(excess+other)));
                    }
                    moved=discharge(compartment,world_point(compartment==0?left-2.5:right+2.5,-9.),amount,kBallastDischarge);
                }
                budget-=moved;state.tank_credit-=moved;
            }
        } else state.tank_credit=0;
        for (std::size_t compartment=0;compartment<2;++compartment) {
            auto& credit=state.ingress_credit[compartment];
            const bool manual=(owner.flood.valve_mask&(1<<compartment))!=0;
            if (!manual) {credit=0;continue;}
            const double rate=owner.flood.ingress_per_second*.5;
            credit=std::min(2.*quantum,credit+rate*quantum*body.dt);
            const auto budget=static_cast<std::uint32_t>(credit);
            const auto point=world_point(compartment==0?left-1.5:right+1.5,3.);
            credit-=intake(compartment,point,budget,kValveIngress);
        }
        for (std::size_t compartment=0;compartment<2;++compartment) {
            auto& credit=state.bilge_credit[compartment];
            const auto quantity=state.water.quantity(compartment);
            if (!owner.flood.bilge && !owner.flood.emergency_blow) {credit=0;continue;}
            const double rate=(owner.flood.emergency_blow?64.:owner.flood.bilge_per_second)*.5;
            credit=std::min(2.*quantum,credit+rate*quantum*body.dt);
            auto budget=static_cast<std::uint32_t>(std::min<std::uint64_t>(
                static_cast<std::uint32_t>(credit),quantity));
            const auto point=world_point(compartment==0?left-2.5:right+2.5,-9.);
            credit-=discharge(compartment,point,budget,owner.flood.emergency_blow?kEmergencyDischarge:kBilgeDischarge);
        }
        if (owner.flood.marine) for (std::size_t compartment=0;compartment<2;++compartment) {
            auto& credit=state.breach_credit[compartment];
            if (owner.flood.breaches[compartment]<=0) {credit=0;continue;}
            const auto local=owner.flood.breach_points[compartment];
            const auto point=world_point(local.x,local.y);
            // A body mask, solid boundary or unavailable coordinate closes
            // this exact aperture. Unknown exterior pressure is not air:
            // neither direction may bypass the obstruction via nearby cells.
            if (!in_bounds(point.x,point.y) ||
                !cybersand::marine_water::observe(*world_,point.x,point.y,body.dt).known) {
                credit=0;
                continue;
            }
            // Vertical free-surface head is measured through contiguous real
            // Water, with a finite sixteen-cell ceiling. A dry breach cannot
            // draw sea Water merely because another part of the hull is wet.
            double external_head=0;
            for (int depth=0;depth<16;++depth) {
                if (!in_bounds(point.x,point.y-depth) || world_->transient_obstacle_at(point.x,point.y-depth) ||
                    world_->stored_material(point.x,point.y-depth)!=cybersand::Material::Water) break;
                const double occupied=cybersand::marine_water::observe(*world_,point.x,point.y-depth,body.dt).wet;
                // A partial cell inside a continuous Water column is not an
                // observed free surface. Integrate its actual fraction and
                // keep looking; only a real dry/unknown boundary ends head.
                if (occupied<=0.) break;
                external_head+=occupied;
            }
            const double internal_head=state.water.head_at(compartment,local.x,local.y,
                std::sin(body.rotation),std::cos(body.rotation),quantum);
            const double rate=cybersand::pixelboat::breach_rate(owner.flood.breaches[compartment],external_head-internal_head);
            if (rate*credit<0) credit=0;
            credit=std::clamp(credit+rate*quantum*body.dt,-2.*quantum,2.*quantum);
            if (credit>=1 && external_head>0) credit-=intake(compartment,point,static_cast<std::uint32_t>(credit),kBreachIngress);
            else if (credit<= -1) credit+=discharge(compartment,point,static_cast<std::uint32_t>(-credit),kBreachDischarge);
        }
        // Bit 2 opens the independent internal equalization manifold. Its
        // metered pump transfers only between the two existing local owners;
        // ingress/discharge counters and external World revision are unchanged.
        if ((owner.flood.valve_mask&4)!=0) {
            const auto budget=static_cast<std::uint32_t>(std::clamp(12.*quantum*body.dt,0.,static_cast<double>(quantum)));
            state.transfer_ledger[kManifoldTransfer]+=state.water.equalize(quantum,budget);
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
    out["marine"]=owner.flood.marine;
    out["breach_a"]=owner.flood.breaches[0];out["breach_b"]=owner.flood.breaches[1];
    out["tank_fill"]=owner.flood.tank_fill;out["tank_trim"]=owner.flood.tank_trim;
    out["tank_rate"]=owner.flood.tank_rate;out["emergency_blow"]=owner.flood.emergency_blow;
    out["tank_actual_fill"]=static_cast<double>(state.water.quantity())/(cybersand::pixelboat::kCellCount*quantum);
    out["ingress_per_second"]=owner.flood.ingress_per_second;out["bilge_per_second"]=owner.flood.bilge_per_second;
    out["last_ingress"]=state.last_ingress;out["last_discharge"]=state.last_discharge;
    out["cumulative_ingress"]=static_cast<std::int64_t>(state.cumulative_ingress);
    out["cumulative_discharge"]=static_cast<std::int64_t>(state.cumulative_discharge);
    out["ingress_total"]=static_cast<std::int64_t>(state.cumulative_ingress);
    out["discharge_total"]=static_cast<std::int64_t>(state.cumulative_discharge);
    static_assert(kPixelboatTransferKeys.size()==kPixelboatTransferCount);
    Dictionary ledger;ledger["version"]=1;
    for (std::size_t i=0;i<kPixelboatTransferKeys.size();++i)
        ledger[kPixelboatTransferKeys[i]]=static_cast<std::int64_t>(state.transfer_ledger[i]);
    out["transfer_ledger"]=ledger;
    out["tank_credit"]=state.tank_credit;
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
        PackedFloat64Array ingress,bilge,breach;
        for (double v:state.ingress_credit) ingress.push_back(v);
        for (double v:state.bilge_credit) bilge.push_back(v);
        for (double v:state.breach_credit) breach.push_back(v);
        row["ingress_credit"]=ingress;row["bilge_credit"]=bilge;
        row["breach_credit"]=breach;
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
        // Version-1 Wave voyages have no damage-flow credit. New voyages keep
        // the fractional demand, including its direction, at the same paused
        // native boundary as the exact compartment cells.
        if (row.has("breach_credit")) {
            if (row["breach_credit"].get_type()!=Variant::PACKED_FLOAT64_ARRAY) return false;
            const PackedFloat64Array breach=row["breach_credit"];
            if (breach.size()!=2) return false;
            for (int c=0;c<2;++c) {
                if (!std::isfinite(breach[c]) || std::abs(breach[c])>2.*quantum) return false;
                state.breach_credit[c]=breach[c];
            }
        }
        const auto revision=pixelboat_integer(row,"revision"),added=pixelboat_integer(row,"cumulative_ingress"),
            removed=pixelboat_integer(row,"cumulative_discharge");
        if (revision<0 || added<0 || removed<0 || removed>added ||
            static_cast<std::uint64_t>(added-removed)!=state.water.quantity()) return false;
        state.revision=static_cast<std::uint64_t>(revision);
        state.cumulative_ingress=static_cast<std::uint64_t>(added);
        state.cumulative_discharge=static_cast<std::uint64_t>(removed);
        if (row.has("tank_credit") && !pixelboat_number(row,"tank_credit",0,2.*quantum,state.tank_credit)) return false;
        if (row.has("transfer_ledger")) {
            if (row["transfer_ledger"].get_type()!=Variant::DICTIONARY) return false;
            const Dictionary ledger=row["transfer_ledger"];
            if (pixelboat_integer(ledger,"version")!=1 || ledger.size()!=static_cast<std::int64_t>(kPixelboatTransferKeys.size()+1U)) return false;
            for (std::size_t i=0;i<kPixelboatTransferKeys.size();++i) {
                const auto count=pixelboat_integer(ledger,kPixelboatTransferKeys[i]);
                if (count<0) return false;
                state.transfer_ledger[i]=static_cast<std::uint64_t>(count);
            }
            // Subtraction avoids accepting an overflowing sum of individually
            // valid counters. Internal circuits never enter the external sum.
            auto remaining_in=state.cumulative_ingress,remaining_out=state.cumulative_discharge;
            for (auto stream:{kLegacyIngress,kValveIngress,kBallastIngress,kBreachIngress}) {
                if (state.transfer_ledger[stream]>remaining_in) return false;
                remaining_in-=state.transfer_ledger[stream];
            }
            for (auto stream:{kLegacyDischarge,kBallastDischarge,kBilgeDischarge,kEmergencyDischarge,kBreachDischarge}) {
                if (state.transfer_ledger[stream]>remaining_out) return false;
                remaining_out-=state.transfer_ledger[stream];
            }
            if (remaining_in || remaining_out) return false;
        } else {
            // An old voyage never claimed a per-mechanism history. Preserve
            // its exact known totals as legacy custody instead of inventing
            // a retrospective split between pumps and breaches.
            state.transfer_ledger[kLegacyIngress]=state.cumulative_ingress;
            state.transfer_ledger[kLegacyDischarge]=state.cumulative_discharge;
        }
        seen[id]=true;
    }
    if (pixelboat_integer(saved,"quantity")<0 || static_cast<std::uint64_t>(pixelboat_integer(saved,"quantity"))!=total) return false;
    target.floods=std::move(*prepared);return true;
}
Dictionary CyberNativeCellWorld::restore_pixelboat_flooding_state(const Dictionary& saved) {
    Dictionary out;bool accepted=false;
    // An isolated value cannot authorize foreign material inventory. Nonzero
    // reservoirs restore only through the paired private World transaction.
    // The public path retains exact dry initialization, with no ledger rewrite.
    if (world_ && !world_->has_failed() && workbench_ && !mechanical_.bound &&
        !shard_lab_.is_valid() && !object_shard_m5_ &&
        world_->tick_index()==world_->completed_tick_index() &&
        pixelboat_integer(saved,"quantity")==0 && saved==get_pixelboat_flooding_state())
        accepted=restore_pixelboat_flooding_value(*workbench_,saved,world_->config().water_experiment_policy.maximum());
    out["accepted"]=accepted;out["refusal"]=accepted?"":"Direct flooding restore requires an exact dry state; nonzero inventory requires its paired native checkpoint and exclusive owner.";
    out["generation"]=static_cast<std::int64_t>(liquid_policy_session_generation_);return out;
}
