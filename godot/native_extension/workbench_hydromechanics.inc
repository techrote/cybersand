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
    struct ShapeGeometry { double c=1.,s=0.; std::array<Vec,4> corners{}; };
    constexpr int maximum_rows=192;
    std::array<Row,maximum_rows> rows{};
    std::array<ShapeGeometry,8> shapes{};
    unsigned unknown_gauges=0,one_sided_rows=0;
    const auto fluid=[&](int x,int y) -> Fluid {
        if (!in_bounds(x,y)) return {};
        const auto observed=cybersand::marine_water::observe(*world_,x,y,body.dt);
        return {observed.wet,{observed.vx,observed.vy},observed.known};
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
    double low_forward=1e9,high_forward=-1e9,low_down=1e9,high_down=-1e9;
    const Vec forward{std::cos(body.rotation),std::sin(body.rotation)};
    const Vec down{-forward.y,forward.x};
    for (int proxy=owner.first;proxy<owner.first+owner.count;++proxy) {
        const auto& shape=current_bodies_[proxy];
        auto& prepared=shapes[proxy-owner.first];
        prepared.c=std::cos(shape.rotation); prepared.s=std::sin(shape.rotation);
        const double c=prepared.c,s=prepared.s,hx=shape.half_size.x,hy=shape.half_size.y;
        prepared.corners={{{shape.center.x-c*hx+s*hy,shape.center.y-s*hx-c*hy},
            {shape.center.x+c*hx+s*hy,shape.center.y+s*hx-c*hy},
            {shape.center.x+c*hx-s*hy,shape.center.y+s*hx+c*hy},
            {shape.center.x-c*hx-s*hy,shape.center.y-s*hx+c*hy}}};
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
            const auto& shape=current_bodies_[proxy];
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
        const auto& shape=current_bodies_[proxy];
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
    Dictionary value;
    const auto water_solver=cybersand::marine_water::solver(*world_);
    value["water_adapter_version"]=1;
    value["water_solver"]=cybersand::marine_water::name(water_solver);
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
    value["volume_integration"]="exact-bilinear-row-polygon-moments";
    value["volume_piece_capacity"]=8*maximum_rows*5;
    return value;
}

