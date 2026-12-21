// PIXELBOATS-001: value-only, read-only water observations for an opted-in
// ordinary Workbench physical owner. This does not create a second water state.
Dictionary CyberNativeCellWorld::workbench_hydromechanics(std::size_t id, const HullJob* job) const {
    // The dedicated MechanicalTerrain owner retains the qualified tank-v1
    // observation and quadrature contract (771226f295f8da89fc684d952dd79e2947ed6698).
    // Pump/Unweight change vehicle loading, never this displaced-fluid gravity.
    // Ordinary Workbench boats use the CP13 adapter below in the same World.
    if (mechanical_terrain_ != nullptr && !workbench_->tracked_terrain) {
        const auto& owner=workbench_->sample.owners[id];
        if (!owner.hydro.enabled) return {};
        const auto& body=current_bodies_[owner.first];
        using cybersand::hydro::Vec;
        using cybersand::gcr::length;
        struct Fluid { double wet=0; Vec velocity{}; };
        struct Row { double left=0, right=0; Fluid a{}, b{}; bool valid=false; };
        constexpr int maximum_rows=192;
        std::array<Row,maximum_rows> rows{};
        const auto fluid=[&](int x,int y) -> Fluid {
            if (!in_bounds(x,y) || world_->transient_obstacle_at(x,y) ||
                world_->stored_material(x,y)!=cybersand::Material::Water) return {};
            const double maximum=world_->config().water_experiment_policy.maximum();
            const double mass=world_->stored_state_a(x,y);
            Fluid result;
            result.wet=world_->whole_cell_water_enabled() ? 1. : std::clamp(mass/maximum,0.,1.);
            if (world_->wave_flow_enabled()) {
                const double flux=.5*(static_cast<double>(world_->wave_flow_flux(x-1,y))+world_->wave_flow_flux(x,y));
                const double velocity=flux/4096./std::max(1.,std::min(mass,maximum))*
                    world_->config().wave_flow.substeps/body.dt;
                // Retained flux is a flow proxy, not a new conserved velocity field.
                result.velocity.x=std::clamp(velocity,-2./body.dt,2./body.dt);
            } else if (world_->inertial_family(cybersand::Material::Water)) {
                const auto value=world_->inertial_cell(x,y);
                if (value.available) result.velocity={value.vx/(16.*body.dt),value.vy/(16.*body.dt)};
            }
            return result;
        };
        const auto blend=[](Fluid a,Fluid b,double t) {
            t=std::clamp(t,0.,1.);
            return Fluid{a.wet+(b.wet-a.wet)*t,a.velocity*(1.-t)+b.velocity*t};
        };
        double low_y=1e9,high_y=-1e9;
        for (int proxy=owner.first;proxy<owner.first+owner.count;++proxy) {
            const auto& shape=current_bodies_[proxy];
            const double span=std::abs(std::sin(shape.rotation))*shape.half_size.x+
                std::abs(std::cos(shape.rotation))*shape.half_size.y;
            low_y=std::min(low_y,shape.center.y-span);
            high_y=std::max(high_y,shape.center.y+span);
        }
        const int first_y=static_cast<int>(std::floor(low_y))-2;
        const int row_count=static_cast<int>(std::ceil(high_y))-first_y+3;
        if (row_count<1 || row_count>maximum_rows) return {};
        // Reconstruct the water displaced by the masked solid from water beside its
        // exact compound silhouette. We interpolate the two exterior row gauges;
        // no water is read from hidden/retained overlap cells, and no cavity air is
        // converted into water volume. A wall/foreign mask at a gauge is dry/unknown.
        // This bounded cross-section approximation is deliberately not a pressure
        // solver and does not confer trapped-air/flooded-cargo mechanics.
        for (int row=0;row<row_count;++row) {
            const int y=first_y+row;
            const double line=y+.5;
            double left=1e9,right=-1e9;
            for (int proxy=owner.first;proxy<owner.first+owner.count;++proxy) {
                const auto& shape=current_bodies_[proxy];
                const double c=std::cos(shape.rotation),s=std::sin(shape.rotation);
                const double hx=shape.half_size.x,hy=shape.half_size.y;
                const std::array<Vec,4> corners{{
                    {shape.center.x-c*hx+s*hy,shape.center.y-s*hx-c*hy},
                    {shape.center.x+c*hx+s*hy,shape.center.y+s*hx-c*hy},
                    {shape.center.x+c*hx-s*hy,shape.center.y+s*hx+c*hy},
                    {shape.center.x-c*hx-s*hy,shape.center.y-s*hx+c*hy}}};
                for (int edge=0;edge<4;++edge) {
                    const auto a=corners[edge],b=corners[(edge+1)%4];
                    if (a.y==b.y || line<std::min(a.y,b.y) || line>=std::max(a.y,b.y)) continue;
                    const double x=a.x+(line-a.y)/(b.y-a.y)*(b.x-a.x);
                    left=std::min(left,x); right=std::max(right,x);
                }
            }
            // The outer rows extend the nearest real silhouette for smooth
            // subcell quadrature at its top/bottom. They never add volume samples.
            if (!(left<right)) continue;
            auto& value=rows[row];
            value.left=std::floor(left)-1.; value.right=std::ceil(right)+1.; value.valid=true;
            value.a=fluid(static_cast<int>(value.left),y);
            value.b=fluid(static_cast<int>(value.right),y);
        }
        for (int row=0;row<row_count;++row) if (!rows[row].valid) {
            int nearest=-1;
            for (int distance=1;distance<=3;++distance) {
                if (row-distance>=0 && rows[row-distance].valid) { nearest=row-distance; break; }
                if (row+distance<row_count && rows[row+distance].valid) { nearest=row+distance; break; }
            }
            if (nearest>=0) {
                rows[row].left=rows[nearest].left; rows[row].right=rows[nearest].right;
                rows[row].a=fluid(static_cast<int>(rows[row].left),first_y+row);
                rows[row].b=fluid(static_cast<int>(rows[row].right),first_y+row);
                rows[row].valid=true;
            }
        }
        const auto at_row=[&](int index,double x) -> Fluid {
            if (index<0 || index>=row_count || !rows[index].valid) return {};
            const auto& row=rows[index];
            return blend(row.a,row.b,(x-row.left)/std::max(1.,row.right-row.left));
        };
        const auto reconstructed=[&](Vec point) -> Fluid {
            const double local=point.y-.5-first_y;
            const int index=static_cast<int>(std::floor(local));
            return blend(at_row(index,point.x),at_row(index+1,point.x),local-index);
        };
        const auto own_shape=[&](Vec point) {
            for (int proxy=owner.first;proxy<owner.first+owner.count;++proxy) {
                const auto& shape=current_bodies_[proxy];
                const double c=std::cos(shape.rotation),s=std::sin(shape.rotation);
                const Vec offset{point.x-shape.center.x,point.y-shape.center.y};
                if (std::abs(c*offset.x+s*offset.y)<shape.half_size.x-1e-5 &&
                    std::abs(-s*offset.x+c*offset.y)<shape.half_size.y-1e-5) return true;
            }
            return false;
        };
        cybersand::hydro::Accumulator accumulation{owner.hydro,
            {{body.com.x,body.com.y},{body.velocity.x,body.velocity.y},body.angular_velocity,
             body.mass,body.inertia,156.0,body.dt}};
        for (int proxy=owner.first;proxy<owner.first+owner.count;++proxy) {
            const auto& shape=current_bodies_[proxy];
            const double c=std::cos(shape.rotation),s=std::sin(shape.rotation);
            const double width=shape.half_size.x*2.,height=shape.half_size.y*2.;
            const auto transform=[&](double x,double y) {
                return Vec{shape.center.x+c*x-s*y,shape.center.y+s*x+c*y};
            };
            // At most 64x64 midpoint volume nodes per rectangle, with exact area
            // weights. Rotation moves the quadrature continuously through the
            // reconstructed waterline; force is not tied to a binary pixel count.
            const int columns=std::max(1,static_cast<int>(std::ceil(width/2.)));
            const int lines=std::max(1,static_cast<int>(std::ceil(height/2.)));
            const double dx=width/columns,dy=height/lines;
            for (int y=0;y<lines;++y) for (int x=0;x<columns;++x) {
                const auto point=transform(-width*.5+(x+.5)*dx,-height*.5+(y+.5)*dy);
                accumulation.volume(point,dx*dy,reconstructed(point).wet);
            }
            for (int face=0;face<4;++face) {
                const bool vertical=face%2==1;
                const double extent=vertical?height:width;
                const int count=std::max(1,static_cast<int>(std::ceil(extent/2.)));
                const double stride=extent/count;
                const Vec local_normal=face==0?Vec{0,-1}:face==1?Vec{1,0}:face==2?Vec{0,1}:Vec{-1,0};
                const Vec normal{c*local_normal.x-s*local_normal.y,s*local_normal.x+c*local_normal.y};
                for (int sample=0;sample<count;++sample) {
                    const double along=-extent*.5+(sample+.5)*stride;
                    const auto point=vertical?transform(local_normal.x*width*.5,along):transform(along,local_normal.y*height*.5);
                    // Shared internal seams do not become duplicate wet surfaces.
                    if (own_shape(point+normal*.05)) continue;
                    const auto wet=reconstructed(point+normal*.5);
                    accumulation.surface(point,normal,stride,wet.wet,wet.velocity);
                }
            }
        }
        const auto result=accumulation.finish();
        const double c=std::cos(body.rotation),s=std::sin(body.rotation);
        const Vec probe{body.com.x+c*owner.hydro_probe.x-s*owner.hydro_probe.y,
                        body.com.y+s*owner.hydro_probe.x+c*owner.hydro_probe.y};
        double propulsor=0.;
        // Probe actual nearby Water, never reconstructed water inside the hull.
        // A finite blade footprint tolerates the cell boundary without permitting
        // air thrust. Its copied response expires on the main-thread controller.
        for (int y=-1;y<=1;++y) for (int x=-1;x<=1;++x)
            propulsor+=fluid(static_cast<int>(std::floor(probe.x))+x,static_cast<int>(std::floor(probe.y))+y).wet/9.;
        propulsor=std::clamp(propulsor,0.,1.);
        Dictionary value;
        value["version"]=1; value["model"]="displaced-volume/wet-surface-v1";
        value["fluid_gravity"]=156.0; // Pump changes vehicle loading, not water.
        value["impulse"]=sampled_vec(result.impulse.x,result.impulse.y); value["torque"]=result.torque;
        value["buoyancy_impulse"]=sampled_vec(result.buoyancy.x,result.buoyancy.y);
        value["resistance_impulse"]=sampled_vec(result.resistance.x,result.resistance.y);
        value["buoyancy_torque"]=result.buoyancy_torque; value["resistance_torque"]=result.resistance_torque;
        value["wet_area"]=result.wet_area; value["area"]=result.area; value["wetted_surface"]=result.wetted_surface;
        value["mean_flow"]=sampled_vec(result.flow.x,result.flow.y); value["propulsor_wetness"]=propulsor;
        value["resistance_scale"]=result.resistance_scale; value["capacity_scale"]=result.capacity_scale;
        value["volume_samples"]=static_cast<std::int64_t>(result.volume_samples);
        value["surface_samples"]=static_cast<std::int64_t>(result.surface_samples);
        value["sample_rows"]=row_count;
        return value;
    }
    const auto& owner=workbench_->sample.owners[id];
    if (!owner.hydro.enabled) return {};
    const auto [result, low_forward, high_forward, low_down, high_down, propulsor,
        propulsor_flow, row_count, unknown_gauges, one_sided_rows, narrow_cavity_gauges,
        submerged_support_enclosure] = job ? job->output[id] :
        sample_hull(*world_, extent_.x, extent_.y, id, owner, current_bodies_, workbench_->sample.owner_of);
    if (!row_count) return {};
    constexpr int maximum_rows = 192;
    Dictionary value;
    const auto water_solver=cybersand::marine_water::solver(*world_);
    value["water_adapter_version"]=1;
    value["water_solver"]=cybersand::marine_water::name(*world_);
    value["water_flow_semantics"]=cybersand::marine_water::flow_semantics(water_solver);
    value["pressure_force_semantics"]="displaced-volume-buoyancy; no-derived-pressure-head-force";
    value["version"]=1;
    value["model"]=owner.hydro.model_version==2 ? "displaced-volume/maritime-v2" : "displaced-volume/wet-surface-v1";
    value["impulse"]=sampled_vec(result.impulse.x,result.impulse.y); value["torque"]=result.torque;
    value["buoyancy_impulse"]=sampled_vec(result.buoyancy.x,result.buoyancy.y);
    value["resistance_impulse"]=sampled_vec(result.resistance.x,result.resistance.y);
    value["planing_impulse"]=sampled_vec(result.planing_impulse.x,result.planing_impulse.y);
    value["planing_torque"]=result.planing_torque;
    value["planing_coefficient"]=owner.hydro.planing;
    value["entry_impulse"]=sampled_vec(result.entry_impulse.x,result.entry_impulse.y);
    value["entry_torque"]=result.entry_torque;
    value["wave_resistance_impulse"]=sampled_vec(result.wave_impulse.x,result.wave_impulse.y);
    value["center_of_buoyancy"]=sampled_vec(result.center_of_buoyancy.x,result.center_of_buoyancy.y);
    value["immersion"]=result.immersion;
    value["hull_length"]=high_forward-low_forward; value["hull_depth"]=high_down-low_down;
    value["froude_number"]=result.froude_number;
    value["sampled_water_work"]=result.water_work;
    value["resistance_energy_change"]=result.resistance_energy_change;
    value["resistance_dissipation"]=result.dissipated_energy;
    value["buoyancy_torque"]=result.buoyancy_torque; value["resistance_torque"]=result.resistance_torque;
    value["wet_area"]=result.wet_area; value["area"]=result.area; value["wetted_surface"]=result.wetted_surface;
    value["mean_flow"]=sampled_vec(result.flow.x,result.flow.y); value["propulsor_wetness"]=propulsor;
    value["propulsor_flow"]=sampled_vec(propulsor_flow.x,propulsor_flow.y);
    value["resistance_scale"]=result.resistance_scale; value["capacity_scale"]=result.capacity_scale;
    value["volume_samples"]=static_cast<std::int64_t>(result.volume_samples);
    value["surface_samples"]=static_cast<std::int64_t>(result.surface_samples);
    value["sample_rows"]=row_count;
    value["unknown_gauges"]=static_cast<std::int64_t>(unknown_gauges);
    value["one_sided_rows"]=static_cast<std::int64_t>(one_sided_rows);
    value["narrow_cavity_gauges"]=static_cast<std::int64_t>(narrow_cavity_gauges);
    value["submerged_support_enclosure"]=submerged_support_enclosure;
    value["water_support_policy"]=owner.hydro.model_version==2 ?
        "bilateral-exterior/submerged-observed-depletion-v2" : "bilateral-exterior-v1";
    value["volume_integration"]="exact-bilinear-row-polygon-moments";
    value["volume_piece_capacity"]=8*maximum_rows*5;
    return value;
}

