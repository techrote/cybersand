#!/usr/bin/env python3
"""Fail closed before selecting the historical literal or expanded strict gate."""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess

from bridge import select_domain


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--report", type=Path, required=True)
    parser.add_argument("--github-output", type=Path)
    args = parser.parse_args()
    root = Path(__file__).resolve().parents[2]
    path = root / "native/include/cybersand/liquid_policy_catalogue.hpp"
    raw = path.read_bytes()
    domain = select_domain(raw.decode("utf-8"))
    source = subprocess.check_output(["git", "-C", str(root), "rev-parse", "HEAD"], text=True).strip()
    args.report.parent.mkdir(parents=True, exist_ok=True)
    args.report.write_text(json.dumps({"domain": domain, "source": source,
        "catalogue_header_sha256": hashlib.sha256(raw).hexdigest(),
        "historical_failure": "job 152150871282, run 49429567397 attempt1: gas0/reference/worker1/mask0/repetition0/tick0",
        "interpretation": "historical uses original literal #405 gate; expanded requires literal pre-integration and full #405 stream bridge"}, indent=2) + "\n", encoding="utf-8")
    if args.github_output:
        with args.github_output.open("a", encoding="utf-8") as output:
            output.write(f"domain={domain}\n")
    print(f"Actual source policy domain: {domain}")


if __name__ == "__main__":
    main()
