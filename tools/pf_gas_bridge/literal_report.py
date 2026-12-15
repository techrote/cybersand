"""Retain the actual historical literal refusal, independently of bridge status."""
import argparse
import itertools
import json
from pathlib import Path

from bridge import compare_same_domain, require, verify_policy


def write_literal_report(directory: Path) -> dict:
    expected = set(itertools.product((0, 1), (0, 1, 2), (1, 4), (0, 1), range(3)))
    observed = set()
    refusals = []
    literal_passes = []
    for line in (directory / "records.jsonl").read_text(encoding="utf-8").splitlines():
        row = json.loads(line)
        case, records = row["case"], row["records"]
        key = tuple(case[name] for name in ("gas", "variant", "workers", "mask", "repetition"))
        require(key in expected and key not in observed, "duplicate or unknown literal case")
        observed.add(key)
        require(set(records) == {"historical", "pre", "candidate"}, "incomplete native source roles")
        for label, record in records.items():
            require(all(record[name] == value for name, value in case.items()), "native case readback differs")
            verify_policy(record, historical=label == "historical", gas=case["gas"], variant=case["variant"])
        compare_same_domain(records["pre"], records["candidate"])
        left, right = records["historical"]["hashes"], records["candidate"]["hashes"]
        first = next((i for i, (a, b) in enumerate(zip(left, right)) if a != b), None)
        if first is None:
            literal_passes.append(case)
        else:
            refusals.append({"case": case, "first_differing_tick": first,
                "historical_hash": left[first], "candidate_hash": right[first],
                "message": "PHYSICAL HASH MISMATCH " + " ".join(f"{name}={value}" for name, value in case.items()) + f" tick={first}"})
    require(observed == expected, "incomplete original literal matrix")
    result = {"historical_literal_status": "FAIL" if refusals else "PASS",
              "literal_cases": len(observed), "refusals": refusals,
              "literal_passes": literal_passes, "same_catalogue_literal_status": "PASS",
              "interpretation": "Historical literal failure retained. Acceptance additionally requires every captured byte to match after the sole registered policy identity substitution."}
    (directory / "historical-literal-comparison.json").write_text(json.dumps(result, indent=2) + "\n", encoding="utf-8")
    return result


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path)
    report = write_literal_report(parser.parse_args().directory)
    print(json.dumps({key: report[key] for key in ("historical_literal_status", "literal_cases", "same_catalogue_literal_status")}))
