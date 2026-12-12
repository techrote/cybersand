#!/usr/bin/env python3
"""Validate the explicit build/reuse request; never dispatch or publish a ref."""
from __future__ import annotations

import json
import os
from pathlib import Path

import common as c


def paint_trace_mode(value: dict) -> bool:
    enabled = value.get("paint_trace", False)
    c.require(type(enabled) is bool, "PAINT trace selection must be Boolean")
    if enabled:
        c.require(value["mode"] == "reuse" and
                  all(value.get(key) is False for key in ("deliver", "canonical_registry", "publish_runtime")),
                  "PAINT trace is diagnostic-only: genuine reuse and no delivery, registry or publication")
    return enabled


def main() -> int:
    value = c.request()
    context = c.context()
    c.require(c.git("rev-parse", "HEAD") == os.environ["GITHUB_SHA"], "Request checkout differs from workflow source")
    c.require(type(value.get("deliver")) is bool and type(value.get("canonical_registry")) is bool and type(value.get("publish_runtime")) is bool,
              "Request must explicitly select delivery, canonical registry and candidate publication")
    c.require(not value["publish_runtime"] or (value["canonical_registry"] and value["deliver"]),
              "Publication requires the complete unchanged registry and actual Linux/Windows application delivery")
    trace = paint_trace_mode(value)
    if value["canonical_registry"]:
        c.require(value["mode"] == "reuse", "Canonical registry requires committed exact original artifact selection")
        selected = json.loads((c.ROOT / "tools/cumulative_mechanical/runtime-selection.json").read_text())
        for platform in c.EXTENSIONS:
            row = selected["platforms"][platform]["native"]
            c.require(str(row["run_id"]) == str(value["producer"]["run_id"]) and row["source"] == value["producer"]["source_commit"] and
                      row["manifest_member"] == "native/native-candidate.json", "Canonical native selection differs from the requested producer")
    producer = value.get("producer", {})
    outputs = {"mode": value["mode"], "deliver": str(value["deliver"]).lower(), "paint_trace": str(trace).lower(),
               "canonical_registry": str(value["canonical_registry"]).lower(), "publish_runtime": str(value["publish_runtime"]).lower(),
               "runtime_run": str(producer.get("run_id", context["run_id"])),
               "runtime_attempt": str(producer.get("run_attempt", context["run_attempt"]))}
    if path := os.environ.get("GITHUB_OUTPUT"):
        with Path(path).open("a", encoding="utf-8") as stream:
            for name, item in outputs.items():
                stream.write(name + "=" + item + "\n")
    c.write(c.ROOT / "build/baseline010-request.json", {"source": c.git("rev-parse", "HEAD"), "tree": c.git("rev-parse", "HEAD^{tree}"),
                                                        "request": value, "context": context, "outputs": outputs})
    print(json.dumps(outputs))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
