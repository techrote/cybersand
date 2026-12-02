// Selective PIXELBOATS-001 port from 59913b22bfd2bd653718c95fc203d3cb18967d03.
// Value-only, read-only Water observations for an explicitly opted-in physical
// owner. Material aircraft use their exact current rectangle union. No second
// Water state, water driver, boat controls, or displaced cavity-air model.
Dictionary CyberNativeCellWorld::workbench_hydromechanics(std::size_t id) const {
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
         body.mass,body.inertia,owner.gravity,body.dt}};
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
    // The compatible 3x3 probe is observational for an aircraft; it does not
    // gate air propulsion or create a second material ownership path.
    for (int y=-1;y<=1;++y) for (int x=-1;x<=1;++x)
        propulsor+=fluid(static_cast<int>(std::floor(probe.x))+x,static_cast<int>(std::floor(probe.y))+y).wet/9.;
    propulsor=std::clamp(propulsor,0.,1.);
    Dictionary value;
    value["version"]=1; value["model"]="displaced-volume/wet-surface-v1";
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
