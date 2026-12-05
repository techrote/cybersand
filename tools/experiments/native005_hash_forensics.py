#!/usr/bin/env python3
"""Isolated PressureFlow hash-stream forensics, not an admission/hash migration.

Instrument only detached, clean, exact-source scratch worktrees. Capture the
existing serial hash input, independently evaluate literal bytes in Python, and
report strict equality separately from the one explicitly named policy field.
Never modify expected historical hashes or alter production World semantics.
"""
import argparse
import hashlib
import json
from pathlib import Path
import struct
import subprocess

SEED = 1469598103934665603
PRIME = 1099511628211
APPENDED = {135: (2, 0), 142: (2, 0), 144: (2, 0), 149: (2, 0), 161: (2, 0)}
OLD = "6c63622d6c69717569642d706f6c69637900010082b5ab9a6e87ae817072390105052f8a5ac6d0ee22b3301cd973efdfc7fdbad333c608f875e3d8b5730f1d3b81a54dbeff9579b433e061535610a8bfa276e2370b0003000300080002000c000200100002001400020015000200180002001e000200200002002100020024000200010301000800000000000000200000000000"
NEW = "6c63622d6c69717569642d706f6c696379000100ad715dd45c3dd077246dbea723fb7d0e657bd56ec619ebc309ce0701177a257dc957ecf90e193e0ca861a52290630c7bcbdebf74f0bbe7d240f00ac8d3a02f92100003000300080002000c000200100002001400020015000200180002001e000200200002002100020024000200870002008e0002009000020095000200a1000200010301000800000000000000200000000000"


def require(ok, msg):
    if not ok:
        raise ValueError(msg)


def sha(data):
    return hashlib.sha256(data).hexdigest()


def fnv(data):
    h = SEED
    for byte in data:
        h = ((h ^ byte) * PRIME) & ((1 << 64) - 1)
    return h


def decode(data):
    pos = 0

    def take(n):
        nonlocal pos
        require(n >= 0 and pos + n <= len(data), "truncated canonical policy")
        value = data[pos:pos+n]
        pos += n
        return value

    def u(n):
        return int.from_bytes(take(n), "little")

    def blocks(count, width):
        result = []
        for _ in range(count):
            owner, version, n = u(width), u(2), u(4)
            require(n % 4 == 0, "non-int32 parameter block")
            result.append((owner, version, tuple(v[0] for v in struct.iter_unpack("<i", take(n)))))
        return result

    require(take(18) == b"lcb-liquid-policy\0", "policy domain")
    version, catalogue, capability = u(2), take(32).hex(), take(32).hex()
    assignments = {}
    for _ in range(u(2)):
        material = u(2)
        require(material not in assignments, "duplicate material assignment")
        assignments[material] = (u(1), u(1))
    families, materials = blocks(u(1), 1), blocks(u(2), 2)
    require(pos == len(data), "trailing policy bytes")
    return dict(length=len(data), digest=sha(data), version=version,
                catalogue=catalogue, capability=capability,
                assignments=assignments, families=families, materials=materials)


def check_policy(a, b):
    left, right = decode(bytes.fromhex(a["policy_bytes"])), decode(bytes.fromhex(b["policy_bytes"]))
    require(left["digest"] == a["policy_hash"] and right["digest"] == b["policy_hash"],
            "independent SHA256 disagrees with recorded policy")
    additions = {k: v for k, v in right["assignments"].items() if k not in left["assignments"]}
    require(left["length"] == 148 and right["length"] == 168, "unexpected policy wire shape")
    require(left["version"] == right["version"] == 1, "unexpected policy version")
    require(left["catalogue"] != right["catalogue"] and left["capability"] != right["capability"],
            "unexpected catalogue/capability identity")
    # Require precisely this known schema-5 extension; do not normalize arbitrary
    # changes to historical assignments or any parameter block.
    require(all(right["assignments"].get(k) == v for k, v in left["assignments"].items()),
            "historical assignment changed")
    require(additions == APPENDED and len(left["assignments"]) == 11, "unregistered assignment extension")
    require(left["families"] == right["families"] and left["materials"] == right["materials"],
            "parameter blocks changed")
    return dict(historical=left, expanded=right, appended_assignments=additions)


