#!/usr/bin/env python3
"""Run distinct current/docs/historical/retrieval gates and retain each result."""
from pathlib import Path
import argparse
import hashlib
import json
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[3]

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    out = args.output.resolve()
    if out.exists() and any(out.iterdir()):
        parser.error("--output must be new or empty")
    out.mkdir(parents=True, exist_ok=True)
    commands = [
        ("docs", [sys.executable, "tools/ci/check_docs.py"]),
        ("repository", [sys.executable, "tools/ci/check_repository.py"]),
        ("historical-m11", [sys.executable, "tools/ci/check_m11_consistency.py"]),
        ("retrieval", [sys.executable, "tools/docs/retrieval_eval.py", "--output", str(out / "retrieval.json")]),
        ("terramechanics-retrieval", [sys.executable, "tools/docs/retrieval_eval.py", "--queries", "docs/reference/retrieval-questions-terramechanics.json", "--output", str(out / "terramechanics-retrieval.json")]),
        ("provider", [sys.executable, "tools/ci/check_ci_provider_policy.py"]),
        ("whitespace", ["git", "diff", "--check", "HEAD^", "HEAD"]),
    ]
    results = []
    for name, command in commands:
        log = out / (name + ".log")
        try:
            with log.open("w", encoding="utf-8") as stream:
                run = subprocess.run(command, cwd=ROOT, stdout=stream, stderr=subprocess.STDOUT, timeout=900)
            code = run.returncode
        except subprocess.TimeoutExpired:
            code = 124
        print(name + ": " + str(code), flush=True)
        if code:
            print(log.read_text(encoding="utf-8", errors="replace")[-16000:])
        results.append({"name":name, "command":command, "returncode":code, "sha256":hashlib.sha256(log.read_bytes()).hexdigest()})
    result = {"status":"pass" if all(r["returncode"] == 0 for r in results) else "fail",
              "source":subprocess.check_output(["git","rev-parse","HEAD"],cwd=ROOT,text=True).strip(),
              "checks":results}
    (out / "documentation.json").write_text(json.dumps(result,indent=2)+"\n",encoding="utf-8")
    return int(result["status"] != "pass")

if __name__ == "__main__":
    raise SystemExit(main())
