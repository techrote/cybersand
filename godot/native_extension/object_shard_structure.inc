// Owner-only conversion. The helper receives an immutable C++ plan, never
// a Dictionary or a borrowed Array from the scene tree.
namespace {
bool structural_rule(const Dictionary& row, cybersand::object_shard::StructuralRule& rule) {
    const auto field = [&](const char* key, std::optional<float>& target, double low, double high) {
        if (!row.has(key)) return true;
        const Variant value = row[key];
        if (value.get_type() != Variant::INT && value.get_type() != Variant::FLOAT) return false;
        const double number = value;
        if (!std::isfinite(number) || number < low || number > high) return false;
        target = static_cast<float>(number);
        return true;
    };
    return field("strength",rule.strength,0.01,100) && field("bending",rule.bending,0.01,100) &&
        field("transfer",rule.transfer,0,1) && field("impact_threshold",rule.impact_threshold,0,100000) &&
        field("impact_transfer",rule.impact_transfer,0,1) && field("mass",rule.mass,0.01,100) &&
        field("inertia",rule.inertia,0.01,100) && field("com_x",rule.com_x,-256,256) && field("com_y",rule.com_y,-256,256);
}
bool structural_integer(const Variant& value, int lo, int hi, std::int64_t& result) {
    if (value.get_type() != Variant::INT && value.get_type() != Variant::FLOAT) return false;
    const double number = value;
    if (!std::isfinite(number) || number < lo || number > hi || number != std::floor(number)) return false;
    result = static_cast<std::int64_t>(number);
    return true;
}
bool structural_material(const Variant& value, cybersand::Material& material) {
    std::int64_t id{};
    if (!structural_integer(value,1,static_cast<int>(cybersand::kMaterialCapacity)-1,id) ||
        !cybersand::valid_material(static_cast<std::uint16_t>(id))) return false;
    material = static_cast<cybersand::Material>(id);
    return true;
}
bool structural_location(const Variant& value,std::int64_t& x,std::int64_t& y,cybersand::object_shard::Bounds* box = nullptr) {
    if (value.get_type() != Variant::ARRAY) return false;
    const Array a = value;
    constexpr int maximum = cybersand::object_shard::kMaximumAttachedSide;
    if (a.size() != (box ? 4 : 2) || !structural_integer(a[0],0,maximum-1,x) || !structural_integer(a[1],0,maximum-1,y)) return false;
    if (!box) return true;
    std::int64_t w{},h{};
    if (!structural_integer(a[2],1,maximum,w) || !structural_integer(a[3],1,maximum,h)) return false;
    box->width = static_cast<std::uint16_t>(w); box->height = static_cast<std::uint16_t>(h);
    return true;
}
}

bool CyberNativeCellWorld::object_shard_set_structure(const Dictionary& doc) {
    using namespace cybersand::object_shard;
    if (!shard_owner() || structures_in_flight_ || !shard_lab_->coordinator_) return false;
    StructuralPlan plan;
    std::int64_t version{};
    if (!structural_integer(doc.get("version",Variant()),1,1,version) || doc.get("defaults",Variant()).get_type() != Variant::DICTIONARY ||
        !structural_rule(doc["defaults"],plan.defaults)) return false;
    plan.authored = true;
    for (const auto& [table,limit] : std::array<std::pair<String,int>,4>{{{"materials",512},{"regions",512},{"joins",256},{"foreground",128}}}) {
        const Variant rows = doc.get(table,Variant());
        if (rows.get_type() != Variant::ARRAY) return false;
        const Array list = rows;
        if (list.size() > limit) return false;
        for (std::int64_t i=0; i<list.size(); ++i) {
            if (list[i].get_type() != Variant::DICTIONARY) return false;
            const Dictionary row = list[i];
            StructuralRule rule;
            if (!structural_rule(row,rule)) return false;
            if (table == "materials") {
                cybersand::Material m{};
                if (!structural_material(row.get("material",Variant()),m)) return false;
                plan.materials.emplace_back(m,rule);
            } else if (table == "joins") {
                StructuralJoin j;
                const auto id = row.get("id",Variant());
                if (id.get_type() != Variant::STRING || static_cast<String>(id).is_empty() || static_cast<String>(id).length() > 64 ||
                    !structural_location(row.get("a",Variant()),j.ax,j.ay) || !structural_location(row.get("b",Variant()),j.bx,j.by) ||
                    (j.ax == j.bx && j.ay == j.by) || !in_bounds(j.ax,j.ay) || !in_bounds(j.bx,j.by) ||
                    !structural_material(row.get("ma",Variant()),j.ma) || !structural_material(row.get("mb",Variant()),j.mb)) return false;
                // Construct once. GCC 13's assignment from const char* imports
                // _M_replace_cold, which is newer than our Linux runtime floor.
                j.id = std::string(static_cast<String>(id).utf8().get_data());
                if (std::any_of(plan.joins.begin(),plan.joins.end(),[&](const auto& other) {return j.id == other.id;})) return false;
                j.rule = rule;
                plan.joins.push_back(std::move(j));
            } else {
                Bounds box;
                if (!structural_location(row.get("box",Variant()),box.x,box.y,&box) ||
                    !in_bounds(box.x,box.y) || !in_bounds(box.x+box.width-1,box.y+box.height-1)) return false;
                if (table == "regions") {
                    if (row.get("fixed",Variant()).get_type() != Variant::BOOL) return false;
                    rule.fixed = static_cast<bool>(row["fixed"]);
                    plan.regions.push_back({box,rule});
                } else plan.fronts.push_back({box,rule});
            }
        }
    }
    return shard_lab_->coordinator_->set_structure(std::move(plan));
}

