"""Negative controls for the bounded shader source review, independent of hashes."""
import unittest

from palette_source_review import ReviewError, review_dispatch, review_cell_field, review_angle_loop


class PaletteSourceReview(unittest.TestCase):
    def dispatch_pair(self):
        before = """void finish() {
            if (id == 81) { colour *= 0.5; }
            else if (id == 84 || id == 85) { if (wet) { colour += 0.1; } }
            else { colour += 0.2; }
            colour *= 0.9;
            if (living) { colour = green; } else
            if (flair == 0) { colour = colour; }
            else if (flair == 1) { colour = red; }
            else { colour = grey; }
            return colour;
        }"""
        after = """void finish() {
            switch (id) {
                case 81: { colour *= 0.5; break; }
                case 84: case 85: { if (wet) { colour += 0.1; } break; }
                default: { colour += 0.2; break; }
            }
            colour *= 0.9;
            if (living) { colour = green; } else {
                switch (flair) {
                    case 0: { colour = colour; break; }
                    case 1: { colour = red; break; }
                    default: { colour = grey; break; }
                }
            }
            return colour;
        }"""
        return before, after

    def test_equivalent_dispatch_preserves_nested_body_and_outer_else(self):
        result = review_dispatch(*self.dispatch_pair())
        self.assertTrue(result["all_other_tokens_identical"])
        self.assertFalse(result["runtime_execution"])
        self.assertEqual(result["dispatches"][0]["case_ids"], [81, 84, 85])

    def test_dispatch_rejects_changed_branch_default_ids_tail_and_fallthrough(self):
        before, after = self.dispatch_pair()
        for original, replacement in [("*= 0.5", "*= 0.6"), ("colour = grey", "colour = blue"),
                                      ("case 85:", "case 86:"), ("*= 0.9", "*= 1.0"),
                                      ("0.5; break;", "0.5;")]:
            with self.subTest(replacement=replacement), self.assertRaises(ReviewError):
                review_dispatch(before, after.replace(original, replacement))

    def field_pair(self):
        ids = (90, 101, 106, 108, 111, 112, 113, 122, 126)
        before = "vec3 cell_field(vec2 p, float s, float seed) { return vec3(p / s, seed); } void finish() { bool exposed = g.edge < 0.5; "
        after = before + "vec2 field_pixel = pixel; float field_size = 0.0; float field_seed = 0.0; switch (id) {"
        body = "switch (id) {"
        changed = body
        for index, number in enumerate(ids):
            pixel = "pixel * vec2(0.6, 1.2)" if number == 122 else "pixel"
            size, seed = f"{index + 1}.0", f"{index + 10}.0"
            body += f"case {number}: {{ vec3 local_{number} = cell_field({pixel}, {size}, {seed}); colour += local_{number}; break; }}"
            changed += f"case {number}: {{ vec3 local_{number} = field; colour += local_{number}; break; }}"
            after += f"case {number}: "
            if pixel != "pixel":
                after += f"field_pixel = {pixel}; "
            after += f"field_size = {size}; field_seed = {seed}; break; "
        after += "} vec3 field = vec3(0.0); if (field_size > 0.0) field = cell_field(field_pixel, field_size, field_seed); " + changed + "} }"
        return before + body + "} }", after

    def test_field_hoist_preserves_exact_argument_tuple_and_pure_kernel(self):
        result = review_cell_field(*self.field_pair())
        self.assertEqual(len(result["calls"]), 9)
        self.assertTrue(result["kernel_and_other_tokens_identical"])
        self.assertFalse(result["runtime_execution"])

    def test_field_rejects_wrong_seed_scale_selector_guard_kernel_and_alias(self):
        before, after = self.field_pair()
        for original, replacement in [("field_seed = 10.0", "field_seed = 11.0"),
                                      ("field_pixel = pixel * vec2(0.6, 1.2)", "field_pixel = pixel * vec2(0.7, 1.2)"),
                                      ("case 90:", "case 91:"), ("field_size > 0.0", "field_size >= 0.0"),
                                      ("p / s", "p * s"), ("local_90 = field", "local_90 = vec3(0.0)")]:
            with self.subTest(replacement=replacement), self.assertRaises(ReviewError):
                review_cell_field(before, after.replace(original, replacement, 1))


    def angle_pair(self):
        before = """const int LAST_MATERIAL_ID = 131;
            vec3 cell_field(vec2 pixel, float size, float seed) {
                float nearest = 9.0;
                for (int y = -1; y <= 1; y++) {
                    for (int x = -1; x <= 1; x++) {
                        nearest += pixel.x + float(x) + float(y) + seed;
                    }
                }
                return vec3(nearest);
            }
            void finish() { colour += cell_field(pixel, 4.0, 5.0); }
        """
        declaration = """#ifdef CYBER_BOUNDED_CROSSFADE
            uniform int cell_field_last_offset = 1;
            #define CYBER_CELL_FIELD_LAST_OFFSET cell_field_last_offset
            #else
            #define CYBER_CELL_FIELD_LAST_OFFSET 1
            #endif
        """
        after = before.replace("const int LAST_MATERIAL_ID = 131;",
                               "const int LAST_MATERIAL_ID = 131;\n" + declaration)
        after = after.replace("y <= 1", "y <= CYBER_CELL_FIELD_LAST_OFFSET")
        after = after.replace("x <= 1", "x <= CYBER_CELL_FIELD_LAST_OFFSET")
        return before, after

    def test_angle_loop_preserves_nine_sites_and_native_constant_bounds(self):
        review = review_angle_loop(*self.angle_pair())
        self.assertEqual(review["sites_at_default"], 9)
        self.assertEqual(review["loop_order"], ["y", "x"])
        self.assertTrue(review["kernel_and_other_tokens_identical"])
        self.assertFalse(review["admission_granted"])
        self.assertFalse(review["runtime_execution"])

    def test_angle_loop_rejects_default_guard_bounds_order_body_and_other_changes(self):
        before, after = self.angle_pair()
        for original, replacement in [("cell_field_last_offset = 1", "cell_field_last_offset = 2"),
                                      ("#ifdef CYBER_BOUNDED_CROSSFADE", "#ifndef CYBER_BOUNDED_CROSSFADE"),
                                      ("#define CYBER_CELL_FIELD_LAST_OFFSET 1", "#define CYBER_CELL_FIELD_LAST_OFFSET 2"),
                                      ("int y = -1", "int y = 0"),
                                      ("y <= CYBER_CELL_FIELD_LAST_OFFSET", "y < CYBER_CELL_FIELD_LAST_OFFSET"),
                                      ("x++", "x--"), ("float(x) + float(y)", "float(y) + float(x)"),
                                      ("pixel, 4.0, 5.0", "pixel, 4.0, 6.0")]:
            with self.subTest(replacement=replacement), self.assertRaises(ReviewError):
                review_angle_loop(before, after.replace(original, replacement, 1))


if __name__ == "__main__":
    unittest.main()
