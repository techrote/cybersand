// Shared stage-three Water selection. Pair chemistry has already completed.
            // Stage 1 chemistry above is shared; only motion/quantity (stage 3)
            // differs. No fallback: each candidate selects its actual law.
            if (pressure_ != nullptr) return update_water_pressure(x, y, effects);
            if (water_cellular_yield_) return update_water_cellular_yield(x, y, effects);
            if (inertial_family(Material::Water)) return update_inertial(material,x,y,effects);
            return update_water(x, y, effects);