bool CyberNativeCellWorld::object_shard_cut_join(const String& id) {
    return shard_owner() && !structures_in_flight_ && shard_lab_->coordinator_ &&
        shard_lab_->coordinator_->cut_join(id.utf8().get_data());
}
bool CyberNativeCellWorld::object_shard_impact(int x,int y,double speed,double mass) {
    return shard_owner() && !structures_in_flight_ && shard_lab_->coordinator_ &&
        shard_lab_->coordinator_->impact(x,y,speed,mass);
}
Dictionary CyberNativeCellWorld::object_shard_structure_at(int x,int y) const {
    using namespace cybersand::object_shard;
    Dictionary out, event;
    const bool global = x == -1 && y == -1;
    if (!shard_owner() || structures_in_flight_ || !shard_lab_->coordinator_ || !world_ || world_->has_failed() ||
        (!global && !in_bounds(x,y))) return out;
    auto& c = *shard_lab_->coordinator_;
    const auto& plan = c.structure();
    if (!global) {
        const auto m = world_->stored_material(x,y);
        const auto v = plan.resolve(x,y,m);
        out["fixed"] = v.fixed && structural_material_supported(m);
        out["rooted"] = c.rooted(x,y);
        out["stress"] = c.strain_at(x,y);
        const auto r = c.strain().route(x,y);
        if (r.available) {
            Dictionary route;
            route["load"] = r.load; route["limit_stress"] = r.limit_stress;
            route["x"] = r.x; route["y"] = r.y;
            route["root_x"] = r.root_x; route["root_y"] = r.root_y;
            route["complete"] = r.complete;
            route["id"] = r.join < plan.joins.size() ? String::utf8(plan.joins[r.join].id.c_str()) : String();
            out["route"] = route;
        }
    }
    out["block_visits"] = static_cast<std::int64_t>(c.strain().block_visits());
    out["graph_builds"] = static_cast<std::int64_t>(c.strain().graph_builds());
    Array joins;
    for (const auto& j : plan.joins) {
        Dictionary row;
        row["id"] = String::utf8(j.id.c_str());
        row["active"] = j.active;
        row["missing"] = j.missing;
        row["retired"] = j.retired;
        row["load"] = j.load;
        row["limit"] = j.limit;
        row["stress"] = j.stress;
        joins.push_back(row);
    }
    out["joins"] = joins;
    const auto& last = c.last_event();
    if (last.cause != StructuralCause::None) {
        event["kind"] = last.cause == StructuralCause::Support ? "support_loss" : last.cause == StructuralCause::Impact ? "impact" : "overload";
        event["x"] = last.x; event["y"] = last.y;
        event["turn"] = static_cast<std::int64_t>(last.tick);
        event["id"] = last.join < plan.joins.size() ? String::utf8(plan.joins[last.join].id.c_str()) : String();
        event["speed"] = last.speed; event["load"] = last.load;
    }
    out["last_event"] = event;
    return out;
}
