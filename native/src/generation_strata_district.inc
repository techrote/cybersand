// Opt-in schema-4 native hierarchy. The prepared programme owns only a bounded
// role lattice; all material mapping and coordinate-domain checks remain GEN-007.
class StrataDistrictHierarchy final : public FeatureSampler {
    RectI64 bounds_;
    strata_district::Plan plan_;
    std::array<Material,6> roles_;
    static strata_district::Settings settings(const ModuleInstance& i, std::uint64_t seed) {
        module_keys(i, {"family","bay_width","floor_height","wall","density","variation",
            "wall_material","floor_material","accent_material","window_material","shaft_material"});
        require(i.bounds.width>=128 && i.bounds.width<=8192 && i.bounds.height>=128 && i.bounds.height<=2048,
            "strata district exceeds detached native sampler dimensions");
        return {static_cast<int>(i.bounds.width),static_cast<int>(i.bounds.height),
            static_cast<int>(module_parameter(i,"bay_width",64,32,192)),
            static_cast<int>(module_parameter(i,"floor_height",64,32,192)),
            static_cast<int>(module_parameter(i,"wall",3,2,5)),
            static_cast<int>(module_parameter(i,"density",2,1,3)),
            static_cast<strata_district::Family>(static_cast<unsigned>(module_parameter(i,"family",0,0,5))),
            seed,module_parameter(i,"variation",1,0,1)!=0};
    }
public:
    StrataDistrictHierarchy(const ModuleInstance& i,std::uint64_t seed)
        : bounds_(i.bounds), plan_(settings(i,seed)),
          roles_{Material::Empty,
              structural_module_material(i,"wall_material",Material::ReinforcedConcrete),
              structural_module_material(i,"floor_material",Material::SteelGrating),
              structural_module_material(i,"accent_material",Material::NeonAmber),
              structural_module_material(i,"window_material",Material::FrostedGlass),
              structural_module_material(i,"shaft_material",Material::SteelPlate)} {}
    std::optional<Material> sample(const ModuleContext& c,Material) const override {
        const auto x=c.x-bounds_.x,y=c.y-bounds_.y;
        if(x<0||y<0||x>=bounds_.width||y>=bounds_.height) return std::nullopt;
        return roles_[static_cast<std::size_t>(plan_.sample(static_cast<int>(x),static_cast<int>(y)))];
    }
};
