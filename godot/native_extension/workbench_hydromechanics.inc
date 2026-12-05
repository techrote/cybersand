// PIXELBOATS-001: value-only, read-only water observations for an opted-in
// ordinary Workbench physical owner. This does not create a second water state.
Dictionary CyberNativeCellWorld::workbench_hydromechanics(std::size_t id) const {
    const auto& owner=workbench_->sample.owners[id];
    if (!owner.hydro.enabled) return {};
    const auto& body=current_bodies_[owner.first];
    using cybersand::hydro::Vec;
    using cybersand::gcr::length;
    struct Fluid { double wet=0; Vec velocity{}; bool known=false; };
    struct Row { double left=0, right=0; Fluid a{}, b{}; bool valid=false; };
    constexpr int maximum_rows=192;
    std::array<Row,maximum_rows> rows{};
    unsigned unknown_gauges=0,one_sided_rows=0;
    const auto fluid=[&](int x,int y) -> Fluid {
        if (!in_bounds(x,y) || world_->transient_obstacle_at(x,y)) return {};
        const auto material=world_->stored_material(x,y);
        if (material!=cybersand::Material::Water) {
            const auto state=cybersand::material_definition(material).state;
            // Real air/gas and another liquid are observed absence of Water.
            // A solid/powder/foreign body obscures the gauge; it is not dry air.
            return {0.,{},state==cybersand::MaterialState::Empty ||
                state==cybersand::MaterialState::Gas || state==cybersand::MaterialState::Liquid};
        }
        const double maximum=world_->config().water_experiment_policy.maximum();
        const double mass=world_->stored_state_a(x,y);
        Fluid result;
        result.known=true;
        result.wet=world_->whole_cell_water_enabled() ? 1. : std::clamp(mass/maximum,0.,1.);
        if (!(result.wet>0.)) return result;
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
        return Fluid{a.wet+(b.wet-a.wet)*t,
            cybersand::hydro::blend_water_velocity(a.velocity,a.wet,b.velocity,b.wet,t),a.known||b.known};
    };
    const auto observe=[&](Row& row,int y) {
        row.a=fluid(static_cast<int>(row.left),y);
        row.b=fluid(static_cast<int>(row.right),y);
        unknown_gauges+=static_cast<unsigned>(!row.a.known)+static_cast<unsigned>(!row.b.known);
        if (row.a.known!=row.b.known) {
            ++one_sided_rows;
            // Bounded one-sided hydrostatic estimate. Never search through a
            // blocking wall or invent support when both gauges are obscured.
            if (row.a.known) row.b=row.a; else row.a=row.b;
        }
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
    // converted into water volume. Blocked gauges carry explicit confidence;
    // one visible side supplies the estimate when the other side is obscured.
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
         body.mass,body.inertia,owner.gravity,body.dt,body.rotation}};
    for (int proxy=owner.first;proxy<owner.first+owner.count;++proxy) {
        const auto& shape=current_bodies_[proxy];
        const double c=std::cos(shape.rotation),s=std::sin(shape.rotation);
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
    // Probe actual nearby Water, never reconstructed water inside the hull.
    // A finite blade footprint tolerates the cell boundary without permitting
    // air thrust. Its copied response expires on the main-thread controller.
    for (int y=-1;y<=1;++y) for (int x=-1;x<=1;++x)
        propulsor+=fluid(static_cast<int>(std::floor(probe.x))+x,static_cast<int>(std::floor(probe.y))+y).wet/9.;
    propulsor=std::clamp(propulsor,0.,1.);
    Dictionary value;
    value["version"]=1; value["model"]="displaced-volume/wet-surface-v1";
    value["impulse"]=sampled_vec(result.impulse.x,result.impulse.y); value["torque"]=result.torque;
    value["buoyancy_impulse"]=sampled_vec(result.buoyancy.x,result.buoyancy.y);
    value["resistance_impulse"]=sampled_vec(result.resistance.x,result.resistance.y);
    value["planing_impulse"]=sampled_vec(result.planing_impulse.x,result.planing_impulse.y);
    value["planing_torque"]=result.planing_torque;
    value["planing_coefficient"]=owner.hydro.planing;
    value["buoyancy_torque"]=result.buoyancy_torque; value["resistance_torque"]=result.resistance_torque;
    value["wet_area"]=result.wet_area; value["area"]=result.area; value["wetted_surface"]=result.wetted_surface;
    value["mean_flow"]=sampled_vec(result.flow.x,result.flow.y); value["propulsor_wetness"]=propulsor;
    value["resistance_scale"]=result.resistance_scale; value["capacity_scale"]=result.capacity_scale;
    value["volume_samples"]=static_cast<std::int64_t>(result.volume_samples);
    value["surface_samples"]=static_cast<std::int64_t>(result.surface_samples);
    value["sample_rows"]=row_count;
    value["unknown_gauges"]=static_cast<std::int64_t>(unknown_gauges);
    value["one_sided_rows"]=static_cast<std::int64_t>(one_sided_rows);
    value["volume_integration"]="exact-bilinear-row-polygon-moments";
    value["volume_piece_capacity"]=8*maximum_rows*5;
    return value;
}