// Pure numeric half of the existing CP13 adapter. No RIDs, scene state or
// Godot API. Both callers use exactly the same integration and gauge order.
CyberNativeCellWorld::HullResult CyberNativeCellWorld::sample_hull(
        const cybersand::World& world, int width, int height, std::size_t id,
        const WorkbenchBody& owner, std::span<const BodyState> bodies,
        std::span<const std::uint16_t> owner_of) {
    const auto in_bounds = [=](int x, int y) { return x >= 0 && x < width && y >= 0 && y < height; };
    const auto& body=bodies[owner.first];
    using cybersand::hydro::Vec;
    using cybersand::gcr::length;
    struct Fluid { double wet=0; Vec velocity{}; bool known=false; };
    struct Row { double left=0, right=0; Fluid a{}, b{}; bool valid=false; };
    struct ShapeGeometry { double c=1.,s=0.; std::array<Vec,4> corners{}; };
    constexpr int maximum_rows=192;
    std::array<Row,maximum_rows> rows{};
    std::array<ShapeGeometry,8> shapes{};
    unsigned unknown_gauges=0,one_sided_rows=0,narrow_cavity_gauges=0;
    bool submerged_support_enclosure=false;
    const auto fluid=[&](int x,int y) -> Fluid {
        if (!in_bounds(x,y)) return {};
        const auto observed=cybersand::marine_water::observe(world,x,y,body.dt);
        return {observed.wet,{observed.vx,observed.vy},observed.known};
    };
    const auto blend=[](Fluid a,Fluid b,double t) {
        t=std::clamp(t,0.,1.);
        return Fluid{a.wet+(b.wet-a.wet)*t,
            cybersand::hydro::blend_water_velocity(a.velocity,a.wet,b.velocity,b.wet,t),a.known||b.known};
    };
    const auto water_or_empty=[&](int x,int y) {
        if (!in_bounds(x,y) || world.transient_obstacle_at(x,y)) return false;
        const auto material=world.stored_material(x,y);
        return material==cybersand::Material::Water || material==cybersand::Material::Empty;
    };
    const auto own_solid_boundary=[&](int x,int y) {
        if (!in_bounds(x,y)) return false;
        const auto obstacle=world.transient_obstacle_at(x,y);
        return obstacle>0 && obstacle<owner_of.size() &&
            owner_of[obstacle]==id;
    };
    const auto cavity_gauge=[&](Fluid nearest,int x,int y,int outward,double span) -> Fluid {
        if (!submerged_support_enclosure || !nearest.known || nearest.wet>=1. || !water_or_empty(x,y))
            return nearest;
        // A submerged moving mask can leave a narrow depleted wake. Bilateral
        // interpolation otherwise extends that local deficit across half a
        // long hull. Actual Water must enclose the strip vertically. The same
        // three-cell outboard stencil supplies a measured occupancy envelope;
        // it need not contain a completely full cell. Broad uniform partial
        // partial fields, surface air, foreign liquids, walls and other rigid
        // masks keep their original meaning. Every partial deficit is retained.
        for (const int direction:std::array<int,2>{-1,1}) {
            bool enclosed=false;
            for (int distance=1;distance<=8;++distance) {
                const int probe_y=y+direction*distance;
                const auto observed=fluid(x,probe_y);
                if (!observed.known) {
                    // Once ambient Water is observed above the entire hull,
                    // its own solid overhang can close the local pocket. Only
                    // owner identity is inspected; retained masked Water is
                    // never read, and foreign obstructions remain unknown.
                    enclosed=own_solid_boundary(x,probe_y);
                    break;
                }
                if (observed.wet>0.) { enclosed=true; break; }
                if (!water_or_empty(x,probe_y)) break;
            }
            if (!enclosed) return nearest;
        }
        double observed_sum=nearest.wet,observed_maximum=nearest.wet;
        unsigned observed_count=1;
        Vec observed_flow=nearest.velocity*nearest.wet;
        double observed_weight=nearest.wet;
        for (int distance=1;distance<=3;++distance) {
            const int probe_x=x+outward*distance;
            const auto observed=fluid(probe_x,y);
            if (!observed.known || !water_or_empty(probe_x,y)) break;
            observed_flow=observed_flow+observed.velocity*observed.wet;
            observed_weight+=observed.wet;
            observed_sum+=observed.wet;
            observed_maximum=std::max(observed_maximum,observed.wet);
            ++observed_count;
        }
        // D=sum(R-wet) is the actual missing width relative to the largest
        // observed occupancy R, not an assumed full-water reference. With
        // k=min(2/span,1/N), R-kD=(1-kN)R+k*sum(wet) is a convex combination.
        // Both coefficients are nonnegative even for a short hull. Increasing
        // any observed fraction, including the maximum or nearest gauge, can
        // never reduce support; uniform partial fields are exactly unchanged.
        const double weight=std::min(2./std::max(1.,span),1./observed_count);
        const double support=std::max(nearest.wet,
            (1.-weight*observed_count)*observed_maximum+weight*observed_sum);
        if (!(support>nearest.wet) || !(observed_weight>0.)) return nearest;
        ++narrow_cavity_gauges;
        return {support,observed_flow*(1./observed_weight),true};
    };
    const auto observe=[&](Row& row,int y) {
        row.a=fluid(static_cast<int>(row.left),y);
        row.b=fluid(static_cast<int>(row.right),y);
        unknown_gauges+=static_cast<unsigned>(!row.a.known)+static_cast<unsigned>(!row.b.known);
        if (row.a.known && row.b.known) {
            row.a=cavity_gauge(row.a,static_cast<int>(row.left),y,-1,row.right-row.left);
            row.b=cavity_gauge(row.b,static_cast<int>(row.right),y, 1,row.right-row.left);
        }
        if (row.a.known!=row.b.known) {
            ++one_sided_rows;
            // Bounded one-sided hydrostatic estimate. Never search through a
            // blocking wall or invent support when both gauges are obscured.
            if (row.a.known) row.b=row.a; else row.a=row.b;
        }
    };
    double low_x=1e9,high_x=-1e9,low_y=1e9,high_y=-1e9;
    double low_forward=1e9,high_forward=-1e9,low_down=1e9,high_down=-1e9;
    const Vec forward{std::cos(body.rotation),std::sin(body.rotation)};
    const Vec down{-forward.y,forward.x};
    for (int proxy=owner.first;proxy<owner.first+owner.count;++proxy) {
        const auto& shape=bodies[proxy];
        auto& prepared=shapes[proxy-owner.first];
        prepared.c=std::cos(shape.rotation); prepared.s=std::sin(shape.rotation);
        const double c=prepared.c,s=prepared.s,hx=shape.half_size.x,hy=shape.half_size.y;
        prepared.corners={{{shape.center.x-c*hx+s*hy,shape.center.y-s*hx-c*hy},
            {shape.center.x+c*hx+s*hy,shape.center.y+s*hx-c*hy},
            {shape.center.x+c*hx-s*hy,shape.center.y+s*hx+c*hy},
            {shape.center.x-c*hx-s*hy,shape.center.y-s*hx+c*hy}}};
        for (const auto& corner:prepared.corners) {
            low_x=std::min(low_x,corner.x); high_x=std::max(high_x,corner.x);
        }
        const double span=std::abs(s)*shape.half_size.x+std::abs(c)*shape.half_size.y;
        low_y=std::min(low_y,shape.center.y-span);
        high_y=std::max(high_y,shape.center.y+span);
        const double angle=shape.rotation-body.rotation;
        const double along=std::abs(std::cos(angle))*shape.half_size.x+
            std::abs(std::sin(angle))*shape.half_size.y;
        const double across=std::abs(std::sin(angle))*shape.half_size.x+
            std::abs(std::cos(angle))*shape.half_size.y;
        const Vec offset{shape.center.x-body.com.x,shape.center.y-body.com.y};
        const double x=cybersand::gcr::dot(offset,forward),y=cybersand::gcr::dot(offset,down);
        low_forward=std::min(low_forward,x-along); high_forward=std::max(high_forward,x+along);
        low_down=std::min(low_down,y-across); high_down=std::max(high_down,y+across);
    }
    const int first_y=static_cast<int>(std::floor(low_y))-2;
    const int row_count=static_cast<int>(std::ceil(high_y))-first_y+3;
    if (row_count<1 || row_count>maximum_rows) return {};
    if (owner.hydro.model_version==2) {
        // Enclosed wake reconstruction is a submerged-body approximation.
        // Surface-piercing hulls retain the original free-surface field. Eight
        // consecutive actual Water observations above the global silhouette
        // at both sides and its middle provide bounded ambient-head evidence;
        // no authored waterline, absolute depth, hidden cell or vessel ID is used.
        submerged_support_enclosure=true;
        const int top=static_cast<int>(std::floor(low_y))-1;
        const int left=static_cast<int>(std::floor(low_x))-1;
        const int right=static_cast<int>(std::ceil(high_x))+1;
        if (right-left+1>256) submerged_support_enclosure=false;
        // Check the complete bounded top row too: three deep head columns
        // alone could miss a narrow free-surface trough between those columns.
        for (int x=left;submerged_support_enclosure && x<=right;++x) {
            const auto observed=fluid(x,top);
            if (!observed.known || !(observed.wet>0.)) submerged_support_enclosure=false;
        }
        for (const int x:std::array<int,3>{left,
            static_cast<int>(std::floor((low_x+high_x)*.5)),right}) {
            if (!submerged_support_enclosure) break;
            for (int offset=0;offset<8;++offset) {
                const auto observed=fluid(x,top-offset);
                if (!observed.known || !(observed.wet>0.)) { submerged_support_enclosure=false; break; }
            }
            if (!submerged_support_enclosure) break;
        }
    }
    // Reconstruct the water displaced by the masked solid from water beside its
    // exact compound silhouette. We interpolate the two exterior row gauges;
    // no water is read from hidden/retained overlap cells. V2 bounds the spatial
    // influence of independently observed enclosed depleted strips, retaining a
    // finite missing-support contribution. Blocked gauges carry confidence;
    // one visible side supplies the estimate when the other side is obscured.
    // This bounded cross-section approximation is deliberately not a pressure
    // solver and does not confer trapped-air/flooded-cargo mechanics.
    for (int row=0;row<row_count;++row) {
        const int y=first_y+row;
        const double line=y+.5;
        double left=1e9,right=-1e9;
        for (int proxy=owner.first;proxy<owner.first+owner.count;++proxy) {
            // These corners are immutable for the entire read-only sample.
            // Reuse their exact construction rather than repeat trigonometry
            // and transforms for every one of up to 192 Water gauge rows.
            const auto& corners=shapes[proxy-owner.first].corners;
            for (int edge=0;edge<4;++edge) {
                const auto a=corners[edge],b=corners[(edge+1)%4];
                if (a.y==b.y || line<std::min(a.y,b.y) || line>=std::max(a.y,b.y)) continue;
                const double x=a.x+(line-a.y)/(b.y-a.y)*(b.x-a.x);
                left=std::min(left,x); right=std::max(right,x);
            }
        }
        // The outer rows extend the nearest real silhouette for smooth
        // subcell quadrature at its top/bottom. They never add volume samples.
        if (!(left<right)) continue;
        auto& value=rows[row];
        value.left=std::floor(left)-1.; value.right=std::ceil(right)+1.; value.valid=true;
        observe(value,y);
    }
    for (int row=0;row<row_count;++row) if (!rows[row].valid) {
        int nearest=-1;
        for (int distance=1;distance<=3;++distance) {
            if (row-distance>=0 && rows[row-distance].valid) { nearest=row-distance; break; }
            if (row+distance<row_count && rows[row+distance].valid) { nearest=row+distance; break; }
        }
        if (nearest>=0) {
            rows[row].left=rows[nearest].left; rows[row].right=rows[nearest].right;
            observe(rows[row],first_y+row);
            rows[row].valid=true;
        }
    }
    const auto at_row=[&](int index,double x) -> Fluid {
        if (index<0 || index>=row_count || !rows[index].valid) return {};
        const auto& row=rows[index];
        return blend(row.a,row.b,(x-row.left)/std::max(1.,row.right-row.left));
    };
    const auto reconstructed=[&](Vec point) -> Fluid {
        const double local=point.y-.5-first_y;
        const int index=static_cast<int>(std::floor(local));
        return blend(at_row(index,point.x),at_row(index+1,point.x),local-index);
    };
    const auto own_shape=[&](Vec point) {
        for (int proxy=owner.first;proxy<owner.first+owner.count;++proxy) {
            const auto& shape=bodies[proxy];
            const auto& prepared=shapes[proxy-owner.first];
            const double c=prepared.c,s=prepared.s;
            const Vec offset{point.x-shape.center.x,point.y-shape.center.y};
            if (std::abs(c*offset.x+s*offset.y)<shape.half_size.x-1e-5 &&
                std::abs(-s*offset.x+c*offset.y)<shape.half_size.y-1e-5) return true;
        }
        return false;
    };
    cybersand::hydro::Accumulator accumulation{owner.hydro,
        {{body.com.x,body.com.y},{body.velocity.x,body.velocity.y},body.angular_velocity,
         body.mass,body.inertia,owner.gravity,body.dt,body.rotation,
         high_forward-low_forward,high_down-low_down}};
    for (int proxy=owner.first;proxy<owner.first+owner.count;++proxy) {
        const auto& shape=bodies[proxy];
        const auto& prepared=shapes[proxy-owner.first];
        const double c=prepared.c,s=prepared.s;
        const double width=shape.half_size.x*2.,height=shape.half_size.y*2.;
        const auto transform=[&](double x,double y) {
            return Vec{shape.center.x+c*x-s*y,shape.center.y+s*x+c*y};
        };
        // Integrate the continuous row field exactly over the actual polygon.
        // Each row band is bilinear in x/y; split at its four gauge clamps.
        // Polygon moments make displacement additive across equivalent covers.
        namespace geometry=cybersand::hydro::geometry;
        geometry::Polygon polygon;
        polygon.size=4;
        const Vec origin{body.com.x,body.com.y};
        polygon.vertices[0]=transform(-width*.5,-height*.5)-origin;
        polygon.vertices[1]=transform( width*.5,-height*.5)-origin;
        polygon.vertices[2]=transform( width*.5, height*.5)-origin;
        polygon.vertices[3]=transform(-width*.5, height*.5)-origin;
        // Skip only bands provably disjoint from this rectangle. The retained
        // polygon, clipping, accumulation order and capacity remain unchanged.
        double polygon_low=polygon.vertices[0].y,polygon_high=polygon_low;
        for (std::size_t vertex=1;vertex<polygon.size;++vertex) {
            polygon_low=std::min(polygon_low,polygon.vertices[vertex].y);
            polygon_high=std::max(polygon_high,polygon.vertices[vertex].y);
        }
        const auto coefficient=[&](const Row& row,double local_x) -> std::array<double,2> {
            if (!row.valid) return {0.,0.};
            const double x=local_x+body.com.x;
            if (x<=row.left) return {row.a.wet,0.};
            if (x>=row.right) return {row.b.wet,0.};
            const double slope=(row.b.wet-row.a.wet)/std::max(1.,row.right-row.left);
            return {row.a.wet+slope*(body.com.x-row.left),slope};
        };
        for (int row=0;row+1<row_count;++row) {
            const double bottom=first_y+row+.5-body.com.y;
            if (bottom+1.<polygon_low || bottom>polygon_high) continue;
            const auto strip=geometry::clip(polygon,1,bottom,bottom+1.);
            if (strip.size<3) continue;
            double left=1e9,right=-1e9;
            for (std::size_t vertex=0;vertex<strip.size;++vertex) {
                left=std::min(left,strip.vertices[vertex].x);
                right=std::max(right,strip.vertices[vertex].x);
            }
            if (!(left<right)) continue;
            std::array<double,6> cuts{};
            std::size_t cut_count=0;
            cuts[cut_count++]=left;
            cuts[cut_count++]=right;
            for (const double cut:std::array<double,4>{rows[row].left,rows[row].right,rows[row+1].left,rows[row+1].right}) {
                const double local=cut-body.com.x;
                if (local>left && local<right) cuts[cut_count++]=local;
            }
            std::sort(cuts.begin(),cuts.begin()+static_cast<std::ptrdiff_t>(cut_count));
            for (std::size_t tile=0;tile+1<cut_count;++tile) {
                if (cuts[tile+1]-cuts[tile]<1e-12) continue;
                const auto piece=geometry::clip(strip,0,cuts[tile],cuts[tile+1]);
                const double middle=(cuts[tile]+cuts[tile+1])*.5;
                const auto low=coefficient(rows[row],middle),high=coefficient(rows[row+1],middle);
                const double offset=body.com.y-(first_y+row+.5);
                const geometry::Bilinear field{low[0]+(high[0]-low[0])*offset,
                    low[1]+(high[1]-low[1])*offset,high[0]-low[0],high[1]-low[1]};
                const auto value=geometry::volume(piece,field);
                if (value.area>0.) accumulation.volume(value.wet_center+origin,value.area,value.wet_area/value.area);
            }
        }
        for (int face=0;face<4;++face) {
            const bool vertical=face%2==1;
            const double extent=vertical?height:width;
            const int count=std::max(1,static_cast<int>(std::ceil(extent/2.)));
            const double stride=extent/count;
            const Vec local_normal=face==0?Vec{0,-1}:face==1?Vec{1,0}:face==2?Vec{0,1}:Vec{-1,0};
            const Vec normal{c*local_normal.x-s*local_normal.y,s*local_normal.x+c*local_normal.y};
            for (int sample=0;sample<count;++sample) {
                const double along=-extent*.5+(sample+.5)*stride;
                const auto point=vertical?transform(local_normal.x*width*.5,along):transform(along,local_normal.y*height*.5);
                // Shared internal seams do not become duplicate wet surfaces.
                if (own_shape(point+normal*.05)) continue;
                const auto wet=reconstructed(point+normal*.5);
                accumulation.surface(point,normal,stride,wet.wet,wet.velocity);
            }
        }
    }
    const auto result=accumulation.finish();
    const double c=std::cos(body.rotation),s=std::sin(body.rotation);
    const Vec probe{body.com.x+c*owner.hydro_probe.x-s*owner.hydro_probe.y,
                    body.com.y+s*owner.hydro_probe.x+c*owner.hydro_probe.y};
    double propulsor=0.;
    Vec propulsor_flow{};
    double propulsor_weight=0.;
    // Probe actual nearby Water, never reconstructed water inside the hull.
    // A finite blade footprint tolerates the cell boundary without permitting
    // air thrust. Its copied response expires on the main-thread controller.
    for (int y=-1;y<=1;++y) for (int x=-1;x<=1;++x) {
        const auto blade=fluid(static_cast<int>(std::floor(probe.x))+x,static_cast<int>(std::floor(probe.y))+y);
        propulsor+=blade.wet/9.;
        propulsor_flow=propulsor_flow+blade.velocity*blade.wet;
        propulsor_weight+=blade.wet;
    }
    if (propulsor_weight>0.) propulsor_flow=propulsor_flow*(1./propulsor_weight);
    propulsor=std::clamp(propulsor,0.,1.);
    return {result, low_forward, high_forward, low_down, high_down, propulsor,
        propulsor_flow, row_count, unknown_gauges, one_sided_rows, narrow_cavity_gauges,
        submerged_support_enclosure};
}
