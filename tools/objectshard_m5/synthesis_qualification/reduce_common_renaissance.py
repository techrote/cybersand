"""Successor comparative reduction preserving the original corpus dispositions."""
from canonical import digest_value, require
from common_renaissance import subset
from reduce_common_subset import reduce_common_subset
from reduce_engine import capture


def reduce_common_renaissance(report):
    selected = subset()
    require(report.get("additional_retained_source_cells") == 93,
            "Successor omitted its additional source deviation")
    for row in report.get("records", []):
        if "representation" in row:
            require(row.get("additional_retained_source_cells") == 93 and
                    "93-cell" in row.get("deviations", [""])[0],
                    "Successor changed its explicit retained source domain")
            payload = capture(row["capture"])
            source = digest_value(payload["source_id"])
            x, y, width, _ = payload["source_bounds"]
            original = {(64 + atom["x"], 32 + atom["y"])
                        for atom in row["original_fixture"]["cells"]}
            retained = {(px, py) for py in range(32, 40) for px in range(40, 50)}
            retained.update((px, 32) for px in range(50, 63))
            actual = set()
            for atom in row["initial_inventory"]["coherent_atoms"]:
                require(digest_value(atom["source_id"]) == source and
                        [atom[key] for key in ("material", "state_a", "state_b", "temperature", "role")] == [43, 0, 0, 200, 1],
                        "Successor retained source has unrelated material authority")
                point = (x + atom["local_index"] % width, y + atom["local_index"] // width)
                require(point not in actual, "Successor source duplicates a coordinate")
                actual.add(point)
            require(actual == retained | original and not retained & original,
                    "Successor additional source geometry differs from its declared partial input")
    result = reduce_common_subset(report, selected, retained_cells=93)
    result["successor_selection"] = selected["schema"]
    result["historical_adverse_comparisons"] = "Retained unchanged; no physical equivalence threshold inferred"
    return result
