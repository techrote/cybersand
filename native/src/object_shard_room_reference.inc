// The plain search for room that relieve_displacement() replaced: one look at the World, the
// bodies and every list of marks for each cell, each time. Tests plan with it and with the
// search in use, and compare every relocation and counter. Production never compiles it.
Outcome Coordinator::relieve_displacement_plainly(std::uint32_t& probes,std::uint32_t& refused_at,const char*& predicate,bool one_side,std::uint32_t reach) {
    const auto wb=config_.world_bounds;
    const auto width=static_cast<std::int64_t>(wb.width),height=static_cast<std::int64_t>(wb.height);
    ++metrics_.relief_searches;
    const auto cell_x=[&](std::uint32_t at) {return wb.x+at%static_cast<std::uint32_t>(width);};
    const auto cell_y=[&](std::uint32_t at) {return wb.y+at/static_cast<std::uint32_t>(width);};
    auto stored=material_reader();
    const auto immutable=effective_immutable_occupancy();
    const auto occupied=[&](std::int64_t x,std::int64_t y) {
        return !immutable.empty() && y>=immutable.front().y && y<=immutable.back().y && immutable_occupied(x,y);
    };
    static const auto hard=[] {
        std::array<std::uint8_t,kMaterialCapacity> table{};
        for (std::size_t i=0;i<kMaterialDefinitions.size();++i)
            table[i]=MaterialRules::is_hard_surface(static_cast<Material>(i)) ? 1U : 0U;
        return table;
    }();
    const auto reserve=[&](std::size_t at) {
        if (reserved_destinations_[at]) return;
        if (!reserved_destinations_dense_) {
            if (reserved_destination_indices_.size()<reserved_destination_indices_.capacity())
                reserved_destination_indices_.push_back(static_cast<std::uint32_t>(at));
            else reserved_destinations_dense_=true;
        }
        reserved_destinations_[at]=1;
    };
    const auto claimed=[&](std::int64_t x,std::int64_t y) {
        if (protected_motion_claims_.empty()) return false;
        const auto found=std::lower_bound(protected_motion_claims_.begin(),protected_motion_claims_.end(),std::pair{y,x},
            [](const ProtectedMotionClaim& a,const auto& key) {return std::pair{a.y,a.x}<key;});
        return found!=protected_motion_claims_.end() && found->x==x && found->y==y;
    };
    const auto exhausted=[&](std::uint32_t at) {
        ++metrics_.relocation_probe_limit_hits;refused_at=at;predicate="relocation_probe_budget";
        return Outcome::Capacity;
    };
    // Groups short of surface cells, counted in cells still to place.
    std::uint64_t deficit=0;
    const auto shortage=[](const ReliefSource& group) {
        return group.waiting>group.exits ? group.waiting-group.exits : 0U;
    };
    for (std::uint32_t i=0;i<relief_sources_.size();++i) {
        auto& source=relief_sources_[i];
        source.parent=i;source.tail=i;source.cursor=i;source.waiting=1;source.cells=1;++deficit;
    }
    const auto join=[&](std::uint32_t a,std::uint32_t b) {
        a=relief_group(a);b=relief_group(b);
        if (a==b) return;
        if (b<a) std::swap(a,b);
        auto& kept=relief_sources_[a];auto& gone=relief_sources_[b];
        deficit-=shortage(kept)+shortage(gone);
        gone.parent=a;kept.waiting+=gone.waiting;kept.exits+=gone.exits;kept.cells+=gone.cells;
        relief_sources_[kept.tail].next=b;kept.tail=gone.tail;
        deficit+=shortage(kept);
    };
    for (std::uint32_t i=0;i<relief_sources_.size();++i) {
        const auto seed=relief_sources_[i].seed;
        if (relief_step_[seed]) {join(i,relief_root_[seed]);continue;} // Carried to the same cell.
        if (relief_seen_.size()==relief_seen_.capacity()) return exhausted(seed);
        relief_step_[seed]=5;relief_root_[seed]=static_cast<std::uint16_t>(i);
        relief_seen_.push_back(seed);
    }
    for (std::size_t i=0;i<relief_sources_.size();++i)
        if (relief_root_[relief_sources_[i].seed]==i) relief_level_.push_back(relief_sources_[i].seed);
    const auto offer=[&](std::uint32_t at,std::uint32_t root,std::uint8_t step) {
        relief_step_[at]=step;relief_root_[at]=static_cast<std::uint16_t>(root);
        relief_seen_.push_back(at);relief_exits_.push_back(at);
        auto& group=relief_sources_[relief_group(root)];
        deficit-=shortage(group);++group.exits;deficit+=shortage(group);
    };
    // Up, left, right, down. Rising costs nothing, so a column goes straight to
    // its surface before the next column over is tried.
    constexpr std::array<int,4> step_x{0,-1,1,0},step_y{-1,0,0,1};
    const auto stride=static_cast<std::uint32_t>(width);
    const std::array<std::uint32_t,4> offset{0U-stride,UINT32_MAX,1U,stride};
    bool spent=false; // Only where cells may be lost: what has been found by then is used, and no more is looked for.
    // An up step always went to the top of the old stack. Walk that
    // column directly. Everything else joins the single FIFO in discovery
    // order (seeds first), exactly the previous level-by-level order. Every
    // queued index also owns a distinct mark in the bounded seen array.
    for (std::size_t cursor=0;cursor<relief_level_.size() && deficit && !spent;++cursor) {
        auto at=relief_level_[cursor];
        const auto x=cell_x(at);
        auto y=cell_y(at);
        for (;;) {
            const std::uint32_t root=relief_group(relief_root_[at]);
            const auto back=relief_step_[at]==5U ? 4U : 4U-relief_step_[at]; // opposite of up, left, right, down. A seed has no back edge.
            const bool edge=x==wb.x || x==wb.x+width-1 || y==wb.y || y==wb.y+height-1;
            bool rise=false;
            if (reach!=0) {
                const auto& group=relief_sources_[relief_group(root)];
                if (group.cells>=static_cast<std::uint64_t>(reach)*(34U+group.waiting)) break;
            }
            for (std::uint8_t way=0;way<4 && deficit && !spent;++way) {
                // The incoming edge reaches a visited cell in our own group.
                if (way==back) continue;
                const auto nx=x+step_x[way],ny=y+step_y[way];
                if (edge && (nx<wb.x || ny<wb.y || nx>=wb.x+width || ny>=wb.y+height)) continue;
                const auto next=at+offset[way];
                if (relief_step_[next]) {
                    if (relief_root_[next]!=root) join(root,relief_root_[next]);
                    continue;
                }
                if (probes==config_.relocation_probe_budget || relief_seen_.size()==relief_seen_.capacity()) {
                    if (!vent_) return exhausted(at);
                    spent=true;break;
                }
                ++probes;++metrics_.relocation_probes;
                if (reserved_destinations_[next]) {
                    // Already promised to this plan, so it is surface but not room.
                    relief_step_[next]=static_cast<std::uint8_t>(way+1);relief_root_[next]=static_cast<std::uint16_t>(root);
                    relief_seen_.push_back(next);relief_exits_.push_back(next);
                    continue;
                }
                if (one_side && proposed_mask_[next]) continue;
                const auto material=stored(nx,ny);
                if (material==Material::Empty) {
                    if (proposed_mask_[next] || ingress_exclusion_[next] || occupied(nx,ny)) continue;
                    offer(next,root,static_cast<std::uint8_t>(way+1));
                    continue;
                }
                // A masked cell is passable only as another displaced cell of this plan.
                if (hard[static_cast<std::uint16_t>(material)] || claimed(nx,ny) ||
                    (!proposed_mask_[next] && occupied(nx,ny))) continue;
                relief_step_[next]=static_cast<std::uint8_t>(way+1);relief_root_[next]=static_cast<std::uint16_t>(root);
                relief_seen_.push_back(next);
                // Only a grain limit or the final two-sided seepage test uses this count.
                if (reach!=0 || !one_side) ++relief_sources_[relief_group(root)].cells;
                if (way==0) rise=true;
                else relief_level_.push_back(next);
            }
            if (!rise || !deficit || spent) break;
            at-=stride;
            --y;
        }
    }
    metrics_.relief_cells+=relief_seen_.size();
    // A narrow neck has fewer surface cells than it needs: let that surface
    // rise and spread into the empty space next to it.
    for (std::size_t i=0;i<relief_exits_.size() && deficit && !spent;++i) {
        const auto at=relief_exits_[i];const auto x=cell_x(at),y=cell_y(at);const std::uint32_t root=relief_root_[at];
        if (!shortage(relief_sources_[relief_group(root)])) continue;
        for (const std::uint8_t way:{std::uint8_t{1},std::uint8_t{2},std::uint8_t{0},std::uint8_t{3}}) {
            const auto nx=x+step_x[way],ny=y+step_y[way];
            if (nx<wb.x || ny<wb.y || nx>=wb.x+width || ny>=wb.y+height) continue;
            const auto next=at+offset[way];
            if (relief_step_[next]) {if (relief_root_[next]!=root) join(root,relief_root_[next]);continue;}
            if (probes==config_.relocation_probe_budget || relief_seen_.size()==relief_seen_.capacity()) {
                if (!vent_) return exhausted(at);
                spent=true;break;
            }
            ++probes;++metrics_.relocation_probes;
            if (reserved_destinations_[next] || proposed_mask_[next] || ingress_exclusion_[next] ||
                stored(nx,ny)!=Material::Empty || occupied(nx,ny)) continue;
            offer(next,root,static_cast<std::uint8_t>(way+1));
        }
    }
    // Hand the surface cells out in the order they were reached.
    for (const auto exit:relief_exits_) {
        auto& group=relief_sources_[relief_group(relief_root_[exit])];
        if (!group.waiting || reserved_destinations_[exit]) continue;
        const auto source=group.cursor;
        group.cursor=relief_sources_[source].next;--group.waiting;
        auto hole=exit;
        const auto move=[&](std::uint32_t from,std::uint32_t to) {
            const auto fx=cell_x(from),fy=cell_y(from);
            reserve(to);relocations_.push_back({fx,fy,cell_x(to),cell_y(to),inspect_world(fx,fy)});
            ++metrics_.relief_relocations;
        };
        if (relocations_.size()+kReliefChain+2U>relocations_.capacity()) {
            refused_at=relief_sources_[source].at;predicate="relocation_inventory_capacity";return Outcome::Capacity;
        }
        const auto entering=stored(cell_x(relief_sources_[source].at),cell_y(relief_sources_[source].at));
        std::uint32_t run=UINT32_MAX;auto run_material=Material::Empty;int links=0;
        for (auto at=exit;relief_step_[at]!=5;) {
            const auto way=relief_step_[at]-1U;
            at=static_cast<std::uint32_t>(static_cast<std::int64_t>(at)-step_y[way]*width-step_x[way]);
            // Displaced cells leave on their own account, and a cell already
            // promised to this plan no longer holds what is stored in it.
            if (proposed_mask_[at] || reserved_destinations_[at]) continue;
            const auto material=stored(cell_x(at),cell_y(at));
            if (material==Material::Empty) continue;
            if (run!=UINT32_MAX && material!=run_material) {
                if (++links>kReliefChain) break;
                move(run,hole);hole=run;
            }
            run=at;run_material=material;
        }
        if (run!=UINT32_MAX && run_material!=entering && links<=kReliefChain) {move(run,hole);hole=run;}
        move(relief_sources_[source].at,hole);
    }
    // Whatever is left is confined.
    for (std::uint32_t i=0;i<relief_sources_.size();++i) {
        auto& group=relief_sources_[i];
        if (group.parent!=i || !group.waiting) continue;
        for (;group.waiting;group.cursor=relief_sources_[group.cursor].next) {
            const auto at=relief_sources_[group.cursor].at;const auto x=cell_x(at),y=cell_y(at);
            if (one_side) {crowded_.push_back(at);--group.waiting;continue;}
            bool found=false;
            if (group.cells<=kSeepageCells && !spent && (!vent_ || room_near(x,y,kAttachedRelocationRadius))) {
                for (int radius=kNearRelocationRadius+1;radius<=kAttachedRelocationRadius && !found;++radius)
                    for (int dy=-radius;dy<=radius && !found;++dy)
                        for (int dx=-radius;dx<=radius && !found;dx+=(std::abs(dy)==radius ? 1 : 2*radius)) {
                            if (probes==config_.relocation_probe_budget && vent_) {spent=true;continue;}
                            if (probes==config_.relocation_probe_budget) return exhausted(at);
                            ++probes;++metrics_.relocation_probes;
                            if (!resident(x+dx,y+dy)) {++motion_diagnostic_.destination_outside;continue;}
                            const auto to=static_cast<std::size_t>(y+dy-wb.y)*wb.width+static_cast<std::size_t>(x+dx-wb.x);
                            if (proposed_mask_[to]) {++motion_diagnostic_.destination_structural;continue;}
                            if (reserved_destinations_[to]) {++motion_diagnostic_.destination_reserved;continue;}
                            if (ingress_exclusion_[to]) {++motion_diagnostic_.destination_ingress;continue;}
                            if (occupied(x+dx,y+dy)) {++motion_diagnostic_.destination_immutable;continue;}
                            if (stored(x+dx,y+dy)!=Material::Empty) {++motion_diagnostic_.destination_occupied;continue;}
                            if (relocations_.size()==relocations_.capacity()) {
                                refused_at=at;predicate="relocation_inventory_capacity";return Outcome::Capacity;
                            }
                            reserve(to);relocations_.push_back({x,y,x+dx,y+dy,inspect_world(x,y)});found=true;
                        }
            }
            if (!found && vent_ && vented_.size()<vented_.capacity()) {vented_.push_back(at);found=true;}
            if (!found) {refused_at=at;predicate="no_destination_within_radius";return Outcome::DestinationUnavailable;}
            --group.waiting;
        }
    }
    return Outcome::Accepted;
}

