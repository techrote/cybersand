"""Source-built 001A serial epoch qualification; no production pin changes.

Compare the exact pre-increment literal clear with the new source against
identical headers/other compilation inputs. All outputs are raw evidence.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shlex
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[2]
BASE = "7f9d65c5e862ef005c8b70e7743b1af244469d16"
BASE_WORLD = "4b0d32f612566291402d8c29121906e256e8e251"
WRAP_BLOB = "efea6193e640ec13f85432a25fc9afac77386bda"
FAMILIES = ("quiet", "flora", "freemass", "pressure", "wave", "serial",
            "pressure_bulk", "pressure_bulk_inertia")
WITNESS = "if (!epoch_wrapped && chunk->changed_this_tick)"
ORACLE = "EPOCH_CLEAR_CERTIFICATE_VIOLATION"
SOURCE = ROOT / "native/src"
WIN = os.name == "nt"


def git(*args):
    return subprocess.check_output(["git", *args], cwd=ROOT)


def digest(data):
    return hashlib.sha256(data).hexdigest()


def require(ok, reason):
    if not ok:
        raise RuntimeError(reason)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--suite", choices=("quick", "remaining", "certificate", "wrap", "water"), required=True)
    parser.add_argument("--sanitize", action="store_true")
    args = parser.parse_args()
    require(not (WIN and args.sanitize), "this sanitizer lane requires GCC")
    out = ROOT / "build" / ("epoch-001a-" + args.suite + ("-asan" if args.sanitize else ""))
    out.mkdir(parents=True, exist_ok=True)
    evidence = out / "evidence"
    evidence.mkdir(exist_ok=True)
    status = []
    head = git("rev-parse", "HEAD").decode().strip()
    require(not os.environ.get("GITHUB_SHA") or head == os.environ["GITHUB_SHA"],
            "checkout is not the workflow's exact source")
    require(git("merge-base", "--is-ancestor", BASE, head) == b"", "base not in candidate ancestry")
    require(git("diff", "--name-only", BASE, head, "--", "native/include", "native/src").decode().splitlines()
            == ["native/src/world.cpp"], "compiled-source frontier differs; literal control cannot be reused")
    require(git("hash-object", "native/tests/test_epoch_wrap.cpp").decode().strip() == WRAP_BLOB,
            "original wrap fixture altered")
    require(git("diff", "--name-only", BASE, head, "--", "native/tests/test_pf_renaissance.cpp",
                "native/tests/test_wave_flow.cpp") == b"", "original Water tests changed")
    require(git("status", "--porcelain", "--untracked-files=no") == b"", "tracked checkout is dirty")
    literal = out / "world-literal.cpp"
    literal.write_bytes(git("show", BASE + ":native/src/world.cpp"))
    require(git("hash-object", str(literal)).decode().strip() == BASE_WORLD, "wrong literal-control source")
    candidate = SOURCE / "world.cpp"
    identity = {
        "head": head,
        "tree": git("rev-parse", "HEAD^{tree}").decode().strip(),
        "literal_base": BASE,
        "literal_world": BASE_WORLD,
        "candidate_world": git("hash-object", str(candidate)).decode().strip(),
        "sha256_header": git("hash-object", "native/include/cybersand/sha256.hpp").decode().strip(),
        "suite": args.suite,
        "sanitizer": args.sanitize,
        "runner_os": os.environ.get("RUNNER_OS", sys.platform),
    }
    (evidence / "identity.json").write_text(json.dumps(identity, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(identity), flush=True)
    if WIN:
        compiler = ["cl"]
        flags = ["/nologo", "/std:c++20", "/EHsc", "/W4", "/O2",
                 "/I" + str(ROOT / "native/include"), "/I" + str(SOURCE)]
        linkflags = ["/nologo", "/EHsc"]
        suffix = ".obj"
        exe = ".exe"
    else:
        compiler = shlex.split(os.environ.get("CXX", "g++"))
        flags = ["-std=c++20", "-Wall", "-Wextra", "-Wpedantic", "-Wconversion", "-Wshadow",
                 "-pthread", "-I" + str(ROOT / "native/include"), "-I" + str(SOURCE)]
        linkflags = ["-pthread"]
        if args.sanitize:
            san = ["-fsanitize=address,undefined", "-fno-omit-frame-pointer"]
            flags += ["-O1", "-g", *san]
            linkflags += san
        else:
            flags += ["-O2"]
        suffix = ".o"
        exe = ""

    env = os.environ.copy()
    if args.sanitize:
        env["UBSAN_OPTIONS"] = "halt_on_error=1"
        env["ASAN_OPTIONS"] = "halt_on_error=1"

    def execute(command, label, limit=900):
        print("EXEC", label, subprocess.list2cmdline([str(x) for x in command]), flush=True)
        started = time.monotonic()
        stdout = evidence / (label + ".stdout")
        stderr = evidence / (label + ".stderr")
        code = None
        try:
            with stdout.open("wb") as a, stderr.open("wb") as b:
                code = subprocess.run([str(x) for x in command], cwd=ROOT, env=env,
                                      stdout=a, stderr=b, timeout=limit).returncode
        except subprocess.TimeoutExpired:
            print("TIMEOUT", label, flush=True)
        a, b = stdout.read_bytes(), stderr.read_bytes()
        rec = {"label": label, "exit": code, "seconds": round(time.monotonic() - started, 3),
               "stdout_sha256": digest(a), "stderr_sha256": digest(b)}
        status.append(rec)
        print(json.dumps(rec), flush=True)
        if code != 0:
            print(b.decode(errors="replace")[-4000:], flush=True)
        return code, a, b

    def checked(command, label):
        code, a, b = execute(command, label)
        require(code == 0, label + " failed")
        return a, b

    def obj(source, name, verify=False):
        dest = out / (name + suffix)
        defines = (["/DCYBERSAND_VERIFY_EPOCH_CLEAR_CERTIFICATE"] if WIN
                   else ["-DCYBERSAND_VERIFY_EPOCH_CLEAR_CERTIFICATE"]) if verify else []
        options = ["/c", "/Fo" + str(dest), str(source)] if WIN else ["-c", str(source), "-o", str(dest)]
        checked(compiler + flags + defines + options, "compile-" + name)
        return dest

    def link(objects, name):
        dest = out / (name + exe)
        output = ["/Fe:" + str(dest)] if WIN else ["-o", str(dest)]
        checked(compiler + linkflags + [str(x) for x in objects] + output, "link-" + name)
        return dest

    failures = []
    try:
        if not WIN:
            checked(compiler + ["--version"], "compiler-version")
        common = [obj(SOURCE / (name + ".cpp"), name) for name in
                  ("material_rules", "scheduler_geometry", "settled_world_discovery", "render_snapshot")]
        # Certificate and wrap runs deliberately enable the all-cell oracle.
        # Original Water suites execute the uninstrumented production source.
        candidate_obj = obj(candidate, "world-candidate", verify=args.suite != "water")
        if args.suite == "water":
            common.append(obj(SOURCE / "c_api.cpp", "c_api"))
            pf = obj(ROOT / "native/tests/test_pf_renaissance.cpp", "pf-renaissance")
            driver = out / "pf-main.cpp"
            driver.write_text(
                '#include <cstdio>\n#include <exception>\n'
                'void test_pf_renaissance_gas_modes();\n'
                'int main(){try {test_pf_renaissance_gas_modes();'
                'std::puts("PF_RENAISSANCE: 12 original subtests PASS");return 0;}'
                'catch(const std::exception& e){std::fprintf(stderr,"%s\\n",e.what());return 1;}}\n',
                encoding="utf-8")
            pfe = link(common + [candidate_obj, pf, obj(driver, "pf-driver")], "pf-renaissance")
            wave = obj(ROOT / "native/tests/test_wave_flow.cpp", "wave-flow")
            wavee = link(common + [candidate_obj, wave], "wave-flow")
            for name, path in [("pf-renaissance", pfe), ("wave-flow", wavee)]:
                try:
                    a, _ = checked([path], "original-" + name)
                    if name == "pf-renaissance":
                        require(b"PF_RENAISSANCE: 12 original subtests PASS" in a, "incomplete PF result")
                    else:
                        result = re.search(rb"WAVE_FLOW: (\d+) tests; 0 failures \((\d+) registered\)", a)
                        require(result and result[1] == result[2], "incomplete original Wave registry")
                    print(a.decode(errors="replace"), flush=True)
                    print("QUALIFIED_ORIGINAL", name, flush=True)
                except RuntimeError as error:
                    failures.append(str(error))
        else:
            base_obj = obj(literal, "world-literal")
            test_name = "test_epoch_wrap" if args.suite == "wrap" else "test_epoch_clear_certificate"
            test = obj(ROOT / ("native/tests/" + test_name + ".cpp"), test_name)
            base_exe = link(common + [base_obj, test], "literal")
            cand_exe = link(common + [candidate_obj, test], "certificate")
            if args.suite == "wrap":
                for mode in ("dense", "sparse", "small", "none"):
                    worker_ref = None
                    for workers in (1, 4, 12):
                        name = f"{mode}-{workers}"
                        try:
                            a, _ = checked([base_exe, "800", str(workers), mode], name + "-literal")
                            b, diagnostic = checked([cand_exe, "800", str(workers), mode], name + "-certificate")
                            rows = re.findall(rb"(?m)^(\d+) [0-9a-f]{16}\r?$", b)
                            require(rows == [str(x).encode() for x in range(1, 801)], name + " truncated original trajectory")
                            require(a == b, name + " differs from literal baseline")
                            require(b"EPOCH_CLEAR_VERIFY" in diagnostic, name + " verifier absent")
                            require(worker_ref is None or worker_ref == b, name + " worker parity differs")
                            worker_ref = b
                            print("QUALIFIED_ORIGINAL_WRAP", name, "800 exact per-tick physical hashes", flush=True)
                        except RuntimeError as error:
                            failures.append(str(error))
            else:
                families = ("quiet",) if args.suite == "quick" else (
                    FAMILIES[1:] if args.suite == "remaining" else FAMILIES)
                for family in families:
                    try:
                        a, _ = checked([base_exe, "--trace", family], family + "-literal")
                        b, diagnostic = checked([cand_exe, "--trace", family], family + "-certificate")
                        rows = [line for line in b.splitlines() if line.startswith(family.encode() + b",")]
                        require(len(rows) == (20 if family == "serial" else 40), family + " truncated checkpoint population")
                        require(b"EPOCH_CERTIFICATE PASS checks=" in b, family + " missing terminal success")
                        require(a == b, family + " trace differs from literal baseline")
                        checks = re.findall(rb"EPOCH_CLEAR_VERIFY tick=(\d+) cleared=(\d+) skipped=(\d+)", diagnostic)
                        require(checks and any(int(x[1]) > 0 for x in checks), family + " missing literal wrap oracle")
                        if family == "quiet":
                            require(any(int(x[2]) > 0 for x in checks), "quiet never exercised a certified skip")
                        print(b.decode(errors="replace"), flush=True)
                        print("QUALIFIED_EPOCH", family, "checkpoints", len(rows),
                              "wrap observations", len(checks), "skipped chunks",
                              sum(int(x[2]) for x in checks), flush=True)
                    except RuntimeError as error:
                        failures.append(str(error))
                if args.suite == "quick":
                    try:
                        # Mutate only a throwaway build input, never the tracked source.
                        raw = candidate.read_text(encoding="utf-8")
                        require(raw.count(WITNESS) == 1, "adverse-control anchor changed")
                        mutant = out / "world-adverse.cpp"
                        mutant.write_text(raw.replace(WITNESS, "if (false && chunk->changed_this_tick)"),
                                          encoding="utf-8")
                        adverse = link(common + [obj(mutant, "world-adverse", verify=True), test], "adverse")
                        code, _, diagnostic = execute([adverse, "--trace", "quiet"], "missing-harvest-adverse")
                        require(code is not None and code != 0 and ORACLE.encode() in diagnostic,
                                "missing-harvest mutant was not rejected by the literal oracle")
                        print("QUALIFIED_ADVERSE missing-harvest rejected by literal zero oracle", flush=True)
                    except RuntimeError as error:
                        failures.append(str(error))
    except RuntimeError as error:
        failures.append(str(error))
    finally:
        (evidence / "results.json").write_text(json.dumps({"identity": identity, "commands": status,
                                                          "failures": failures}, indent=2) + "\n", encoding="utf-8")
        print("EPOCH_001A", "FAIL" if failures else "PASS", args.suite, json.dumps(failures), flush=True)
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
