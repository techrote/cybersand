#include "cyber_world_generator.hpp"

#include "cybersand/material_finish.hpp"

#include <godot_cpp/classes/json.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <godot_cpp/variant/packed_float32_array.hpp>
#include <godot_cpp/variant/packed_float64_array.hpp>
#include <godot_cpp/variant/packed_string_array.hpp>
#include <godot_cpp/variant/packed_vector2_array.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>
#include <godot_cpp/variant/string.hpp>

#include <algorithm>
#include <charconv>
#include <cmath>
#include <cstring>
#include <initializer_list>
#include <limits>
#include <map>
#include <set>
#include <stdexcept>
#include <string>
#include <tuple>

namespace godot {
namespace {
namespace gen = cybersand::generation;

[[noreturn]] void invalid(const std::string& context, const char* message) {
    throw std::invalid_argument(context + ": " + message);
}

std::string string_value(const Variant& value, const std::string& context) {
    if (value.get_type() != Variant::STRING && value.get_type() != Variant::STRING_NAME)
        invalid(context, "expected a string");
    const String text = value;
    if (text.length() > 256) invalid(context, "string exceeds 256 characters");
    for (std::int64_t index = 0; index < text.length(); ++index)
        if (text[index] == U'\0') invalid(context, "embedded NUL in string");
    const auto encoded = text.utf8();
    return std::string(encoded.get_data(), static_cast<std::size_t>(encoded.length()));
}

Dictionary dictionary_value(const Variant& value, const std::string& context) {
    if (value.get_type() != Variant::DICTIONARY) invalid(context, "expected a dictionary");
    return value;
}

Array array_value(const Variant& value, std::size_t capacity, const std::string& context) {
    if (value.get_type() != Variant::ARRAY) invalid(context, "expected an array");
    const Array array = value;
    if (static_cast<std::uint64_t>(array.size()) > capacity)
        invalid(context, "array exceeds its declared capacity");
    return array;
}

double number_value(const Variant& value, const std::string& context) {
    if (value.get_type() != Variant::INT && value.get_type() != Variant::FLOAT)
        invalid(context, "expected a finite number");
    const double number = value;
    if (!std::isfinite(number)) invalid(context, "expected a finite number");
    return number;
}

std::int64_t integer_value(const Variant& value, const std::string& context) {
    if (value.get_type() == Variant::INT) return static_cast<std::int64_t>(value);
    const double number = number_value(value, context);
    // JSON imports may represent integers as doubles. Accept exact integral
    // values only within the interoperable 53-bit domain, never a rounded seed.
    if (std::trunc(number) != number || number < -9007199254740991.0 ||
        number > 9007199254740991.0)
        invalid(context, "expected an exact integer (JSON numbers are limited to 53 bits)");
    return static_cast<std::int64_t>(number);
}

std::int64_t bounded_integer(const Variant& value, std::int64_t minimum,
                             std::int64_t maximum, const std::string& context) {
    const auto number = integer_value(value, context);
    if (number < minimum || number > maximum) invalid(context, "integer is outside its domain");
    return number;
}

void fields(const Dictionary& dictionary, std::initializer_list<const char*> allowed,
            const std::string& context) {
    if (static_cast<std::uint64_t>(dictionary.size()) > allowed.size())
        invalid(context, "too many fields or an unknown field");
    const Array keys = dictionary.keys();
    for (std::int64_t index = 0; index < keys.size(); ++index) {
        const auto key = string_value(keys[index], context);
        if (std::none_of(allowed.begin(), allowed.end(), [&](const char* candidate) {
                return key == candidate;
            })) throw std::invalid_argument(context + ": unknown field '" + key + "'");
    }
}

Variant required(const Dictionary& dictionary, const char* name, const std::string& context) {
    if (!dictionary.has(name)) throw std::invalid_argument(context + ": missing '" + name + "'");
    return dictionary[name];
}

std::vector<std::string> strings(const Variant& value, std::size_t capacity,
                               const std::string& context) {
    const auto array = array_value(value, capacity, context);
    std::vector<std::string> result;
    result.reserve(static_cast<std::size_t>(array.size()));
    for (std::int64_t index = 0; index < array.size(); ++index)
        result.push_back(string_value(array[index], context));
    return result;
}

std::vector<gen::ParameterEdit> parameter_edits(const Variant& value,
                                              const std::string& context) {
    const auto dictionary = dictionary_value(value, context);
    if (dictionary.size() > 12) invalid(context, "too many parameters");
    const auto keys = dictionary.keys();
    std::vector<gen::ParameterEdit> result;
    for (std::int64_t index = 0; index < keys.size(); ++index) {
        const auto key = string_value(keys[index], context);
        const auto parameter = gen::parse_parameter(key);
        if (!parameter) throw std::invalid_argument(context + ": unknown parameter '" + key + "'");
        result.push_back({*parameter, number_value(dictionary[keys[index]], context + "." + key)});
    }
    return result;
}

void apply_parameters(gen::Parameters& parameters, const std::vector<gen::ParameterEdit>& edits) {
    for (const auto& edit : edits) {
        switch (edit.parameter) {
            case gen::Parameter::SurfaceY: parameters.surface_y = edit.value; break;
            case gen::Parameter::Relief: parameters.relief = edit.value; break;
            case gen::Parameter::FeatureScale: parameters.feature_scale = edit.value; break;
            case gen::Parameter::CaveThreshold: parameters.cave_threshold = edit.value; break;
            case gen::Parameter::StrataPeriod: parameters.strata_period = edit.value; break;
            case gen::Parameter::Warp: parameters.warp = edit.value; break;
            case gen::Parameter::CorridorWidth: parameters.corridor_width = edit.value; break;
            case gen::Parameter::DistrictSize: parameters.district_size = edit.value; break;
            case gen::Parameter::RoomSize: parameters.room_size = edit.value; break;
            case gen::Parameter::WallThickness: parameters.wall_thickness = edit.value; break;
            case gen::Parameter::Detail: parameters.detail = edit.value; break;
            case gen::Parameter::FluidLevel: parameters.fluid_level = edit.value; break;
        }
    }
}

gen::Candidate candidate_value(const Variant& value, const std::string& context) {
    const auto candidate = gen::parse_candidate(string_value(value, context));
    if (!candidate) invalid(context, "unknown generation candidate");
    return *candidate;
}

cybersand::Material material_value(const Variant& value, const std::string& context) {
    const auto number = bounded_integer(value, 0, 65535, context);          // the whole ID; the catalogue says which exist
    if (!cybersand::valid_material(static_cast<std::uint16_t>(number)))
        invalid(context, "invalid material identifier");
    return static_cast<cybersand::Material>(number);
}

cybersand::RectI64 bounds_value(const Variant& value, const std::string& context) {
    const auto array = array_value(value, 4, context);
    if (array.size() != 4) invalid(context, "expected [x,y,width,height]");
    return {integer_value(array[0], context), integer_value(array[1], context),
            integer_value(array[2], context), integer_value(array[3], context)};
}

std::vector<gen::Point> points_value(const Variant& value, std::size_t capacity,
                                     const std::string& context) {
    const auto array = array_value(value, capacity, context);
    std::vector<gen::Point> result;
    result.reserve(static_cast<std::size_t>(array.size()));
    for (std::int64_t index = 0; index < array.size(); ++index) {
        const auto point = array_value(array[index], 2, context);
        if (point.size() != 2) invalid(context, "each point must be [x,y]");
        result.push_back({number_value(point[0], context), number_value(point[1], context)});
    }
    return result;
}

gen::ThemeSelection themes_value(const Variant& value, std::size_t capacity,
                                  const std::string& context) {
    const auto dictionary = dictionary_value(value, context);
    fields(dictionary, {"weights", "exclude"}, context);
    gen::ThemeSelection selection{{}, {}};
    if (dictionary.has("weights")) {
        const auto weights = dictionary_value(dictionary["weights"], context + ".weights");
        if (static_cast<std::uint64_t>(weights.size()) > capacity)
            invalid(context, "too many theme weights");
        const auto keys = weights.keys();
        for (std::int64_t index = 0; index < keys.size(); ++index)
            selection.weights.push_back({string_value(keys[index], context),
                                         number_value(weights[keys[index]], context)});
    }
    if (dictionary.has("exclude")) selection.exclude = strings(dictionary["exclude"], capacity, context);
    return selection;
}

int priority_value(const Dictionary& dictionary, const std::string& context) {
    return dictionary.has("priority") ? static_cast<int>(bounded_integer(dictionary["priority"],
        std::numeric_limits<int>::min(), std::numeric_limits<int>::max(), context + ".priority")) : 0;
}

// The schema-2 category address is exact, including values outside JSON's
// floating-point integer range. Decimal coordinates and a fixed hexadecimal
// namespace survive serialization without passing through a double.
std::int64_t exact_signed_value(const Variant& value, const std::string& context) {
    if (value.get_type() != Variant::STRING) return integer_value(value, context);
    const auto text = string_value(value, context);
    std::int64_t result{};
    const auto parsed = std::from_chars(text.data(), text.data() + text.size(), result, 10);
    if (text.empty() || parsed.ec != std::errc{} || parsed.ptr != text.data() + text.size())
        invalid(context, "expected a signed decimal integer string");
    return result;
}

std::uint64_t exact_unsigned_value(const Variant& value, const std::string& context) {
    if (value.get_type() != Variant::STRING) {
        const auto number = integer_value(value, context);
        if (number < 0) invalid(context, "unsigned identity cannot be negative");
        return static_cast<std::uint64_t>(number);
    }
    const auto text = string_value(value, context);
    if (text.size() != 16 || std::any_of(text.begin(), text.end(), [](char digit) {
            return !(digit >= '0' && digit <= '9') && !(digit >= 'a' && digit <= 'f');
        })) invalid(context, "expected exactly 16 lowercase hexadecimal digits");
    std::uint64_t result{};
    const auto parsed = std::from_chars(text.data(), text.data() + text.size(), result, 16);
    if (parsed.ec != std::errc{} || parsed.ptr != text.data() + text.size())
        invalid(context, "invalid unsigned hexadecimal identity");
    return result;
}

gen::SpatialType spatial_type_value(const Variant& value, const std::string& context) {
    const auto type = gen::parse_spatial_type(string_value(value, context));
    if (!type) invalid(context, "unknown spatial value type");
    return *type;
}

gen::SpatialValue spatial_value(const Variant& input, const std::string& context) {
    const auto value = dictionary_value(input, context);
    fields(value, {"type", "x", "y", "category"}, context);
    gen::SpatialValue result;
    result.type = spatial_type_value(required(value, "type", context), context + ".type");
    if (result.type == gen::SpatialType::Category) {
        if (value.has("x") || value.has("y")) invalid(context, "category values use an exact category address");
        const auto category = dictionary_value(required(value, "category", context), context + ".category");
        fields(category, {"x", "y", "domain"}, context + ".category");
        result.category.x = exact_signed_value(required(category, "x", context), context + ".category.x");
        result.category.y = exact_signed_value(required(category, "y", context), context + ".category.y");
        result.category.domain = exact_unsigned_value(required(category, "domain", context), context + ".category.domain");
    } else {
        if (value.has("category")) invalid(context, "numeric values cannot carry a category address");
        if (value.has("x")) result.x = number_value(value["x"], context + ".x");
        if (value.has("y")) {
            if (result.type != gen::SpatialType::Vector2) invalid(context, "only a vector2 value has a y component");
            result.y = number_value(value["y"], context + ".y");
        }
    }
    return result;
}

std::map<std::string, std::string> string_bindings(const Variant& value, const std::string& context) {
    const auto dictionary = dictionary_value(value, context);
    if (dictionary.size() > 32) invalid(context, "too many bindings");
    std::map<std::string, std::string> result;
    const auto keys = dictionary.keys();
    for (std::int64_t index = 0; index < keys.size(); ++index)
        result.emplace(string_value(keys[index], context), string_value(dictionary[keys[index]], context));
    return result;
}

std::vector<gen::SpatialNode> spatial_nodes(const Variant& value, const std::string& context) {
    const auto array = array_value(value, gen::kMaxSpatialNodes, context);
    std::vector<gen::SpatialNode> result;
    result.reserve(static_cast<std::size_t>(array.size()));
    for (std::int64_t index = 0; index < array.size(); ++index) {
        // Avoid rvalue concatenation's newer libstdc++ cold replacement path.
        std::string row_context(context);
        row_context.push_back('[');
        row_context.append(std::to_string(index));
        row_context.push_back(']');
        const auto item = dictionary_value(array[index], row_context);
        fields(item, {"id", "kind", "inputs", "parameters", "sampling_scale", "value", "unit_power",
                      "reference", "parameter_bindings"}, row_context);
        gen::SpatialNode node;
        node.id = string_value(required(item, "id", row_context), row_context + ".id");
        const auto kind = gen::parse_spatial_kind(string_value(required(item, "kind", row_context), row_context + ".kind"));
        if (!kind) invalid(row_context + ".kind", "unknown spatial operator");
        node.kind = *kind;
        if (item.has("inputs")) node.inputs = strings(item["inputs"], gen::kMaxSpatialNodes, row_context + ".inputs");
        if (item.has("parameters")) {
            const auto parameters = dictionary_value(item["parameters"], row_context + ".parameters");
            if (parameters.size() > 32) invalid(row_context + ".parameters", "too many parameters");
            const auto keys = parameters.keys();
            for (std::int64_t key = 0; key < keys.size(); ++key)
                node.parameters.emplace(string_value(keys[key], row_context), number_value(parameters[keys[key]], row_context));
        }
        if (item.has("sampling_scale")) node.sampling_scale = static_cast<std::uint32_t>(
            bounded_integer(item["sampling_scale"], 1, 64, row_context + ".sampling_scale"));
        if (item.has("value")) node.value = spatial_value(item["value"], row_context + ".value");
        if (item.has("unit_power")) node.unit_power = static_cast<std::int32_t>(
            bounded_integer(item["unit_power"], -8, 8, row_context + ".unit_power"));
        if (item.has("reference")) node.reference = string_value(item["reference"], row_context + ".reference");
        if (item.has("parameter_bindings")) node.parameter_bindings = string_bindings(item["parameter_bindings"], row_context + ".parameter_bindings");
        result.push_back(std::move(node));
    }
    return result;
}

std::vector<gen::SpatialInstance> spatial_instances(const Variant& value, const std::string& context) {
    const auto array = array_value(value, gen::kMaxSpatialNodes, context);
    std::vector<gen::SpatialInstance> result;
    result.reserve(static_cast<std::size_t>(array.size()));
    for (std::int64_t index = 0; index < array.size(); ++index) {
        const auto item = dictionary_value(array[index], context);
        fields(item, {"id", "subgraph", "bindings", "parameter_bindings"}, context);
        gen::SpatialInstance instance;
        instance.id = string_value(required(item, "id", context), context + ".id");
        instance.subgraph = string_value(required(item, "subgraph", context), context + ".subgraph");
        if (item.has("bindings")) {
            const auto bindings = dictionary_value(item["bindings"], context + ".bindings");
            if (bindings.size() > 32) invalid(context + ".bindings", "too many parameter bindings");
            const auto keys = bindings.keys();
            for (std::int64_t key = 0; key < keys.size(); ++key)
                instance.bindings.emplace(string_value(keys[key], context), spatial_value(bindings[keys[key]], context + ".binding"));
        }
        if (item.has("parameter_bindings")) instance.parameter_bindings = string_bindings(item["parameter_bindings"], context + ".parameter_bindings");
        result.push_back(std::move(instance));
    }
    return result;
}

gen::SpatialDefinition spatial_definition(const Variant& input) {
    const auto definition = dictionary_value(input, "spatial");
    fields(definition, {"nodes", "subgraphs", "instances", "geometries", "assignments"}, "spatial");
    gen::SpatialDefinition result;
    if (definition.has("nodes")) result.nodes = spatial_nodes(definition["nodes"], "spatial.nodes");
    if (definition.has("instances")) result.instances = spatial_instances(definition["instances"], "spatial.instances");
    if (definition.has("subgraphs")) {
        const auto array = array_value(definition["subgraphs"], gen::kMaxSpatialNodes, "spatial.subgraphs");
        for (std::int64_t index = 0; index < array.size(); ++index) {
            const auto item = dictionary_value(array[index], "spatial.subgraph");
            fields(item, {"id", "parameters", "nodes", "instances", "outputs"}, "spatial.subgraph");
            gen::SpatialSubgraph subgraph;
            subgraph.id = string_value(required(item, "id", "spatial.subgraph"), "spatial.subgraph.id");
            if (item.has("parameters")) {
                const auto parameters = array_value(item["parameters"], 32, "spatial.subgraph.parameters");
                for (std::int64_t parameter_index = 0; parameter_index < parameters.size(); ++parameter_index) {
                    const auto parameter = dictionary_value(parameters[parameter_index], "spatial.parameter");
                    fields(parameter, {"id", "type", "unit_power", "default"}, "spatial.parameter");
                    gen::SpatialParameter parsed;
                    parsed.id = string_value(required(parameter, "id", "spatial.parameter"), "spatial.parameter.id");
                    parsed.type = spatial_type_value(required(parameter, "type", "spatial.parameter"), "spatial.parameter.type");
                    if (parameter.has("unit_power")) parsed.unit_power = static_cast<std::int32_t>(
                        bounded_integer(parameter["unit_power"], -8, 8, "spatial.parameter.unit_power"));
                    if (parameter.has("default")) parsed.default_value = spatial_value(parameter["default"], "spatial.parameter.default");
                    subgraph.parameters.push_back(std::move(parsed));
                }
            }
            if (item.has("nodes")) subgraph.nodes = spatial_nodes(item["nodes"], "spatial.subgraph.nodes");
            if (item.has("instances")) subgraph.instances = spatial_instances(item["instances"], "spatial.subgraph.instances");
            subgraph.outputs = string_bindings(required(item, "outputs", "spatial.subgraph"), "spatial.subgraph.outputs");
            result.subgraphs.push_back(std::move(subgraph));
        }
    }
    if (definition.has("geometries")) {
        const auto array = array_value(definition["geometries"], gen::kMaxSpatialNodes, "spatial.geometries");
        for (std::int64_t index = 0; index < array.size(); ++index) {
            const auto item = dictionary_value(array[index], "spatial.geometry");
            fields(item, {"id", "points", "closed"}, "spatial.geometry");
            gen::SpatialGeometry geometry;
            geometry.id = string_value(required(item, "id", "spatial.geometry"), "spatial.geometry.id");
            for (const auto& point : points_value(required(item, "points", "spatial.geometry"),
                                                  gen::spatial::kMaxGeometryPoints, "spatial.geometry.points"))
                geometry.points.push_back({point.x, point.y});
            if (item.has("closed")) {
                if (item["closed"].get_type() != Variant::BOOL) invalid("spatial.geometry.closed", "expected a boolean");
                geometry.closed = static_cast<bool>(item["closed"]);
            }
            result.geometries.push_back(std::move(geometry));
        }
    }
    if (definition.has("assignments")) {
        const auto array = array_value(definition["assignments"], gen::kMaxSpatialNodes, "spatial.assignments");
        for (std::int64_t index = 0; index < array.size(); ++index) {
            const auto item = dictionary_value(array[index], "spatial.assignment");
            fields(item, {"id", "specification", "limits"}, "spatial.assignment");
            gen::SpatialAssignment assignment;
            assignment.id = string_value(required(item, "id", "spatial.assignment"), "spatial.assignment.id");
            const auto spec = dictionary_value(required(item, "specification", "spatial.assignment"), "spatial.assignment.specification");
            fields(spec, {"width", "height", "cell_size", "origin_x", "origin_y", "seed", "categories",
                          "adjacency", "domains", "wrap_x", "wrap_y"}, "spatial.assignment.specification");
            auto& parsed = assignment.specification;
            if (spec.has("width")) parsed.width = static_cast<std::uint32_t>(bounded_integer(spec["width"], 1, 16, "assignment.width"));
            if (spec.has("height")) parsed.height = static_cast<std::uint32_t>(bounded_integer(spec["height"], 1, 16, "assignment.height"));
            if (spec.has("cell_size")) parsed.cell_size = static_cast<std::uint32_t>(bounded_integer(spec["cell_size"], 1, 4096, "assignment.cell_size"));
            if (spec.has("origin_x")) parsed.origin_x = number_value(spec["origin_x"], "assignment.origin_x");
            if (spec.has("origin_y")) parsed.origin_y = number_value(spec["origin_y"], "assignment.origin_y");
            if (spec.has("seed")) parsed.seed = exact_unsigned_value(spec["seed"], "assignment.seed");
            const auto categories = array_value(required(spec, "categories", "assignment"), gen::spatial::kMaxRegionCategories, "assignment.categories");
            for (std::int64_t category = 0; category < categories.size(); ++category)
                parsed.categories.push_back(exact_unsigned_value(categories[category], "assignment.category"));
            const auto adjacency = array_value(required(spec, "adjacency", "assignment"), 4, "assignment.adjacency");
            if (adjacency.size() != 4) invalid("assignment.adjacency", "expected four direction rows: right, down, left, up");
            for (std::int64_t direction = 0; direction < 4; ++direction) {
                const auto row = array_value(adjacency[direction], gen::spatial::kMaxRegionCategories, "assignment.adjacency.row");
                if (row.size() != categories.size()) invalid("assignment.adjacency.row", "one exact mask per declared category is required");
                for (std::int64_t category = 0; category < row.size(); ++category)
                    parsed.adjacency[static_cast<std::size_t>(direction)][static_cast<std::size_t>(category)] =
                        static_cast<std::uint16_t>(bounded_integer(row[category], 0, 65535, "assignment.adjacency.mask"));
            }
            if (spec.has("domains")) {
                const auto domains = array_value(spec["domains"], gen::spatial::kMaxRegionCells, "assignment.domains");
                for (std::int64_t cell = 0; cell < domains.size(); ++cell)
                    parsed.domains.push_back(static_cast<std::uint16_t>(bounded_integer(domains[cell], 1, 65535, "assignment.domain")));
            }
            if (spec.has("wrap_x")) {
                if (spec["wrap_x"].get_type() != Variant::BOOL) invalid("assignment.wrap_x", "expected a boolean");
                parsed.wrap_x = static_cast<bool>(spec["wrap_x"]);
            }
            if (spec.has("wrap_y")) {
                if (spec["wrap_y"].get_type() != Variant::BOOL) invalid("assignment.wrap_y", "expected a boolean");
                parsed.wrap_y = static_cast<bool>(spec["wrap_y"]);
            }
            if (item.has("limits")) {
                const auto limits = dictionary_value(item["limits"], "assignment.limits");
                fields(limits, {"max_work", "max_scratch_bytes"}, "assignment.limits");
                if (limits.has("max_work")) assignment.limits.max_work = static_cast<std::uint64_t>(
                    bounded_integer(limits["max_work"], 1, static_cast<std::int64_t>(gen::spatial::kMaxRegionSolverWork), "assignment.limits.max_work"));
                if (limits.has("max_scratch_bytes")) assignment.limits.max_scratch_bytes = static_cast<std::size_t>(
                    bounded_integer(limits["max_scratch_bytes"], 1, static_cast<std::int64_t>(assignment.limits.max_scratch_bytes), "assignment.limits.max_scratch_bytes"));
            }
            result.assignments.push_back(std::move(assignment));
        }
    }
    return result;
}

#include "generation_grammar_adapter.inc"
#include "generation_planes_adapter.inc"

gen::PlacesWindow places_window(const Variant& value) {
    namespace pl = gen::places;
    const auto input = dictionary_value(value, "places");
    fields(input, {"x", "width", "families", "eras", "relief", "scale", "wear", "cladding", "water", "skyline", "depth", "mixing", "rock", "districts", "catalogue", "planner", "sky", "edition"}, "places");
    // A recipe that says which planner laid it out is only ever continued by that planner.
    if (input.has("planner")) if (const auto by = bounded_integer(input["planner"], 1, 1000000, "places.planner"); by != pl::kPlacesVersion) {
        // Append instead of prefixing a temporary string to keep the Linux GLIBCXX_3.4.30 floor.
        std::string message = "this land was laid out by planner ";
        message += std::to_string(by);
        message += "; planner ";
        message += std::to_string(pl::kPlacesVersion);
        message += " would draw other land beside it. The saved map is not affected";
        throw std::invalid_argument(message);
    }
    gen::PlacesWindow window;
    if (input.has("x")) window.x = static_cast<std::int32_t>(bounded_integer(input["x"], -pl::kReach + 8192, pl::kReach - 8192, "places.x"));
    if (input.has("width")) window.width = static_cast<std::int32_t>(bounded_integer(input["width"], 64, 8192, "places.width"));
    if (input.has("edition")) {
        fields(input, {"x", "width", "sky", "planner", "edition"}, "finite site");
        window.settings.edition = string_value(input["edition"], "places.edition");
        if (window.settings.edition.empty()) throw std::invalid_argument("missing site edition");
    }
    if (input.has("sky")) window.settings.sky = static_cast<int>(bounded_integer(input["sky"], 0, pl::kSky, "places.sky"));
    if (window.settings.sky % 64 != 0 || static_cast<std::int64_t>(window.width) * (pl::kDepth + window.settings.sky) > pl::kMaxCells) throw std::invalid_argument("places.sky comes in steps of 64 rows, and the whole canvas holds at most 8388608 cells");
    // An author's own document comes first: everything below may name what it adds.
    window.settings.catalogue = pl::shipped_catalogue();
    if (input.has("catalogue")) window.settings.catalogue = pl::extend_catalogue(window.settings.catalogue, JSON::stringify(dictionary_value(input["catalogue"], "places.catalogue"), String(), false).utf8().get_data());
    const auto& catalogue = *window.settings.catalogue;
    // Naming any family or era leaves the unnamed ones out.
    if (input.has("families")) {
        const auto rows = dictionary_value(input["families"], "places.families");
        const Array names = rows.keys();
        for (int64_t i = 0; i < names.size(); ++i) {
            const auto name = string_value(names[i], "places.families");
            const int kind = pl::kind_index(catalogue, name);
            if (kind < 0) throw std::invalid_argument("places.families names no kind of place: " + name);
            if (kind >= static_cast<int>(pl::kFamilies)) window.settings.kinds[name] = number_value(rows[names[i]], "places.families." + name);
        }
        for (std::size_t i = 0; i < pl::kFamilies; ++i) {
            const auto* key = pl::family_name(static_cast<pl::Family>(i));
            window.settings.families[i] = rows.has(key) ? number_value(rows[key], std::string("places.families.") + key) : 0.0;
        }
    }
    if (input.has("eras")) {
        const auto rows = dictionary_value(input["eras"], "places.eras");
        fields(rows, {"masonry", "civic", "concrete"}, "places.eras");
        for (std::size_t i = 0; i < pl::kEras; ++i) {
            const auto* key = pl::era_name(static_cast<pl::Era>(i));
            window.settings.eras[i] = rows.has(key) ? number_value(rows[key], std::string("places.eras.") + key) : 0.0;
        }
    }
    auto& s = window.settings;
    for (const auto& [key, target] : std::initializer_list<std::pair<const char*, double*>>{{"relief", &s.relief}, {"scale", &s.scale},
            {"wear", &s.wear}, {"cladding", &s.cladding}, {"water", &s.water},
            {"skyline", &s.skyline}, {"depth", &s.depth}, {"mixing", &s.mixing}, {"rock", &s.rock}})
        if (input.has(key)) *target = number_value(input[key], std::string("places.") + key);
    // Districts the author has settled: {"3": {"family": "power", "form": "mountain", "era": "civic"}}. What is not named is still the seed's.
    if (input.has("districts")) {
        const auto rows = dictionary_value(input["districts"], "places.districts");
        const Array keys = rows.keys();
        if (keys.size() > static_cast<int64_t>(pl::kMaxPins)) throw std::invalid_argument("places.districts holds at most 64 entries");
        const auto named = [](const Dictionary& row, const char* key, int count, auto name) {
            if (!row.has(key)) return -1;
            if (row[key].get_type() != Variant::STRING) throw std::invalid_argument(std::string("places.districts ") + key + " must be a name");
            const String wanted = row[key];
            for (int i = 0; i < count; ++i) if (wanted == String(name(i))) return i;
            throw std::invalid_argument(std::string("places.districts names an unknown ") + key + ": " + wanted.utf8().get_data());
        };
        for (int64_t i = 0; i < keys.size(); ++i) {
            const String key = keys[i];
            if (!key.is_valid_int()) throw std::invalid_argument("places.districts is keyed by district number");
            const auto row = dictionary_value(rows[keys[i]], "places.districts entry");
            fields(row, {"family", "form", "era"}, "places.districts entry");
            pl::Settings::Pin pin;
            pin.index = key.to_int();
            if (row.has("family")) { const auto name = string_value(row["family"], "places.districts family"); pin.family = pl::kind_index(catalogue, name); if (pin.family < 0) throw std::invalid_argument("places.districts names an unknown family: " + name); }
            pin.era = named(row, "era", static_cast<int>(pl::kEras), [](int n) { return pl::era_name(static_cast<pl::Era>(n)); });
            if (row.has("form") && pin.family < 0) throw std::invalid_argument("places.districts needs a family to choose a form of");
            if (row.has("form")) { const auto name = string_value(row["form"], "places.districts form"); pin.form = pl::variant_index(catalogue, pin.family, name); if (pin.form < 0) throw std::invalid_argument("places.districts names an unknown form: " + name); }
            s.pins.push_back(pin);
        }
    }
    return window;
}

gen::Recipe parse_recipe(const Dictionary& input, std::uint64_t revision) {
    fields(input, {"schema", "seed", "chunk_size", "candidate", "parameters", "themes",
                   "strokes", "paths", "overrides", "modules", "limits", "catalogue",
                   "fields", "aggregates", "modifiers", "spatial", "spatial_limits", "grammar", "semantic_planes", "architecture", "places"}, "recipe");
    gen::Recipe recipe;
    recipe.revision = revision;
    if (input.has("schema")) recipe.schema = static_cast<std::uint32_t>(bounded_integer(
        input["schema"], 1, gen::kPlacesSchemaVersion, "schema"));
    if (recipe.schema < 2 && (input.has("spatial") || input.has("spatial_limits")))
        invalid("recipe.schema", "typed spatial declarations require schema 2, 3 or 4");
    if (input.has("grammar")) {
        if (recipe.schema < 3) invalid("recipe.schema", "semantic hierarchy requires schema 3 or 4");
        recipe.grammar = grammar_definition(input["grammar"]);
    }
    if (input.has("architecture")) {
        if (recipe.schema < gen::kArchitecturalSchemaVersion)
            invalid("recipe.schema", "architectural controls require opt-in schema 4 or 5");
        const auto architecture = dictionary_value(input["architecture"], "architecture");
        fields(architecture, {"version", "automatic_tunnels", "automatic_doors", "door_width"}, "architecture");
        recipe.architecture.version = static_cast<std::uint32_t>(bounded_integer(
            required(architecture, "version", "architecture"), 1, 1, "architecture.version"));
        for (const auto* key : {"automatic_tunnels", "automatic_doors"}) {
            if (!architecture.has(key)) continue;
            if (architecture[key].get_type() != Variant::BOOL)
                invalid(std::string("architecture.") + key, "expected a boolean");
            if (std::string(key) == "automatic_tunnels")
                recipe.architecture.automatic_tunnels = static_cast<bool>(architecture[key]);
            else recipe.architecture.automatic_doors = static_cast<bool>(architecture[key]);
        }
        if (architecture.has("door_width")) recipe.architecture.door_width = static_cast<std::uint32_t>(
            bounded_integer(architecture["door_width"], 0, 64, "architecture.door_width"));
    }
    if (input.has("seed")) recipe.seed = static_cast<std::uint64_t>(bounded_integer(
        input["seed"], 0, std::numeric_limits<std::int64_t>::max(), "seed"));
    if (input.has("chunk_size")) recipe.chunk_size = static_cast<std::int32_t>(bounded_integer(
        input["chunk_size"], 8, 256, "chunk_size"));
    if (input.has("candidate")) recipe.candidate = candidate_value(input["candidate"], "candidate");
    if (input.has("places")) recipe.places = places_window(input["places"]);
    if (input.has("parameters")) apply_parameters(recipe.parameters, parameter_edits(input["parameters"], "parameters"));
    if (input.has("spatial")) recipe.spatial = spatial_definition(input["spatial"]);
    if (input.has("spatial_limits")) {
        const auto limits = dictionary_value(input["spatial_limits"], "spatial_limits");
        fields(limits, {"max_nodes", "max_depth", "max_operations_per_sample", "max_preparation_operations", "max_preparation_bytes"}, "spatial_limits");
        const auto bound = [&](const char* name, std::uint64_t maximum) {
            return limits.has(name) ? static_cast<std::uint64_t>(bounded_integer(limits[name], 1,
                static_cast<std::int64_t>(maximum), std::string("spatial_limits.") + name)) : maximum;
        };
        recipe.spatial_limits.max_nodes = static_cast<std::size_t>(bound("max_nodes", recipe.spatial_limits.max_nodes));
        recipe.spatial_limits.max_depth = static_cast<std::size_t>(bound("max_depth", recipe.spatial_limits.max_depth));
        recipe.spatial_limits.max_operations_per_sample = bound("max_operations_per_sample", recipe.spatial_limits.max_operations_per_sample);
        recipe.spatial_limits.max_preparation_operations = bound("max_preparation_operations", recipe.spatial_limits.max_preparation_operations);
        recipe.spatial_limits.max_preparation_bytes = static_cast<std::size_t>(bound("max_preparation_bytes", recipe.spatial_limits.max_preparation_bytes));
    }
    if (input.has("limits")) {
        const auto limits = dictionary_value(input["limits"], "limits");
        fields(limits, {"max_themes", "max_strokes", "max_points_per_path", "max_paths",
                        "max_overrides", "max_modules", "max_fields", "max_aggregates",
                        "max_modifiers", "max_operations_per_chunk"}, "limits");
        // The adapter permits tightening the native candidate's construction
        // budgets. A user document cannot expand its own parser/memory bound.
        const auto limit = [&](const char* name, std::size_t maximum) {
            return limits.has(name) ? static_cast<std::size_t>(bounded_integer(limits[name], 1,
                static_cast<std::int64_t>(maximum), std::string("limits.") + name)) : maximum;
        };
        recipe.limits.max_themes = limit("max_themes", recipe.limits.max_themes);
        recipe.limits.max_strokes = limit("max_strokes", recipe.limits.max_strokes);
        recipe.limits.max_points_per_path = limit("max_points_per_path", recipe.limits.max_points_per_path);
        recipe.limits.max_paths = limit("max_paths", recipe.limits.max_paths);
        recipe.limits.max_overrides = limit("max_overrides", recipe.limits.max_overrides);
        recipe.limits.max_modules = limit("max_modules", recipe.limits.max_modules);
        recipe.limits.max_fields = limit("max_fields", recipe.limits.max_fields);
        recipe.limits.max_aggregates = limit("max_aggregates", recipe.limits.max_aggregates);
        recipe.limits.max_modifiers = limit("max_modifiers", recipe.limits.max_modifiers);
        if (limits.has("max_operations_per_chunk")) {
            // Explicit architectural schema-4 projects can compose five
            // independent masked native samplers. Raise ONLY their opt-in
            // charged-work ceiling; schemas 1/2/3 keep the historical 64M cap.
            const auto maximum = recipe.schema >= gen::kArchitecturalSchemaVersion ?
                INT64_C(160000000) : static_cast<std::int64_t>(recipe.limits.max_operations_per_chunk);
            recipe.limits.max_operations_per_chunk = static_cast<std::uint64_t>(
                bounded_integer(limits["max_operations_per_chunk"], 1, maximum,
                    "limits.max_operations_per_chunk"));
        }
    }
    if (input.has("catalogue")) {
        const auto catalogue = array_value(input["catalogue"], recipe.limits.max_themes, "catalogue");
        for (std::int64_t index = 0; index < catalogue.size(); ++index) {
            const auto item = dictionary_value(catalogue[index], "catalogue");
            fields(item, {"id", "parents", "concrete", "palette", "parameters"}, "catalogue");
            gen::Theme theme;
            theme.id = string_value(required(item, "id", "catalogue"), "catalogue.id");
            if (item.has("parents")) theme.parents = strings(item["parents"], recipe.limits.max_themes, "catalogue.parents");
            if (item.has("concrete")) {
                if (item["concrete"].get_type() != Variant::BOOL) invalid("catalogue.concrete", "expected a boolean");
                theme.concrete = static_cast<bool>(item["concrete"]);
            }
            if (item.has("parameters")) theme.parameters = parameter_edits(item["parameters"], "catalogue.parameters");
            if (item.has("palette")) {
                const auto palette = dictionary_value(item["palette"], "catalogue.palette");
                fields(palette, {"rock", "surface", "accent", "fluid"}, "catalogue.palette");
                if (palette.has("rock")) theme.palette.rock = material_value(palette["rock"], "palette.rock");
                if (palette.has("surface")) theme.palette.surface = material_value(palette["surface"], "palette.surface");
                if (palette.has("accent")) theme.palette.accent = material_value(palette["accent"], "palette.accent");
                if (palette.has("fluid")) theme.palette.fluid = material_value(palette["fluid"], "palette.fluid");
            }
            recipe.catalogue.push_back(std::move(theme));
        }
    }
    if (input.has("themes")) recipe.themes = themes_value(input["themes"], recipe.limits.max_themes, "themes");
    if (input.has("strokes")) {
        const auto array = array_value(input["strokes"], recipe.limits.max_strokes, "strokes");
        for (std::int64_t index = 0; index < array.size(); ++index) {
            const auto item = dictionary_value(array[index], "stroke");
            fields(item, {"id", "points", "radius", "strength", "falloff", "priority", "themes", "parameters"}, "stroke");
            gen::BrushStroke stroke;
            stroke.id = string_value(required(item, "id", "stroke"), "stroke.id");
            stroke.points = points_value(required(item, "points", "stroke"), recipe.limits.max_points_per_path, "stroke.points");
            if (item.has("radius")) stroke.radius = number_value(item["radius"], "stroke.radius");
            if (item.has("strength")) stroke.strength = number_value(item["strength"], "stroke.strength");
            if (item.has("falloff")) stroke.falloff = number_value(item["falloff"], "stroke.falloff");
            stroke.priority = priority_value(item, "stroke");
            if (item.has("themes")) stroke.themes = themes_value(item["themes"], recipe.limits.max_themes, "stroke.themes");
            if (item.has("parameters")) stroke.parameters = parameter_edits(item["parameters"], "stroke.parameters");
            recipe.strokes.push_back(std::move(stroke));
        }
    }
    if (input.has("paths")) {
        const auto array = array_value(input["paths"], recipe.limits.max_paths, "paths");
        for (std::int64_t index = 0; index < array.size(); ++index) {
            const auto item = dictionary_value(array[index], "path");
            fields(item, {"id", "points", "width", "material", "priority"}, "path");
            gen::GuidePath path;
            path.id = string_value(required(item, "id", "path"), "path.id");
            path.points = points_value(required(item, "points", "path"), recipe.limits.max_points_per_path, "path.points");
            if (item.has("width")) path.width = number_value(item["width"], "path.width");
            if (item.has("material")) path.material = material_value(item["material"], "path.material");
            path.priority = priority_value(item, "path");
            recipe.paths.push_back(std::move(path));
        }
    }
    if (input.has("overrides")) {
        const auto array = array_value(input["overrides"], recipe.limits.max_overrides, "overrides");
        for (std::int64_t index = 0; index < array.size(); ++index) {
            const auto item = dictionary_value(array[index], "override");
            fields(item, {"id", "bounds", "material", "candidate", "parameters", "priority"}, "override");
            gen::HardOverride override;
            override.id = string_value(required(item, "id", "override"), "override.id");
            override.bounds = bounds_value(required(item, "bounds", "override"), "override.bounds");
            if (item.has("material")) override.material = material_value(item["material"], "override.material");
            if (item.has("candidate")) override.candidate = candidate_value(item["candidate"], "override.candidate");
            if (item.has("parameters")) override.parameters = parameter_edits(item["parameters"], "override.parameters");
            override.priority = priority_value(item, "override");
            recipe.overrides.push_back(std::move(override));
        }
    }
    if (input.has("modules")) {
        const auto array = array_value(input["modules"], recipe.limits.max_modules, "modules");
        for (std::int64_t index = 0; index < array.size(); ++index) {
            const auto item = dictionary_value(array[index], "module");
            fields(item, {"id", "module", "version", "bounds", "parameters", "after", "priority",
                          "application", "exclusion", "strength"}, "module");
            gen::ModuleInstance module;
            module.id = string_value(required(item, "id", "module"), "module.id");
            module.module = string_value(required(item, "module", "module"), "module.module");
            module.bounds = bounds_value(required(item, "bounds", "module"), "module.bounds");
            if (item.has("version")) module.version = static_cast<std::uint32_t>(bounded_integer(
                item["version"], 1, std::numeric_limits<std::uint32_t>::max(), "module.version"));
            if (item.has("parameters")) {
                const auto parameters = dictionary_value(item["parameters"], "module.parameters");
                if (parameters.size() > 32) invalid("module.parameters", "too many parameters");
                const auto keys = parameters.keys();
                for (std::int64_t key = 0; key < keys.size(); ++key)
                    module.parameters.emplace(string_value(keys[key], "module.parameters"),
                                              number_value(parameters[keys[key]], "module.parameters"));
            }
            if (item.has("after")) module.after = strings(item["after"], recipe.limits.max_modules, "module.after");
            module.priority = priority_value(item, "module");
            if (item.has("application")) module.application = string_value(item["application"], "module.application");
            if (item.has("exclusion")) module.exclusion = string_value(item["exclusion"], "module.exclusion");
            if (item.has("strength")) module.strength = number_value(item["strength"], "module.strength");
            recipe.modules.push_back(std::move(module));
        }
    }
    if (input.has("fields")) {
        const auto array = array_value(input["fields"], recipe.limits.max_fields, "fields");
        for (std::int64_t index = 0; index < array.size(); ++index) {
            const auto item = dictionary_value(array[index], "field");
            fields(item, {"id", "kind", "inputs", "parameters", "warp_x", "warp_y", "context"}, "field");
            gen::FieldNode node;
            node.id = string_value(required(item, "id", "field"), "field.id");
            const auto kind = gen::parse_field_kind(string_value(required(item, "kind", "field"), "field.kind"));
            if (!kind) invalid("field.kind", "unknown field kind");
            node.kind = *kind;
            if (item.has("inputs")) node.inputs = strings(item["inputs"], recipe.limits.max_fields, "field.inputs");
            if (item.has("parameters")) {
                const auto parameters = dictionary_value(item["parameters"], "field.parameters");
                if (parameters.size() > 32) invalid("field.parameters", "too many parameters");
                const auto keys = parameters.keys();
                for (std::int64_t key = 0; key < keys.size(); ++key)
                    node.parameters.emplace(string_value(keys[key], "field.parameters"),
                                            number_value(parameters[keys[key]], "field.parameters"));
            }
            if (item.has("warp_x")) node.warp_x = string_value(item["warp_x"], "field.warp_x");
            if (item.has("warp_y")) node.warp_y = string_value(item["warp_y"], "field.warp_y");
            if (item.has("context")) node.context = string_value(item["context"], "field.context");
            recipe.fields.push_back(std::move(node));
        }
    }
    if (input.has("aggregates")) {
        const auto array = array_value(input["aggregates"], recipe.limits.max_aggregates, "aggregates");
        for (std::int64_t index = 0; index < array.size(); ++index) {
            const auto item = dictionary_value(array[index], "aggregate");
            fields(item, {"id", "components", "grain_size", "variation"}, "aggregate");
            gen::Aggregate aggregate;
            aggregate.id = string_value(required(item, "id", "aggregate"), "aggregate.id");
            const auto components = array_value(required(item, "components", "aggregate"), 16, "aggregate.components");
            for (std::int64_t component_index = 0; component_index < components.size(); ++component_index) {
                const auto component = dictionary_value(components[component_index], "aggregate.component");
                fields(component, {"material", "weight"}, "aggregate.component");
                aggregate.components.push_back({material_value(required(component, "material", "aggregate.component"),
                    "aggregate.component.material"), component.has("weight") ? number_value(component["weight"], "aggregate.component.weight") : 1.0});
            }
            if (item.has("grain_size")) aggregate.grain_size = static_cast<std::int32_t>(bounded_integer(item["grain_size"], 1, 4096, "aggregate.grain_size"));
            if (item.has("variation")) aggregate.variation = string_value(item["variation"], "aggregate.variation");
            recipe.aggregates.push_back(std::move(aggregate));
        }
    }
    if (input.has("modifiers")) {
        const auto array = array_value(input["modifiers"], recipe.limits.max_modifiers, "modifiers");
        for (std::int64_t index = 0; index < array.size(); ++index) {
            const auto item = dictionary_value(array[index], "modifier");
            fields(item, {"id", "priority", "bounds", "points", "radius", "falloff", "strength", "application", "exclusion",
                          "context", "context_material", "themes", "parameters", "mappings", "material", "aggregate"}, "modifier");
            gen::Modifier modifier;
            modifier.id = string_value(required(item, "id", "modifier"), "modifier.id");
            modifier.priority = priority_value(item, "modifier");
            if (item.has("bounds")) modifier.bounds = bounds_value(item["bounds"], "modifier.bounds");
            if (item.has("points")) modifier.points = points_value(item["points"], recipe.limits.max_points_per_path, "modifier.points");
            if (item.has("radius")) modifier.radius = number_value(item["radius"], "modifier.radius");
            if (item.has("falloff")) modifier.falloff = number_value(item["falloff"], "modifier.falloff");
            if (item.has("strength")) modifier.strength = number_value(item["strength"], "modifier.strength");
            if (item.has("application")) modifier.application = string_value(item["application"], "modifier.application");
            if (item.has("exclusion")) modifier.exclusion = string_value(item["exclusion"], "modifier.exclusion");
            if (item.has("context")) {
                const auto context = gen::parse_context_predicate(string_value(item["context"], "modifier.context"));
                if (!context) invalid("modifier.context", "unknown context predicate");
                modifier.context = *context;
            }
            if (item.has("context_material")) modifier.context_material = material_value(item["context_material"], "modifier.context_material");
            if (item.has("themes")) modifier.themes = themes_value(item["themes"], recipe.limits.max_themes, "modifier.themes");
            if (item.has("parameters")) modifier.parameters = parameter_edits(item["parameters"], "modifier.parameters");
            if (item.has("mappings")) {
                const auto mappings = array_value(item["mappings"], 12, "modifier.mappings");
                for (std::int64_t mapping_index = 0; mapping_index < mappings.size(); ++mapping_index) {
                    const auto mapping = dictionary_value(mappings[mapping_index], "modifier.mapping");
                    fields(mapping, {"parameter", "field", "low", "high"}, "modifier.mapping");
                    const auto parameter = gen::parse_parameter(string_value(required(mapping, "parameter", "modifier.mapping"), "modifier.mapping.parameter"));
                    if (!parameter) invalid("modifier.mapping.parameter", "unknown terrain parameter");
                    modifier.mappings.push_back({*parameter, string_value(required(mapping, "field", "modifier.mapping"), "modifier.mapping.field"),
                        number_value(required(mapping, "low", "modifier.mapping"), "modifier.mapping.low"),
                        number_value(required(mapping, "high", "modifier.mapping"), "modifier.mapping.high")});
                }
            }
            if (item.has("material")) modifier.material = material_value(item["material"], "modifier.material");
            if (item.has("aggregate")) modifier.aggregate = string_value(item["aggregate"], "modifier.aggregate");
            recipe.modifiers.push_back(std::move(modifier));
        }
    }
    return recipe;
}

String hexadecimal(std::uint64_t value) {
    constexpr char digits[] = "0123456789abcdef";
    char buffer[17]{};
    for (int index = 15; index >= 0; --index) {
        buffer[index] = digits[value & 15U];
        value >>= 4U;
    }
    return String(buffer);
}

#include "generation_grammar_inspection.inc"
#include "generation_planes_inspection.inc"
#include "generation_workbench_inspection.inc"

Dictionary spatial_information(const gen::SpatialInfo& info) {
    Dictionary result;
    result["type"] = String(gen::spatial_type_name(info.type));
    result["unit_power"] = info.unit_power;
    result["minimum"] = info.minimum;
    result["maximum"] = info.maximum;
    result["distance_min_factor"] = info.distance_min_factor;
    result["distance_max_factor"] = info.distance_max_factor;
    result["fingerprint"] = hexadecimal(info.fingerprint);
    result["operations"] = static_cast<std::int64_t>(info.operations);
    result["sampling_scale"] = info.sampling_scale;
    return result;
}

const char* state_name(gen::ResultState state) {
    switch (state) {
        case gen::ResultState::Pending: return "running";
        case gen::ResultState::Ready: return "ready";
        case gen::ResultState::Cancelled: return "cancelled";
        case gen::ResultState::Failed: return "failed";
    }
    return "failed";
}

Dictionary failure(const char* error) {
    Dictionary result;
    result["ok"] = false;
    result["error"] = String(error);
    return result;
}
} // namespace

struct CyberWorldGenerator::StageRegionJob {
    Rect2i bounds;
    std::optional<gen::Plane> plane;
    std::string stage;
    std::uint64_t revision{}, fingerprint{}, operations{}, cost{};
    std::size_t cursor = 0;
    std::vector<cybersand::Material> cells, final_cells;
    std::vector<std::int32_t> checks;
    gen::ResultState state = gen::ResultState::Pending;
};

CyberWorldGenerator::CyberWorldGenerator() = default;
CyberWorldGenerator::~CyberWorldGenerator() = default;

// The one place that hands a planned cell to the Workbench. Both sides write it the same way: the material's whole 16-bit ID, and
// its finish from bit 16. Nothing is narrowed or swapped for something near; a cell the catalogue does not know is refused by name.
std::uint32_t places_authored(gen::places::Paint value) {
    if (!cybersand::material_finish::valid_value(value)) {
        const auto id = gen::places::id_of(value);
        const auto finish = static_cast<int>(value >> 16U);
        if (!cybersand::valid_material(id))
            throw std::invalid_argument(std::string("there is no material ").append(std::to_string(id)));
        std::string message = "finish ";
        message += std::to_string(finish);
        message += " does not belong to ";
        message += cybersand::material_definition(static_cast<cybersand::Material>(id)).name;
        throw std::invalid_argument(message);
    }
    return value;
}
// The whole planned window as four Workbench layers: Play as paint values, the three behind it as rectangles to paint in order.
// Play goes through the ordinary cell pipeline, so brushes, paths, modules and overrides show; a cell they changed loses its look.
Dictionary CyberWorldGenerator::generate_places() const {
    namespace pl = gen::places;
    Dictionary result;
    result["ok"] = false;
    try {
        if (!generator_ || !generator_->places_plan()) throw std::invalid_argument("configure a schema-5 recipe with a `places` site plan first");
        const auto& window = *generator_->recipe().places;
        const std::int32_t sky = window.settings.sky, high = pl::kDepth + sky;                 // rows of the canvas count from the top of the sky
        const auto planes = generator_->places_plan()->raster({window.x, -sky, window.width, high});
        PackedByteArray play;
        play.resize(static_cast<std::int64_t>(window.width) * high * 3);        // ID low, ID high, finish: material baseline version 2
        auto* out = play.ptrw();
        std::int64_t changed = 0;
        const bool untouched = generator_->places_untouched();
        pl::Paint last = 0;                                   // cells come in runs: ask the catalogue once for each
        for (std::int32_t y = 0; y < high; ++y) for (std::int32_t x = 0; x < window.width; ++x) {
            const auto index = static_cast<std::size_t>(y) * static_cast<std::size_t>(window.width) + static_cast<std::size_t>(x);
            auto value = planes[0][index];
            if (!untouched) {
                const auto material = static_cast<std::uint16_t>(generator_->sample(static_cast<std::int64_t>(window.x) + x, y - sky));
                if (material != pl::id_of(value)) { value = material; ++changed; }
            }
            if (value != last) { (void)places_authored(value); last = value; }
            out[index * 3] = static_cast<std::uint8_t>(value & 255U);
            out[index * 3 + 1] = static_cast<std::uint8_t>(value >> 8U & 255U);
            out[index * 3 + 2] = static_cast<std::uint8_t>(value >> 16U);
        }
        const auto rows = [&](std::size_t plane) {
            auto list = pl::rectangles(planes[plane], window.width, high);
            for (const auto& r : list) (void)places_authored(r.paint);
            PackedInt32Array packed;
            packed.resize(static_cast<std::int64_t>(list.size() * 5));
            if (!list.empty()) std::memcpy(packed.ptrw(), list.data(), list.size() * sizeof(pl::Rectangle));
            return packed;
        };
        Array districts;
        for (const auto& d : generator_->places_plan()->districts(window.x, window.x + window.width)) {
            Dictionary item;
            item["index"] = d.index; item["family"] = String(d.kind.c_str()); item["era"] = pl::era_name(d.era); item["form"] = String(d.variant.c_str());
            item["x0"] = d.x0; item["x1"] = d.x1; item["y0"] = d.y0 + sky; item["y1"] = d.y1 + sky; item["falls_right"] = d.falls_right;
            Array anchors;
            for (const auto& a : d.anchors) { Dictionary row; row["kind"] = String(a.kind.c_str()); row["x"] = a.x; row["y"] = a.y + sky; anchors.push_back(row); }
            item["anchors"] = anchors;
            districts.push_back(item);
        }
        result["x"] = window.x;
        result["sky"] = sky;
        result["extent"] = Vector2i(window.width, high);
        result["play"] = play;
        result["scripted"] = rows(1);
        result["effects"] = rows(2);
        result["background"] = rows(3);
        result["districts"] = districts;
        result["composed_cells"] = changed;
        result["planner"] = pl::kPlacesVersion;
        result["fingerprint"] = hexadecimal(generator_->fingerprint());
        result["ok"] = true;
    } catch (const std::exception& error) { result["error"] = String(error.what()); }
    return result;
}

// Everything a form or an agent needs to write a places recipe, with an author's own document already in it. Refuses a document
// that is wrong, naming the entry, so this is also how one is checked before it is used.
Dictionary CyberWorldGenerator::get_places_catalogue(const Dictionary& own) const {
    namespace pl = gen::places;
    try {
        auto catalogue = pl::shipped_catalogue();
        if (!own.is_empty()) catalogue = pl::extend_catalogue(catalogue, JSON::stringify(own, String(), false).utf8().get_data());
        Dictionary result = JSON::parse_string(String::utf8(pl::describe_catalogue(*catalogue).c_str()));
        result["ok"] = true;
        return result;
    } catch (const std::exception& error) { return failure(error.what()); }
}
// What the rules put in the configured window: which module, on what, where, what bears it and what only covers it.
Array CyberWorldGenerator::get_places_parts() const {
    namespace pl = gen::places;
    Array out;
    if (!generator_ || !generator_->places_plan()) return out;
    const auto& window = *generator_->recipe().places;
    const auto points = [&](const std::vector<pl::Anchor>& list) { PackedVector2Array v; for (const auto& a : list) v.push_back(Vector2(static_cast<float>(a.x - window.x), static_cast<float>(a.y + window.settings.sky))); return v; };
    for (const auto& p : generator_->places_plan()->parts(window.x, window.x + window.width)) {
        Dictionary row;
        row["id"] = String(p.id.c_str()); row["module"] = String(p.module.c_str()); row["on"] = String(p.on.c_str());
        row["bounds"] = Rect2i(p.x - window.x, p.y + window.settings.sky, p.width, p.height);
        row["bearing"] = points(p.bearing); row["cover"] = points(p.cover);
        out.push_back(row);
    }
    return out;
}

void CyberWorldGenerator::_bind_methods() {
    ClassDB::bind_method(D_METHOD("configure", "recipe"), &CyberWorldGenerator::configure);
    ClassDB::bind_method(D_METHOD("adopt_configuration", "prepared", "expected_revision"), &CyberWorldGenerator::adopt_configuration);
    ClassDB::bind_method(D_METHOD("get_configuration"), &CyberWorldGenerator::get_configuration);
    ClassDB::bind_method(D_METHOD("get_catalogue"), &CyberWorldGenerator::get_catalogue);
    ClassDB::bind_method(D_METHOD("get_semantic_plan"), &CyberWorldGenerator::get_semantic_plan);
    ClassDB::bind_method(D_METHOD("validate_routes"), &CyberWorldGenerator::validate_routes);
    ClassDB::bind_method(D_METHOD("inspect_cell", "position"), &CyberWorldGenerator::inspect_cell);
    ClassDB::bind_method(D_METHOD("inspect_generation", "position", "plane", "expected_revision", "expected_fingerprint"), &CyberWorldGenerator::inspect_generation);
    ClassDB::bind_method(D_METHOD("begin_stage_region", "bounds", "plane", "stage"), &CyberWorldGenerator::begin_stage_region);
    ClassDB::bind_method(D_METHOD("advance_stage_region", "cell_budget"), &CyberWorldGenerator::advance_stage_region);
    ClassDB::bind_method(D_METHOD("cancel_stage_region"), &CyberWorldGenerator::cancel_stage_region);
    ClassDB::bind_method(D_METHOD("get_plane_plan"), &CyberWorldGenerator::get_plane_plan);
    ClassDB::bind_method(D_METHOD("generate_plane_bundle"), &CyberWorldGenerator::generate_plane_bundle);
    ClassDB::bind_method(D_METHOD("generate_plane_region", "bounds"), &CyberWorldGenerator::generate_plane_region);
    ClassDB::bind_method(D_METHOD("begin_plane_region", "bounds"), &CyberWorldGenerator::begin_plane_region);
    ClassDB::bind_method(D_METHOD("advance_plane_region", "cell_budget"), &CyberWorldGenerator::advance_plane_region);
    ClassDB::bind_method(D_METHOD("cancel_plane_region"), &CyberWorldGenerator::cancel_plane_region);
    ClassDB::bind_method(D_METHOD("inspect_plane_cell", "plane", "position"), &CyberWorldGenerator::inspect_plane_cell);
    ClassDB::bind_method(D_METHOD("generate_chunk", "coord", "diagnostic"), &CyberWorldGenerator::generate_chunk, DEFVAL(String()));
    ClassDB::bind_method(D_METHOD("generate_places"), &CyberWorldGenerator::generate_places);
    ClassDB::bind_method(D_METHOD("get_places_catalogue", "own"), &CyberWorldGenerator::get_places_catalogue, DEFVAL(Dictionary()));
    ClassDB::bind_method(D_METHOD("get_places_parts"), &CyberWorldGenerator::get_places_parts);
    ClassDB::bind_method(D_METHOD("begin_chunk", "coord", "diagnostic"), &CyberWorldGenerator::begin_chunk, DEFVAL(String()));
    ClassDB::bind_method(D_METHOD("advance", "cell_budget"), &CyberWorldGenerator::advance);
}

Dictionary CyberWorldGenerator::configure(const Dictionary& input) {
    try {
        if (revision_ == static_cast<std::uint64_t>(std::numeric_limits<std::int64_t>::max()))
            return failure("generator revision exhausted");
        std::optional<gen::PlaneDefinition> planes;
        if (input.has("semantic_planes")) planes = plane_definition(input["semantic_planes"]);
        auto candidate = gen::Generator::compile(parse_recipe(input, planes ? planes->revision : revision_ + 1));
        std::shared_ptr<const gen::PlanePlan> candidate_planes;
        if (planes) {
            candidate_planes = gen::PlanePlan::compile(candidate, std::move(*planes));
            (void)plane_rect(candidate_planes->bounds());
        }
        auto configuration = input.duplicate(true);
        auto result = Dictionary();
        result["ok"] = true;
        result["error"] = "";
        result["revision"] = static_cast<std::int64_t>(revision_ + 1);
        result["fingerprint"] = hexadecimal(candidate->fingerprint());
        if (candidate->semantic_plan()) result["route_validation"] = grammar_route_validation(candidate->validate_routes());
        if (candidate_planes) result["plane_fingerprint"] = hexadecimal(candidate_planes->fingerprint());
        if (job_) job_->cancel();
        job_.reset();
        if (plane_job_) plane_job_->cancel();
        plane_job_.reset();
        stage_job_.reset();
        generator_ = std::move(candidate);
        plane_plan_ = std::move(candidate_planes);
        configuration_ = std::move(configuration);
        ++revision_;
        return result;
    } catch (const std::exception& error) { return failure(error.what()); }
    catch (...) { return failure("unknown generation configuration failure"); }
}

Dictionary CyberWorldGenerator::get_configuration() const {
    return configuration_.duplicate(true);
}

Dictionary CyberWorldGenerator::get_semantic_plan() const {
    try {
        if (!generator_ || !generator_->semantic_plan()) return failure("no semantic plan configured");
        return grammar_plan_dictionary(*generator_->semantic_plan());
    } catch (const std::exception& error) { return failure(error.what()); }
}

Dictionary CyberWorldGenerator::validate_routes() const {
    if (!generator_ || !generator_->semantic_plan()) return failure("no semantic plan configured");
    return grammar_route_validation(generator_->validate_routes());
}

Dictionary CyberWorldGenerator::inspect_cell(Vector2i position) const {
    try {
        if (!generator_) return failure("no generator configured");
        const auto trace = generator_->explain(position.x, position.y);
        auto result = generation_trace_dictionary(trace);
        result["position"] = position; result["plane"] = "play";
        result["revision"] = static_cast<std::int64_t>(revision_);
        result["adapter_serial"] = static_cast<std::int64_t>(revision_);
        result["recipe_schema"] = generator_->recipe().schema;
        result["algorithm"] = gen::recipe_algorithm_version(generator_->recipe().schema);
        generation_semantic_details(result, generator_->semantic_plan(), trace.ancestry);
        return result;
    } catch (const std::exception& error) { return failure(error.what()); }
}
Dictionary CyberWorldGenerator::inspect_generation(Vector2i position, const String& plane, std::int64_t expected_revision, const String& expected_fingerprint) const {
    if (!generator_ || expected_revision < 0 || static_cast<std::uint64_t>(expected_revision) != revision_ ||
        expected_fingerprint != hexadecimal(generator_->fingerprint())) return failure("stale inspection identity");
    if (!plane_plan_ && !plane.is_empty() && plane != "play") return failure("plane not configured");
    auto result = plane.is_empty() || !plane_plan_ ? inspect_cell(position) : inspect_plane_cell(plane, position);
    if (!static_cast<bool>(result.get("ok", false))) return result;
    result["revision"] = static_cast<std::int64_t>(revision_);
    result["adapter_serial"] = static_cast<std::int64_t>(revision_);
    result["fingerprint"] = hexadecimal(generator_->fingerprint());
    result["recipe_schema"] = generator_->recipe().schema;
    result["algorithm"] = gen::recipe_algorithm_version(generator_->recipe().schema);
    result["identity_checked"] = true;
    result["preview_comparison"] = "caller must compare copied material with the accepted preview at this identity";
    return result;
}

Dictionary CyberWorldGenerator::get_catalogue() const {
    Dictionary result;
    Array themes, modules, candidates, parameters;
    const auto catalogue = generator_ && !generator_->recipe().catalogue.empty()
        ? generator_->recipe().catalogue : gen::Generator::builtin_themes();
    for (const auto& theme : catalogue) {
        Dictionary item;
        Array parents;
        item["id"] = String(theme.id.c_str());
        item["concrete"] = theme.concrete;
        for (const auto& parent : theme.parents) parents.push_back(String(parent.c_str()));
        item["parents"] = parents;
        themes.push_back(item);
    }
    for (const auto& module : gen::Generator::builtin_modules()) {
        Dictionary item;
        item["id"] = String(module.c_str());
        item["version"] = 1;
        const bool schema4_only =
            module == "terraced" || module == "hex_hive" || module == "arcade" ||
            module == "trestle" || module == "stacked_arcade" || module == "flying_buttress" ||
            module == "sawtooth_gallery" || module == "cantilever_spine" ||
            module == "rib_vault" || module == "nested_arcade" || module == "suspended_deck" ||
            module == "bowstring_truss" || module == "diamond_truss" || module == "portal_frame" ||
            module == "ladder_bridge" || module == "stepped_aqueduct" || module == "split_pier" ||
            module == "cable_gallery" || module == "clerestory_hall" || module == "mushroom_deck" ||
            module == "zigzag_bridge" || module == "scalloped_vault" || module == "lattice_tower" ||
            module == "offset_arcade" || module == "bridgehouse" || module == "forked_gantry" ||
            module == "buttress_wall" || module == "fan_truss" || module == "pratt_truss" ||
            module == "vierendeel_frame" || module == "suspension_pylon" || module == "harp_bridge" ||
            module == "double_cantilever" || module == "stepped_buttress" || module == "colonnade" ||
            module == "basilica" || module == "crenellated_bridge" || module == "pointed_arcade" ||
            module == "inverted_arch" || module == "hourglass_pier" || module == "tripod_frame" ||
            module == "chevron_hall" || module == "hanging_arcade" || module == "shelf_stack" ||
            module == "staggered_balcony" || module == "monopod_tower" || module == "wedge_gallery" ||
            module == "crown_bridge" || module == "zigzag_pier" || module == "drum_vault" ||
            module == "pyramidal_frame" || module == "warren_truss" || module == "kingpost_frame" ||
            module == "queenpost_frame" || module == "lenticular_bridge" || module == "radial_stay_bridge" ||
            module == "twin_mast_bridge" || module == "a_frame_hall" || module == "butterfly_hall" ||
            module == "ziggurat_arcade" || module == "corbel_arcade" || module == "chain_vault" ||
            module == "ring_pier" || module == "folded_plate_hall" || module == "space_frame" ||
            module == "crossbeam_stack" || module == "yoke_bridge" || module == "lantern_tower" ||
            module == "spine_arcade" || module == "cascade_terrace" || module == "inverted_trestle" ||
            module == "cranked_beam" || module == "barrel_arcade" || module == "buttress_crown" ||
            module == "triptych_arcade" ||
            module == "megatruss_station" ||
            module == "cathedral_megaframe" ||
            module == "seeded_typology_megablock" ||
            module == "metabolist_spine" ||
            module == "interlaced_viaduct" ||
            module == "rosework_gatehouse" ||
            module == "interlock_brutalism" ||
            module == "suspended_arcology" || module == "strata_district";
        const bool has_v2 = module == "arcology" || module == "vault" ||
            module == "terraced" || module == "hex_hive" || module == "arcade";
        if (schema4_only) item["minimum_recipe_schema"] = gen::kArchitecturalSchemaVersion;
        modules.push_back(item);
        if (has_v2) {
            Dictionary versioned = item.duplicate();
            versioned["version"] = 2;
            versioned["minimum_recipe_schema"] = gen::kArchitecturalSchemaVersion;
            modules.push_back(versioned);
        }
    }
    for (const auto candidate : {gen::Candidate::Strata, gen::Candidate::FlowNetwork, gen::Candidate::DistrictGrammar, gen::Candidate::Places})
        candidates.push_back(gen::candidate_name(candidate));
    for (int parameter = 0; parameter < 12; ++parameter)
        parameters.push_back(gen::parameter_name(static_cast<gen::Parameter>(parameter)));
    result["themes"] = themes;
    result["modules"] = modules;
    result["candidates"] = candidates;
    result["parameters"] = parameters;
    result["generation_stages"] = generation_stage_names();
    result["maximum_stage_region_cells"] = 65536;
    result["maximum_trace_entries_per_collection"] = static_cast<std::int64_t>(gen::kMaxTraceEntries);
    result["minimum_chunk_size"] = 8;
    result["maximum_chunk_size"] = 256;
    result["hierarchy_schema_version"] = gen::kHierarchySchemaVersion;
    result["architectural_schema_version"] = gen::kArchitecturalSchemaVersion;
    result["architectural_algorithm_version"] = gen::kArchitecturalAlgorithmVersion;
    result["places_schema_version"] = gen::kPlacesSchemaVersion;
    result["places_algorithm_version"] = gen::kPlacesAlgorithmVersion;
    Array families, eras;
    for (std::size_t i = 0; i < gen::places::kFamilies; ++i) families.push_back(gen::places::family_name(static_cast<gen::places::Family>(i)));
    for (std::size_t i = 0; i < gen::places::kEras; ++i) eras.push_back(gen::places::era_name(static_cast<gen::places::Era>(i)));
    result["places_families"] = families;
    result["places_eras"] = eras;
    result["places_depth"] = gen::places::kDepth;
    result["grammar_schema_version"] = gen::kGrammarSchemaVersion;
    result["grammar_algorithm_version"] = gen::kGrammarAlgorithmVersion;
    Array field_kinds, field_contexts, contexts;
    for (const auto& spec : gen::field_kind_specs()) {
        Dictionary item;
        item["id"] = String(spec.name);
        item["input_count"] = static_cast<std::int64_t>(spec.input_count);
        item["supports_warp"] = spec.supports_warp;
        item["requires_context"] = spec.requires_context;
        Array settings;
        for (const auto& setting : spec.parameters) {
            Dictionary description;
            description["name"] = String(setting.name);
            description["default_value"] = setting.default_value;
            description["minimum"] = setting.minimum;
            description["maximum"] = setting.maximum;
            description["integer"] = setting.integer;
            settings.push_back(description);
        }
        item["parameters"] = settings;
        field_kinds.push_back(item);
    }
    for (const auto* name : gen::field_context_names()) field_contexts.push_back(String(name));
    for (const auto context : {gen::ContextPredicate::Any, gen::ContextPredicate::Empty, gen::ContextPredicate::Occupied,
                              gen::ContextPredicate::Solid, gen::ContextPredicate::Fluid, gen::ContextPredicate::Material})
        contexts.push_back(String(gen::context_predicate_name(context)));
    result["field_kinds"] = field_kinds;
    result["field_contexts"] = field_contexts;
    result["modifier_contexts"] = contexts;
    result["maximum_fields"] = 64;
    result["maximum_aggregates"] = 32;
    result["maximum_modifiers"] = 64;
    result["spatial_algorithm_version"] = gen::kSpatialAlgorithmVersion;
    result["maximum_spatial_nodes"] = static_cast<std::int64_t>(gen::kMaxSpatialNodes);
    Array spatial_types, spatial_kinds, spatial_nodes;
    for (const auto type : {gen::SpatialType::Normalized, gen::SpatialType::Scalar,
            gen::SpatialType::SignedDistance, gen::SpatialType::Distance, gen::SpatialType::Vector2,
            gen::SpatialType::Category, gen::SpatialType::Boolean})
        spatial_types.push_back(String(gen::spatial_type_name(type)));
    for (const auto& spec : gen::spatial_kind_specs()) {
        Dictionary item;
        item["id"] = String(spec.name);
        item["input_count"] = static_cast<std::int64_t>(spec.input_count);
        Array settings;
        for (const auto& setting : spec.parameters) {
            Dictionary description;
            description["name"] = String(setting.name);
            description["default_value"] = setting.default_value;
            description["minimum"] = setting.minimum;
            description["maximum"] = setting.maximum;
            description["integer"] = setting.integer;
            settings.push_back(description);
        }
        item["parameters"] = settings;
        spatial_kinds.push_back(item);
    }
    if (generator_) {
        const auto& graph = generator_->spatial_graph();
        const auto& nodes = graph.nodes();
        for (std::size_t index = 0; index < nodes.size(); ++index) {
            auto item = spatial_information(graph.info(index));
            item["id"] = String(nodes[index].id.c_str());
            spatial_nodes.push_back(item);
        }
        result["spatial_fingerprint"] = hexadecimal(graph.fingerprint());
        result["spatial_operations_per_sample"] = static_cast<std::int64_t>(graph.operations_per_sample());
        result["spatial_preparation_operations"] = static_cast<std::int64_t>(graph.preparation_operations());
        result["spatial_preparation_bytes"] = static_cast<std::int64_t>(graph.preparation_bytes());
    }
    result["spatial_types"] = spatial_types;
    result["spatial_kinds"] = spatial_kinds;
    result["spatial_nodes"] = spatial_nodes;
    return result;
}

Dictionary CyberWorldGenerator::metadata(cybersand::ChunkCoord coord) const {
    Dictionary result;
    result["ok"] = true;
    result["error"] = "";
    result["chunk_x"] = coord.x;
    result["chunk_y"] = coord.y;
    result["chunk_size"] = generator_ ? generator_->recipe().chunk_size : 0;
    result["revision"] = static_cast<std::int64_t>(revision_);
    result["fingerprint"] = generator_ ? hexadecimal(generator_->fingerprint()) : String();
    return result;
}

// Chunk, semantic-plane and diagnostic packets all carry one byte per stock ID.
// Never copy the wider enum's object representation or publish a truncated ID.
static bool pack_compact_materials(PackedByteArray& out, const std::vector<cybersand::Material>& input) {
    if (out.size() != static_cast<std::int64_t>(input.size())) return false;
    auto* dst = out.ptrw();
    for (const auto id : input) {
        if (static_cast<std::uint16_t>(id) > 255U) return false;
        *dst++ = static_cast<std::uint8_t>(id);
    }
    return true;
}

Dictionary CyberWorldGenerator::copy_result(const gen::ChunkResult& chunk) const {
    auto result = metadata(chunk.chunk);
    result["state"] = state_name(chunk.state);
    result["completed_cells"] = static_cast<std::int64_t>(chunk.cells.size());
    result["operations"] = static_cast<std::int64_t>(chunk.operations);
    // The retained chunk/workbench protocol uses the adapter request serial.
    // Semantic definitions have a separate stable native revision, checked by
    // accepts below; it must not replace the serial returned by configure.
    result["fingerprint"] = hexadecimal(chunk.fingerprint);
    if (chunk.state != gen::ResultState::Ready || !generator_->accepts(chunk)) {
        result["ok"] = false;
        result["error"] = chunk.error.empty() ? String("result is not a current complete chunk") : String(chunk.error.c_str());
        return result;
    }
    PackedByteArray cells;
    if (cells.resize(static_cast<std::int64_t>(chunk.cells.size())) != OK)
        return failure("cannot allocate copied chunk output");
    if (!pack_compact_materials(cells, chunk.cells)) return failure("Generated stock requires the wide Workbench paint plane");
    result["cells"] = cells;
    if (!chunk.stage_cells.empty()) {
        PackedByteArray stages;
        if (stages.resize(static_cast<std::int64_t>(chunk.stage_cells.size())) != OK) return failure("cannot allocate copied stage output");
        if (!pack_compact_materials(stages, chunk.stage_cells)) return failure("Stage exceeds the compact generator catalogue");
        result["stage_cells"] = stages; result["stage"] = String(chunk.diagnostic.substr(6).c_str());
        result["stage_origin"] = "actual intermediate of the accepted native pipeline";
    }
    result["hash"] = hexadecimal(chunk.content_hash);
    result["receipt_hash"] = hexadecimal(chunk.receipt_hash);
    PackedFloat32Array diagnostics;
    if (diagnostics.resize(static_cast<std::int64_t>(chunk.diagnostics.size())) != OK)
        return failure("cannot allocate copied diagnostic output");
    if (!chunk.diagnostics.empty()) std::memcpy(diagnostics.ptrw(), chunk.diagnostics.data(), chunk.diagnostics.size() * sizeof(float));
    result["diagnostic"] = String(chunk.diagnostic.c_str());
    result["diagnostics"] = diagnostics;
    if (!chunk.typed_diagnostics.empty()) {
        result["diagnostic_info"] = spatial_information(chunk.diagnostic_info);
        PackedFloat64Array values;
        PackedStringArray categories;
        if (chunk.diagnostic_info.type == gen::SpatialType::Category) {
            if (categories.resize(static_cast<std::int64_t>(chunk.typed_diagnostics.size() * 3)) != OK)
                return failure("cannot allocate copied exact category diagnostics");
            for (std::size_t index = 0; index < chunk.typed_diagnostics.size(); ++index) {
                const auto& category = chunk.typed_diagnostics[index].category;
                categories.set(static_cast<std::int64_t>(index * 3), String(std::to_string(category.x).c_str()));
                categories.set(static_cast<std::int64_t>(index * 3 + 1), String(std::to_string(category.y).c_str()));
                categories.set(static_cast<std::int64_t>(index * 3 + 2), hexadecimal(category.domain));
            }
        } else {
            const std::size_t components = chunk.diagnostic_info.type == gen::SpatialType::Vector2 ? 2 : 1;
            if (values.resize(static_cast<std::int64_t>(chunk.typed_diagnostics.size() * components)) != OK)
                return failure("cannot allocate copied typed diagnostic values");
            for (std::size_t index = 0; index < chunk.typed_diagnostics.size(); ++index) {
                values.set(static_cast<std::int64_t>(index * components), chunk.typed_diagnostics[index].x);
                if (components == 2) values.set(static_cast<std::int64_t>(index * 2 + 1), chunk.typed_diagnostics[index].y);
            }
        }
        result["diagnostic_values"] = values;
        result["diagnostic_categories"] = categories;
    }
    return result;
}

Dictionary CyberWorldGenerator::generate_chunk(Vector2i coord, const String& diagnostic) const {
    if (!generator_) return failure("configure a generator before requesting chunks");
    try { return copy_result(generator_->generate({coord.x, coord.y}, string_value(diagnostic, "diagnostic"))); }
    catch (const std::exception& error) { return failure(error.what()); }
    catch (...) { return failure("unknown chunk generation failure"); }
}

Dictionary CyberWorldGenerator::begin_chunk(Vector2i coord, const String& diagnostic) {
    if (!generator_) return failure("configure a generator before requesting chunks");
    try {
        auto candidate = generator_->begin({coord.x, coord.y}, string_value(diagnostic, "diagnostic"));
        if (job_) job_->cancel();
        job_ = std::move(candidate);
        job_chunk_ = {coord.x, coord.y};
        return job_status();
    } catch (const std::exception& error) { return failure(error.what()); }
    catch (...) { return failure("unknown chunk preparation failure"); }
}

Dictionary CyberWorldGenerator::job_status() const {
    if (!job_) {
        auto result = metadata({});
        result["state"] = "idle";
        result["completed_cells"] = 0;
        return result;
    }
    if (job_->state() != gen::ResultState::Pending) {
        auto result = copy_result(job_->result());
        result["completed_cells"] = static_cast<std::int64_t>(job_->completed_cells());
        return result;
    }
    auto result = metadata(job_chunk_);
    result["state"] = "running";
    result["completed_cells"] = static_cast<std::int64_t>(job_->completed_cells());
    return result;
}

Dictionary CyberWorldGenerator::advance(std::int64_t cell_budget) {
    if (cell_budget < 0) return failure("cell budget must be non-negative");
    if (!job_) return job_status();
    try {
        // A caller can ask for a whole chunk, but no single native advance can
        // exceed the fixed output area or overflow a 32-bit Web size_t.
        const auto area = static_cast<std::uint64_t>(generator_->recipe().chunk_size) *
                          static_cast<std::uint64_t>(generator_->recipe().chunk_size);
        (void)job_->advance(static_cast<std::size_t>(std::min<std::uint64_t>(
            static_cast<std::uint64_t>(cell_budget), area)));
        return job_status();
    } catch (const std::exception& error) { return failure(error.what()); }
    catch (...) { return failure("unknown incremental generation failure"); }
}

#include "generation_planes_methods.inc"
#include "generation_workbench_methods.inc"

} // namespace godot