bool Coordinator::room_in_plain_sight(std::int64_t left,std::int64_t top) const {
    const auto wb=config_.world_bounds;
    for (auto cy=top;cy<std::min<std::int64_t>(top+16,wb.height);++cy) for (auto cx=left;cx<std::min<std::int64_t>(left+16,wb.width);++cx) {
        const auto at=static_cast<std::size_t>(cy)*wb.width+static_cast<std::size_t>(cx);
        if (!proposed_mask_[at] && !reserved_destinations_[at] && !ingress_exclusion_[at] &&
            world_->stored_material(wb.x+cx,wb.y+cy)==Material::Empty && !immutable_occupied(wb.x+cx,wb.y+cy)) return true;
    }
    return false;
}

bool Coordinator::clear_in_plain_sight(const Shard& shard,double from_x,double from_y,double to_x,double to_y) {
    const auto steps=std::max(1,static_cast<int>(std::ceil(std::max(std::abs(to_x-from_x),std::abs(to_y-from_y))*2.)));
    for (int i=1;i<=steps;++i) {
        const auto px=std::floor(from_x+(to_x-from_x)*i/steps),py=std::floor(from_y+(to_y-from_y)*i/steps);
        if (px>=0 && py>=0 && px<shard.bounds().width && py<shard.bounds().height &&
            shard.occupied(static_cast<std::size_t>(py)*shard.bounds().width+static_cast<std::size_t>(px))) return false;
    }
    return true;
}