def compare_stream(a, b, old_digest, new_digest, old_expected, new_expected):
    require(fnv(a) == old_expected and fnv(b) == new_expected,
            "literal FNV disagrees with native reported hash")
    x, y = bytes.fromhex(old_digest), bytes.fromhex(new_digest)
    require(a.count(x) == b.count(y) == 1, "policy digest offset not unique")
    i, j = a.index(x), b.index(y)
    # Match exact prefix and suffix, not only a weak projected hash.
    left, right = a[:i] + a[i+32:], b[:j] + b[j+32:]
    equal = i == j and left == right
    first = next((k for k, (u, v) in enumerate(zip(left, right)) if u != v), None)
    if first is None and len(left) != len(right):
        first = min(len(left), len(right))
    return dict(historical_length=len(a), expanded_length=len(b),
                historical_sha256=sha(a), expanded_sha256=sha(b),
                historical_fnv=old_expected, expanded_fnv=new_expected,
                strict_hash_equal=old_expected == new_expected,
                strict_bytes_equal=a == b, policy_offset_historical=i, policy_offset_expanded=j,
                non_policy_bytes_equal=equal, first_non_policy_difference=first)


CAPTURE = r"""
// Native005 forensic-only byte capture, injected in a detached scratch tree.
thread_local std::ofstream* native005_capture_stream = nullptr;
thread_local std::size_t native005_capture_count = 0;
class Native005Capture {
    std::ofstream out_;
public:
    Native005Capture() {
        const char* prefix = std::getenv("CYBERSAND_NATIVE005_LITERAL_PREFIX");
        if (!prefix) return;
        const auto index = native005_capture_count++;
        const char* limit_text = std::getenv("CYBERSAND_NATIVE005_LITERAL_LIMIT");
        const auto limit = limit_text ? std::stoull(limit_text) : 2ULL;
        if (index >= limit) return;
        if (native005_capture_stream != nullptr) std::abort();
        out_.open(std::string(prefix) + "-" + std::to_string(index) + ".bin", std::ios::binary);
        if (!out_) throw std::runtime_error("native005 literal capture open failed");
        native005_capture_stream = &out_;
    }
    bool enabled() const noexcept { return out_.is_open(); }
    ~Native005Capture() {
        if (out_.is_open()) {
            native005_capture_stream = nullptr;
            out_.close();
            if (!out_) std::abort();
        }
    }
};
"""


def git(root, *args):
    return subprocess.check_output(["git", "-C", str(root), *args]).strip()


def once(s, before, after):
    require(s.count(before) == 1, "unexpected source anchor: " + before[:90])
    return s.replace(before, after, 1)


def instrument(root, expected):
    require(git(root, "rev-parse", "HEAD").decode() == expected, "source identity mismatch")
    require(subprocess.run(["git", "-C", str(root), "symbolic-ref", "-q", "HEAD"],
                           stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL).returncode == 1,
            "instrumentation requires a detached scratch checkout")
    require(not git(root, "status", "--porcelain"), "scratch checkout is dirty")
    paths = ["native/src/world.cpp", "native/src/world_pressure.inc"]
    original = {p: (root / p).read_bytes() for p in paths}
    for p in paths:
        require(original[p] == subprocess.check_output(["git", "-C", str(root), "show", f"HEAD:{p}"]),
                "source byte mismatch: " + p)
    w, p = (original[name].decode() for name in paths)
    w = once(w, '#include "cybersand/world.hpp"\n', '#include "cybersand/world.hpp"\n#include <fstream>\n#include <string>\n#include <cstdlib>\n')
    anchor = "void hash_byte(std::uint64_t& hash, std::uint8_t byte) noexcept {\n"
    w = once(w, anchor, CAPTURE + anchor + "    if (native005_capture_stream) native005_capture_stream->put(static_cast<char>(byte));\n")
    legacy = "std::uint64_t World::physical_state_hash() const {\n    return physical_state_hash_impl(std::nullopt);\n}"
    modern = "    const auto hash = physical_state_hash_impl(ZeroRunFnv1a{kPhysicalStateHashInitial}, std::nullopt);\n"
    if legacy in p:
        p = once(p, legacy, legacy.replace("    return", "    Native005Capture capture;\n    return"))
        mode = "historical serial"
    else:
        p = once(p, modern, modern + """    {
        Native005Capture capture;
        if (capture.enabled() && hash != physical_state_hash_oracle(std::nullopt))
            throw std::runtime_error("native005 production/oracle hash mismatch");
    }
""")
        mode = "expanded serial oracle versus production"
    modified = dict(zip(paths, [w.encode(), p.encode()]))
    for name, data in modified.items():
        (root / name).write_bytes(data)
    return dict(commit=expected, tree=git(root, "rev-parse", "HEAD^{tree}").decode(), mode=mode,
                original_sha256={k: sha(v) for k, v in original.items()},
                instrumented_sha256={k: sha(v) for k, v in modified.items()})


