#!/usr/bin/env python3
import unittest
import check_native_completion as gate
SOURCE = '''int main() {
    const Test tests[] = {
        {"first exact case", test_first},
        {"second exact case", test_second},
    };
}'''
ORACLE = "physical hash oracle: 426 direct World comparisons, 40663 oracle-checked production hashes so far"
FINAL = "physical hash oracle: 43592 production hashes compared with the per-byte oracle in this run, 0 differences"
GOOD = "[pass] first exact case\n"+ORACLE+"\n[pass] second exact case\n2 tests passed\n"+FINAL+"\n"
class Completion(unittest.TestCase):
    def test_complete(self):
        self.assertEqual(gate.validate_output(SOURCE, GOOD, 0)["cases"], 2)
    def test_actual_source_registry(self):
        cases=gate.registered_cases((gate.ROOT/"native/tests/test_world.cpp").read_text())
        self.assertGreaterEqual(len(cases),197)
        self.assertIn("WB800-06A exact zero-run physical hash oracle",cases)
    def test_registry_not_literal(self):
        with self.assertRaises(ValueError): gate.registered_cases(SOURCE.replace('{"first exact case", test_first},',"REGISTER_CASE(first)"))
    def test_duplicate_registry(self):
        with self.assertRaises(ValueError): gate.registered_cases(SOURCE.replace("second exact case","first exact case"))
CASES = {
    "negative_exception": (GOOD,-1073741571),
    "unsigned_exception": (GOOD,3221225725),
    "positive_error": (GOOD,7),
    "missing_case": (GOOD.replace("[pass] second exact case\n",""),0),
    "duplicate_case": (GOOD.replace("[pass] first exact case\n","[pass] first exact case\n"*2),0),
    "reordered": (GOOD.replace("first exact case","temporary").replace("second exact case","first exact case").replace("temporary","second exact case"),0),
    "foreign_case": (GOOD.replace("second exact case","unregistered"),0),
    "missing_completion": (GOOD.replace("2 tests passed\n",""),0),
    "partial_completion": (GOOD.replace("2 tests passed","1 tests passed"),0),
    "duplicate_completion": (GOOD+"2 tests passed\n",0),
    "trailing_output": (GOOD+"unexpected trailing output\n",0),
    "failure_marker": (GOOD.replace("[pass] first","[fail] unexpected\n[pass] first"),0),
    "missing_oracle": (GOOD.replace(ORACLE+"\n",""),0),
    "vacuous_oracle": (GOOD.replace("43592","0"),0),
    "reduced_oracle_population": (GOOD.replace("43592","40018").replace("40663","1"),0),
    "duplicate_oracle": (GOOD.replace("2 tests",ORACLE+"\n2 tests"),0),
    "zero_direct_comparisons": (GOOD.replace("426 direct","0 direct"),0),
    "nonzero_differences": (GOOD.replace("0 differences","1 differences"),0),
    "missing_final_oracle": (GOOD.replace(FINAL+"\n",""),0),
    "decreasing_oracle_count": (GOOD.replace("43592","40662"),0),
    "duplicate_final_oracle": (GOOD+FINAL+"\n",0),
    "reordered_oracles": (GOOD.replace(ORACLE,"temporary").replace(FINAL,ORACLE).replace("temporary",FINAL),0)}
def refusal(data):
    def check(self):
        with self.assertRaises(ValueError): gate.validate_output(SOURCE,*data)
    return check
for name,data in CASES.items():
    setattr(Completion,"test_"+name,refusal(data))
if __name__ == "__main__":
    unittest.main()
