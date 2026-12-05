// MEGAFLORA-002: local paid cellular morphogenesis with bounded development.
case RuleKernel::Megaflora: {
    namespace mf = megaflora;
    // The local planner snapshot is valid only until the first attempted
    // mutation. Even a refused write conservatively ends reuse for this call.
    // No certificate, cell register or scheduling state is added.
    [[maybe_unused]] bool planned_reads_fresh = true;
    const auto write_botanical_cell = [&](std::int64_t wx, std::int64_t wy, Material product,
        std::uint16_t a, std::uint8_t b, JobEffects* job) {
        planned_reads_fresh = false;
#if defined(CYBERSAND_BOTANICAL_NOOP_CACHE)
        if (botanical_evaluation != nullptr) botanical_evaluation->write_attempted = true;
#endif
        return write_kernel_cell(wx, wy, product, a, b, job);
    };
    CYBERSAND_BOTANICAL_COUNT(Visits,1);
    const auto& source_cell=cursor.chunk->cells[cursor.source.index];
    const auto bits = source_cell.state_b_value();
    const auto tissue = mf::role(bits);
    auto next_bits=bits;
    // Anchor has no parent: bit3 records that it has grown real tissue.
    bool established=tissue==mf::Role::Anchor&&(bits&8U)!=0U;
    const auto raw_state = source_cell.state_a_value();
    const auto development = mf::development(raw_state);
    unsigned energy = mf::energy(raw_state);
    // Read current tuples through the source pointer, never a stale snapshot.
    // The admitted source and its storage geometry remain stable throughout a
    // kernel call, so an interior stencil needs no repeated bounds discovery.
    // Cross-chunk reads perform one address lookup for the complete tuple.
    const auto width=config_.chunk_size;
    const bool interior=cursor.source.local_x>0&&cursor.source.local_y>0&&
        cursor.source.local_x<width-1&&cursor.source.local_y<width-1;
    const bool has_masks=!transient_obstacles_->occupied_indices.empty();
    if(mf::has_terminal_growth_plan(material,bits,development)) {
        // Terminal tissue cannot take food, grow, or relay. It still observes
        // the complete radius-one hazard plane and directed support in their
        // original order. No planner context or neighbour state is needed.
        const auto visible_material=[&](int dx,int dy) {
            if(!interior) return cursor.visible(x+dx,y+dy);
            if(has_masks&&transient_obstacle_at(x+dx,y+dy)!=0U) return Material::Wall;
            const auto result=(&source_cell+static_cast<std::ptrdiff_t>(dy)*width+dx)->material_value();
#if defined(CYBERSAND_VERIFY_LOCAL_NEIGHBOUR)
            if(result!=cursor.visible(x+dx,y+dy)) std::terminate();
#endif
            return result;
        };
        unsigned contacts=0;
        Material parent_material=Material::Empty;
        const auto parent=mf::parent(bits);
        for(const auto offset:kMooreNeighbours) {
            const auto neighbour=visible_material(offset.x,offset.y);
            contacts|=mf::contact_flags(neighbour);
            if(offset.x==mf::kDx[parent]&&offset.y==mf::kDy[parent]) parent_material=neighbour;
        }
#if defined(CYBERSAND_BOTANICAL_NOOP_CACHE)
        if (botanical_evaluation != nullptr)
            botanical_evaluation->temporal_safe =
                (contacts & (mf::kContactHot | mf::kContactChemical)) == 0U;
#endif
        CYBERSAND_BOTANICAL_COUNT(DependencyChecks,1);
        const bool parent_masked=has_masks&&transient_obstacle_at(x+mf::kDx[parent],y+mf::kDy[parent])!=0U;
        if(!parent_masked&&!mf::is_flora(parent_material)) {
            CYBERSAND_BOTANICAL_COUNT(UnsupportedRetirements,1);
            const bool timber=tissue==mf::Role::Branch;
            return write_botanical_cell(x,y,timber?Material::Wood:Material::Dust,timber?255U:0U,0,effects);
        }
        const bool hot=(contacts&mf::kContactHot)!=0U;
        const bool chemical=(contacts&mf::kContactChemical)!=0U;
        const bool moist=(contacts&mf::kContactWet)!=0U;
        if(hot||chemical) {
            if(!(hot&&moist&&!chemical?temporal_lane_due(16U,212U):contact_chemistry_due)) {
                keep_cell_active(x,y,effects); return false;
            }
            return write_botanical_cell(x,y,chemical?Material::Dust:Material::Fire,chemical?0U:24U,0,effects);
        }
        CYBERSAND_BOTANICAL_COUNT(TerminalNoPlan,1);
        return false;
    }
    mf::Context ctx;
    ctx.species=material; ctx.x=static_cast<int>(x); ctx.y=static_cast<int>(y);
    ctx.energy=static_cast<std::uint8_t>(energy); ctx.development=development;
    ctx.cells[4]={material,static_cast<std::uint8_t>(energy),bits,development};
    const auto tuple=[](const auto& cell) -> mf::Neighbour {
        const auto raw=cell.state_a_value();
        return {cell.material_value(),mf::energy(raw),cell.state_b_value(),mf::development(raw)};
    };
    const auto boundary_tuple=[&](int dx,int dy) -> mf::Neighbour {
        const auto target=address(x+dx,y+dy);
        const auto* chunk=find_chunk(target.chunk);
        return chunk!=nullptr?tuple(chunk->cells[target.index]):mf::Neighbour{};
    };
    const auto read_neighbour=[&](int dx,int dy) -> mf::Neighbour {
        const auto nx=x+dx,ny=y+dy;
        if(has_masks&&transient_obstacle_at(nx,ny)!=0U) return {Material::Wall,0,0};
        const auto result=interior?
            tuple(*(&source_cell+static_cast<std::ptrdiff_t>(dy)*width+dx)):
            boundary_tuple(dx,dy);
#if defined(CYBERSAND_VERIFY_LOCAL_NEIGHBOUR)
        if(result.material!=cursor.visible(nx,ny)||result.energy!=mf::energy(state_a(nx,ny))||
           result.development!=mf::development(state_a(nx,ny))||result.state!=state_b(nx,ny))
            std::terminate();
#endif
        return result;
    };
    const bool needs_attachment=tissue==mf::Role::Anchor||tissue==mf::Role::Root;
    const bool fungus=mf::is_fungus(material);
    const bool woody=mf::is_woody(material),colony=mf::is_colony(material);
    const bool zero_credit_nonroot=energy==0U&&tissue!=mf::Role::Root;
    unsigned contacts=0;
    bool anchored=false,rooted=false;
    bool resource_contact=false;
    for (const auto offset : kMooreNeighbours) {
        auto& neighbour=ctx.cells[static_cast<std::size_t>((offset.y+1)*3+offset.x+1)];
        neighbour=read_neighbour(offset.x,offset.y);
        const auto m=neighbour.material;
        const auto flags=mf::contact_flags(m);
        contacts|=flags;
        const auto neighbour_bits=neighbour.state;
        if(zero_credit_nonroot&&!resource_contact) {
            const auto neighbour_raw=mf::pack(neighbour.energy,neighbour.development);
            resource_contact=m==Material::NanoFeed||
                (m==Material::NutrientVein&&neighbour_raw!=0U)||
                (fungus&&(m==Material::Wood||m==Material::CharredTimber||m==Material::Driftwood)&&neighbour_raw!=255U);
        }
        if(!needs_attachment) continue;
        const bool flora=(flags&mf::kContactFlora)!=0U;
        rooted=rooted||(flora&&mf::role(neighbour_bits)==mf::Role::Root&&
            mf::parent(neighbour_bits)==mf::direction(-offset.x,-offset.y));
        if(tissue==mf::Role::Anchor&&flora&&mf::role(neighbour_bits)!=mf::Role::Anchor&&
            mf::parent(neighbour_bits)==mf::direction(-offset.x,-offset.y)) established=true;
        const bool depleted=m==Material::Wood&&neighbour.energy==255U;
        // Woody anchors never depend on epiphytes: host support cannot cycle.
        const auto host_role=mf::role(neighbour.state);
        anchored=anchored||(material==Material::HangingEpiphyte&&(flags&mf::kContactWoody)!=0U&&
            (host_role==mf::Role::Anchor||host_role==mf::Role::Stem||host_role==mf::Role::Branch));
        anchored=anchored||((flags&mf::kContactSupport)!=0U&&!depleted);
    }
    // This classification may be reused only by a caller that also proves
    // this evaluation attempted no writes; mutation still requires fresh reads.
#if defined(CYBERSAND_BOTANICAL_NOOP_CACHE)
    if (botanical_evaluation != nullptr)
        botanical_evaluation->temporal_safe =
            (contacts & (mf::kContactHot | mf::kContactChemical)) == 0U;
#endif
    const bool hot=(contacts&mf::kContactHot)!=0U;
    const bool chemical=(contacts&mf::kContactChemical)!=0U;
    const bool moist=(contacts&mf::kContactWet)!=0U;
    const bool inhibited=(contacts&mf::kContactInhibited)!=0U;
    if(established) next_bits=mf::encode(mf::Role::Anchor,1,mf::phase(bits));
    const bool aquatic=mf::is_aquatic(material);
    bool parent_masked=false;
    if(tissue!=mf::Role::Anchor) {
        CYBERSAND_BOTANICAL_COUNT(DependencyChecks,1);
        const auto p=mf::parent(bits);
        parent_masked=has_masks&&transient_obstacle_at(x+mf::kDx[p],y+mf::kDy[p])!=0U;
        const auto pm=ctx.at(mf::kDx[p],mf::kDy[p]).material;
        if(!parent_masked&&!mf::is_flora(pm)) {
            if(tissue==mf::Role::Root && anchored && energy>=8U)
                return write_botanical_cell(x,y,material,static_cast<std::uint16_t>(energy-8U),
                    mf::encode(mf::Role::Anchor,1,mf::phase(bits)),effects);
            CYBERSAND_BOTANICAL_COUNT(UnsupportedRetirements,1);
            const bool timber=tissue==mf::Role::Stem||tissue==mf::Role::Branch||tissue==mf::Role::Twig;
            return write_botanical_cell(x,y,timber?Material::Wood:Material::Dust,timber?255U:0U,0,effects);
        }
    }
    if(hot||chemical) {
        if(!(hot&&moist&&!chemical?temporal_lane_due(16U,212U):contact_chemistry_due)) {
            keep_cell_active(x,y,effects); return false;
        }
        return write_botanical_cell(x,y,chemical?Material::Dust:Material::Fire,chemical?0U:24U,0,effects);
    }
    // A masked parent suspends support/growth observation, but cannot shield an
    // exposed child from that child's own visible Fire or chemical contact.
    if(parent_masked) return false;
    // Exact child roots keep an established crown attached after root growth
    // replaces the adjacent soil. Support is directed toward root descendants,
    // never back through a parent. Exhausted unsupported root tips retire and
    // wake their parents, so excavating all terrain cannot leave a root cycle
    // acting as a permanent floating anchor. Funded tips may explore first.
    if(tissue==mf::Role::Anchor&&!(anchored||rooted||(aquatic&&moist))) {
        if(established) {
            CYBERSAND_BOTANICAL_COUNT(UnsupportedRetirements,1);
            return write_botanical_cell(x,y,
                mf::is_woody(material)?Material::Wood:Material::Dust,
                mf::is_woody(material)?255U:0U,0,effects);
        }
        return false;
    }
    if(inhibited) return false;
    // No downstream work is possible without credit or an adjacent finite
    // donor. Exact support and hazard checks above still execute, and roots
    // retain their outlet/retirement check. A seed's establishment marker is
    // the only possible source write here; preserve it before resting.
    if(zero_credit_nonroot&&!resource_contact) {
        CYBERSAND_BOTANICAL_COUNT(ZeroCreditNoDonor,1);
        return next_bits!=bits&&write_botanical_cell(x,y,material,raw_state,next_bits,effects);
    }
    // The establishment marker cannot alter a seed's morphology heading.
    ctx.state=tissue==mf::Role::Anchor?mf::encode(tissue,0,mf::phase(bits)):bits;
    CYBERSAND_BOTANICAL_COUNT(PlannerCalls,1);
    mf::Plan plan;
    if(woody) plan=mf::woody_plan(ctx);
    else if(colony) plan=mf::colony_plan(ctx);
    else plan=mf::fungal_plan(ctx);
    CYBERSAND_BOTANICAL_COUNT(ProposedBuds,plan.count);
    if(tissue==mf::Role::Root&&!anchored&&!rooted&&!(aquatic&&moist)) {
        // A nonempty plan can still be completely blocked. Retaining a funded
        // root merely because it proposes occupied ports creates a permanent
        // floating support after excavation. Only a real root outlet lets an
        // unsupported tip spend its finite reserve seeking terrain.
        bool root_outlet=false;
        for(std::uint8_t i=0;i<plan.count&&i<plan.buds.size();++i) {
            const auto& bud=plan.buds[i];
            if(bud.role!=mf::Role::Root||(bud.dx==0&&bud.dy==0)||
               bud.dx< -1||bud.dx>1||bud.dy< -1||bud.dy>1) continue;
            const auto target=ctx.at(bud.dx,bud.dy).material;
            root_outlet=root_outlet||target==Material::Empty||mf::soil_credit(target)!=0U;
        }
        if(energy<=8U||!root_outlet) {
            CYBERSAND_BOTANICAL_COUNT(UnsupportedRetirements,1);
            return write_botanical_cell(x,y,Material::Dust,0,0,effects);
        }
    }
    // Only the original pre-mutation radius-one read plane is reusable.
    // Retain literal reads for the centre, out-of-plane inputs, and every
    // observation after an attempted write or aquatic transport.
    const auto read_planned_neighbour = [&](int dx,int dy) -> mf::Neighbour {
#if !defined(CYBERSAND_DISABLE_BOTANICAL_PLANNED_READ_REUSE)
        if (planned_reads_fresh && dx >= -1 && dx <= 1 && dy >= -1 && dy <= 1 &&
            (dx != 0 || dy != 0)) {
            const auto cached = ctx.at(dx,dy);
#if defined(CYBERSAND_VERIFY_LOCAL_NEIGHBOUR)
            const auto literal = read_neighbour(dx,dy);
            if (cached.material != literal.material || cached.energy != literal.energy ||
                cached.state != literal.state || cached.development != literal.development)
                std::terminate();
#endif
            return cached;
        }
#endif
        return read_neighbour(dx,dy);
    };
    bool changed=false;
    // Receiver-owned uptake respects local inhibition and exact donor debit.
    if(energy<=63U && (tissue==mf::Role::Root || plan.count!=0U)) for(const auto offset:kMooreNeighbours) {
        const auto tx=x+offset.x,ty=y+offset.y;
        const auto& donor=ctx.at(offset.x,offset.y);
        const auto m=donor.material;
        const auto donor_raw=mf::pack(donor.energy,donor.development);
        if(m==Material::NanoFeed) {
            if(write_botanical_cell(tx,ty,Material::NanoWaste,0,0,effects)) {
                CYBERSAND_BOTANICAL_COUNT(NutrientUptakes,1);
                CYBERSAND_BOTANICAL_COUNT(UptakeCredits,192U);
                energy+=192U; changed=true; break;
            }
        } else if(m==Material::NutrientVein && donor_raw!=0U) {
            const auto amount=std::min<unsigned>(32U,donor_raw);
            if(write_botanical_cell(tx,ty,m,static_cast<std::uint16_t>(donor_raw-amount),donor.state,effects)) {
                CYBERSAND_BOTANICAL_COUNT(NutrientUptakes,1);
                CYBERSAND_BOTANICAL_COUNT(UptakeCredits,amount);
                energy+=amount; changed=true; break;
            }
        } else if(fungus&&
                  (m==Material::Wood||m==Material::CharredTimber||m==Material::Driftwood)&&donor_raw!=255U) {
            if(write_botanical_cell(tx,ty,Material::NanoWaste,0,0,effects)) {
                CYBERSAND_BOTANICAL_COUNT(NutrientUptakes,1);
                CYBERSAND_BOTANICAL_COUNT(UptakeCredits,48U);
                energy+=48U; changed=true; break;
            }
        }
    }
    // Four local proposals; zero-weight buds are paid terminal structure.
    for(std::uint8_t i=0;i<plan.count&&i<plan.buds.size()&&energy!=0U;++i) {
        const auto& bud=plan.buds[i];
        if((bud.dx==0&&bud.dy==0)||bud.dx< -1||bud.dx>1||bud.dy< -1||bud.dy>1) continue;
        const auto tx=x+bud.dx,ty=y+bud.dy;
        CYBERSAND_BOTANICAL_COUNT(GrowthAttempts,1);
        auto target_cell=read_planned_neighbour(bud.dx,bud.dy);
        auto target=target_cell.material;
        const unsigned credit=bud.role==mf::Role::Root?mf::soil_credit(target):0U;
        if(plan.aquatic&&target==Material::Water) {
            // Existing whole-tuple transport preserves Water state and optional
            // backend data. Full sealed pools without a local vacancy refuse.
            for(const auto offset:kMooreNeighbours) {
                const auto vx=x+offset.x,vy=y+offset.y;
                if((vx==tx&&vy==ty)||cursor.visible(vx,vy)!=Material::Empty) continue;
                const auto* destination=find_chunk(address(vx,vy).chunk);
                if(destination==nullptr || (temperature(tx,ty)!=config_.ambient_temperature &&
                    destination->temperatures==nullptr)) continue;
                planned_reads_fresh = false;
                move_cell(tx,ty,vx,vy,false,effects);
                changed=cursor.visible(tx,ty)==Material::Empty||changed;
                break;
            }
            target_cell=read_neighbour(bud.dx,bud.dy);
            target=target_cell.material;
        }
        // Active skeleton may differentiate its own terminal canopy/cambium.
        // Phase-three woody sleeves never generate active skeleton, and colony
        // Foliage/Dormant never parent it. Replacing only those terminal tissues
        // (and never the direct parent) preserves the generated dependency DAG.
        bool own_young_canopy=false;
        if(target==material) {
            const auto target_bits=target_cell.state;
            const auto target_role=mf::role(target_bits);
            const auto parent_direction=mf::parent(bits);
            const bool forward=tissue==mf::Role::Anchor||
                !(bud.dx==mf::kDx[parent_direction]&&bud.dy==mf::kDy[parent_direction]);
            if(forward) {
                if(woody||colony) {
                    const bool active_source=tissue==mf::Role::Anchor||tissue==mf::Role::Stem||
                        tissue==mf::Role::Twig||(tissue==mf::Role::Branch&&mf::phase(bits)<3U);
                    const bool active_bud=bud.role==mf::Role::Stem||bud.role==mf::Role::Twig||
                        (bud.role==mf::Role::Branch&&bud.phase<3U);
                    const bool terminal=woody?
                        (target_role==mf::Role::Foliage||
                         (target_role==mf::Role::Twig&&bud.role!=mf::Role::Twig)||
                         (target_role==mf::Role::Branch&&mf::phase(target_bits)==3U)):
                        (target_role==mf::Role::Foliage||target_role==mf::Role::Dormant);
                    own_young_canopy=active_source&&active_bud&&terminal;
                } else {
                    // Fungal phase-three branches are active caps/curls,
                    // unlike woody sleeves; only fungal Foliage is terminal.
                    const bool source_skeleton=tissue==mf::Role::Anchor||tissue==mf::Role::Stem||
                        tissue==mf::Role::Branch||tissue==mf::Role::Twig;
                    const bool bud_skeleton=bud.role==mf::Role::Stem||bud.role==mf::Role::Branch||bud.role==mf::Role::Twig;
                    own_young_canopy=source_skeleton&&bud_skeleton&&target_role==mf::Role::Foliage;
                }
            }
        }
        const unsigned carried=own_young_canopy?target_cell.energy:0U;
        if(target!=Material::Empty&&credit==0U&&!own_young_canopy) {
            CYBERSAND_BOTANICAL_COUNT(BlockedGrowth,1);
            continue;
        }
        const auto child=bud.species==Material::Empty?material:bud.species;
        if(!mf::is_flora(child)) continue;
        const auto bootstrap=bud.role==mf::Role::Root&&credit==0U?std::min<unsigned>(16U,energy-1U):0U;
        if(write_botanical_cell(tx,ty,child,mf::pack(credit+bootstrap+carried,bud.development),
            mf::encode(bud.role,mf::direction(-bud.dx,-bud.dy),bud.phase),effects)) {
            CYBERSAND_BOTANICAL_COUNT(GrowthWrites,1);
            energy-=1U+bootstrap; changed=true;
            if(tissue==mf::Role::Anchor) next_bits=mf::encode(tissue,1,mf::phase(bits));
        }
    }
    // A zero available packet and an unfunded/root port cannot relay. Avoid
    // fetching target tuples for those cases while retaining port order.
    const auto available=tissue==mf::Role::Root?(energy>8U?(energy-8U)/2U:0U):energy;
    unsigned total_weight=0;
    std::array<bool,4> eligible{};
    for(std::uint8_t i=0;available!=0U&&i<plan.count&&i<plan.buds.size();++i) {
        const auto& bud=plan.buds[i];
        if(bud.weight==0U||bud.max_packet==0U||bud.role==mf::Role::Root) continue;
        const auto target=read_planned_neighbour(bud.dx,bud.dy);
        const auto m=target.material; const auto b=target.state;
        eligible[i]=mf::is_flora(m)&&
            mf::role(b)==bud.role&&mf::phase(b)==bud.phase&&
            m==(bud.species==Material::Empty?material:bud.species)&&
            mf::role(b)!=mf::Role::Anchor&&mf::parent(b)==mf::direction(-bud.dx,-bud.dy)&&
            target.development==bud.development&&target.energy==0U;
        if(eligible[i]) total_weight+=bud.weight;
    }
    unsigned routed=0;
    for(std::uint8_t i=0;i<plan.count&&i<plan.buds.size()&&routed<available;++i) {
        if(!eligible[i]||total_weight==0U) continue;
        const auto& bud=plan.buds[i]; const auto tx=x+bud.dx,ty=y+bud.dy;
        const auto target=read_planned_neighbour(bud.dx,bud.dy);
        const auto old=target.energy;
        const auto share=std::max<unsigned>(1U,available*bud.weight/total_weight);
        // Refill an empty downstream packet, rather than parking 255 credits
        // in each blocked branch. Every refused credit stays with its donor.
        const auto amount=std::min({available-routed,16U,share,static_cast<unsigned>(bud.max_packet)});
        if(amount!=0U&&write_botanical_cell(tx,ty,target.material,
            mf::pack(old+amount,target.development),target.state,effects)) {
            CYBERSAND_BOTANICAL_COUNT(RelayWrites,1);
            CYBERSAND_BOTANICAL_COUNT(RelayCredits,amount);
            energy-=amount; routed+=amount; changed=true;
        }
    }
    if(tissue==mf::Role::Root && energy>8U) {
        // Eight finite credits stay as a coppicing reserve; blocked tissue sleeps.
        const auto p=mf::parent(bits); const auto px=x+mf::kDx[p],py=y+mf::kDy[p];
        const auto parent_cell=read_planned_neighbour(mf::kDx[p],mf::kDy[p]);
        const auto pm=parent_cell.material;
        if(mf::is_flora(pm)) {
            const auto old=parent_cell.energy;
            const auto amount=std::min<unsigned>(energy-8U,old<96U?96U-old:0U);
            if(amount!=0U&&write_botanical_cell(px,py,pm,mf::pack(old+amount,parent_cell.development),parent_cell.state,effects)) {
                CYBERSAND_BOTANICAL_COUNT(RelayWrites,1);
                CYBERSAND_BOTANICAL_COUNT(RelayCredits,amount);
                energy-=amount; changed=true;
            }
        }
    }
    if(energy!=mf::energy(source_cell.state_a_value())||next_bits!=bits) changed=write_botanical_cell(x,y,material,
        mf::pack(energy,development),next_bits,effects)||changed;
    CYBERSAND_BOTANICAL_COUNT(PlannedNoOpCalls,!changed);
    return changed;
}
