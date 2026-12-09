constexpr auto kMaterialKernels = [] {
    std::array<RuleKernel, 256> result{};
    for (std::size_t value = 0; value < result.size(); ++value)
        result[value] = material_definition(static_cast<Material>(value)).kernel;
    return result;
}();
