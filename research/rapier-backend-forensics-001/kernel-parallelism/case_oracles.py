"""Nonvacuous process-output oracles shared by the standalone and cached runners.

An oracle match for released-zero-dt-miss records an expected physics defect.
It never turns the failed query contract into a successful query result.
"""
from __future__ import annotations


def assess(data: dict, arguments: list[str], oracle: str, parallel: bool) -> list[str]:
    errors: list[str] = []

    def require(condition: bool, message: str) -> None:
        if not condition:
            errors.append(message)

    if not isinstance(data, dict):
        return ["output is not a JSON object"]
    require(data.get("rapier") == "0.36.1", "unexpected Rapier version")
    require(data.get("parallel_feature") is parallel, "wrong parallel feature profile")
    require(data.get("threads") == int(arguments[-1]), "wrong configured pool size")

    if oracle in {"released-zero-dt-miss", "all-queries-visible"}:
        mode, count_text, moved_text, kind, refreshes_text, _ = arguments
        count, moved, refreshes = int(count_text), int(moved_text), int(refreshes_text)
        require(data.get("schema") == "rapier-backend-query-boundary-v1", "wrong query schema")
        require(data.get("mode") == mode and data.get("body_kind") == kind, "wrong query input")
        require(data.get("colliders") == count and data.get("moved") == moved, "wrong collider counts")
        require(data.get("initial_bvh_leaves") == count and data.get("initial_position_hits") == count,
                "fixture did not start with all collider leaves and hits")
        rows = data.get("rows")
        if not isinstance(rows, list) or len(rows) != refreshes or refreshes <= 0:
            return errors + ["missing or wrong number of query observations"]
        for index, row in enumerate(rows):
            if not isinstance(row, dict):
                return errors + ["query observation is not an object"]
            require(row.get("refresh_index") == index, "wrong query observation order")
            if oracle == "released-zero-dt-miss" and index == 0:
                require(row.get("bvh_leaves") == 0 and row.get("live_position_hits") == 0,
                        "released negative control did not expose an empty BVH")
                require(all(row.get(key) is False for key in
                            ["moved_hit", "old_hit", "untouched_hit", "query_contract_pass"]),
                        "released negative control did not miss all tested locations")
            else:
                require(row.get("bvh_leaves") == count and row.get("live_position_hits") == count,
                        "query refresh did not retain all collider leaves and hits")
                require(row.get("moved_hit") is True and row.get("old_hit") is False
                        and row.get("untouched_hit") is True and row.get("query_contract_pass") is True,
                        "moved/old/untouched query observations violate the positive contract")
        if mode == "query-overlay":
            require(data.get("overlay_next_step_snapshot_equal_to_no_query_control") is True,
                    "restored query overlay changed the next full snapshot")
    elif oracle == "exact-bvh-and-pair-order":
        count = int(arguments[1])
        require(data.get("schema") == "rapier-backend-bvh-kernels-v1", "wrong BVH schema")
        require(data.get("input_leaves") == count, "wrong BVH input size")
        require(data.get("comparison") == ("serial-vs-parallel" if parallel else "serial-self-control"),
                "wrong BVH comparison class")
        rows = data.get("rows")
        if not isinstance(rows, list) or len(rows) != 6:
            return errors + ["missing or wrong number of BVH churn cycles"]
        for cycle, row in enumerate(rows, start=1):
            if not isinstance(row, dict):
                return errors + ["BVH observation is not an object"]
            expected_leaves = count if cycle % 2 else count - (count + 30) // 31
            require(row.get("cycle") == cycle and row.get("leaves") == expected_leaves,
                    "wrong BVH cycle or insertion/removal population")
            require(all(row.get(key) is True for key in ["serialized_bvh_equal", "pair_sequence_equal",
                                                        "changed_pair_sequence_equal"]),
                    "serial/parallel bytes or ordered pairs diverged")
            pairs, changed = row.get("pairs"), row.get("changed_pairs")
            require(type(pairs) is int and type(changed) is int and 0 <= changed <= pairs,
                    "invalid ordinary/change-filtered pair counts")
            if expected_leaves > 1:
                require(type(pairs) is int and type(changed) is int and pairs > 0 and changed > 0,
                        "nontrivial BVH input did not exercise both pair traversals")
    elif oracle == "serial-kernel-does-not-help-unrelated":
        require(data.get("schema") == "rapier-backend-bvh-serial-queue-v2", "wrong queue-probe schema")
        require(data.get("input_leaves") == int(arguments[1])
                and data.get("leaf_count") == int(arguments[1]), "wrong queue-probe population")
        require(data.get("occupied_worker_acknowledged") is True, "missing reserved-worker acknowledgement")
        require(data.get("unrelated_job_executed_before_serial_kernel_return") is False,
                "explicit serial kernels executed the unrelated marker")
        require(data.get("explicit_yield_control_executed_marker") is True,
                "explicit Rayon yield did not execute the eligible marker")
        require(data.get("sentinel_received_after_kernel") is True, "queued marker did not finish")
        require(type(data.get("pairs")) is int and data["pairs"] > 0, "queue probe had no overlapping pairs")
    else:
        errors.append("unknown oracle")
    return errors