def compare(args):
    a, b = (json.loads(path.read_text()) for path in (args.old_record, args.new_record))
    require(a["hash_version"] == b["hash_version"] == 2, "unexpected physical hash domain")
    for key in ("gas", "variant", "workers", "mask", "repetition"):
        require(a[key] == b[key], "fixture identity mismatch: " + key)
    policy = check_policy(a, b)
    old_hashes, new_hashes = [a["initial_hash"], *a["hashes"]], [b["initial_hash"], *b["hashes"]]
    require(len(old_hashes) == len(new_hashes) == 41 and 0 < args.count <= 41, "invalid trace extent")
    rows = []
    for i in range(args.count):
        old = Path(f"{args.old_prefix}-{i}.bin").read_bytes()
        new = Path(f"{args.new_prefix}-{i}.bin").read_bytes()
        rows.append(dict(index=i, **compare_stream(old, new, a["policy_hash"], b["policy_hash"],
                                                   old_hashes[i], new_hashes[i])))
    report = dict(disposition="diagnostic only; strict historical assertion is unchanged",
                  fixture={k: a[k] for k in ("gas", "variant", "workers", "mask", "repetition")},
                  policy=policy, strict_all_41_hashes_equal=old_hashes == new_hashes,
                  all_captured_non_policy_bytes_equal=all(row["non_policy_bytes_equal"] for row in rows),
                  captured_rows=rows)
    args.output.write_text(json.dumps(report, indent=2) + "\n")
    return int(not report["all_captured_non_policy_bytes_equal"])


def self_test():
    a = {"policy_bytes": OLD, "policy_hash": "eccb87d22dd09857e5c20be479ae7fb9733dc30fc7c82a1b56ac38aa161ac769"}
    b = {"policy_bytes": NEW, "policy_hash": "acbb25bce04d44bc939532c5e309f5626a846b0b185317b3a405b14dda5b1ade"}
    policy = check_policy(a, b)
    x, y = b"literal-prefix" + bytes.fromhex(a["policy_hash"]) + b"suffix", b"literal-prefix" + bytes.fromhex(b["policy_hash"]) + b"suffix"
    def check(u, v):
        return compare_stream(u, v, a["policy_hash"], b["policy_hash"], fnv(u), fnv(v))
    row = check(x, y)
    require(row["non_policy_bytes_equal"] and not row["strict_hash_equal"], "explicit policy field control")
    require(not check(x, y+b"x")["non_policy_bytes_equal"], "extra bytes concealed")
    require(not check(x, b"X"+y[1:])["non_policy_bytes_equal"], "prefix change concealed")
    for bad in (dict(b, policy_bytes=NEW[:-2]), dict(b, policy_hash="00"*32)):
        try:
            check_policy(a, bad)
        except ValueError:
            pass
        else:
            raise ValueError("malformed policy accepted")
    print(json.dumps(dict(status="PASS", historical_policy=policy["historical"],
                          expanded_policy=policy["expanded"], synthetic_literal_control=row), indent=2))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="command", required=True)
    sub.add_parser("self-test")
    ins = sub.add_parser("instrument")
    ins.add_argument("checkout", type=Path)
    ins.add_argument("expected_sha")
    cmp = sub.add_parser("compare")
    for arg in ("old_record", "new_record", "old_prefix", "new_prefix", "output"):
        cmp.add_argument(arg, type=Path)
    cmp.add_argument("--count", type=int, default=2)
    args = parser.parse_args()
    if args.command == "self-test":
        self_test()
    elif args.command == "instrument":
        print(json.dumps(instrument(args.checkout, args.expected_sha), indent=2))
    else:
        return compare(args)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
