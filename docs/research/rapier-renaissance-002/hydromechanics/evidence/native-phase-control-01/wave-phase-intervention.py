#!/usr/bin/env python3
"""Prepare an explicitly modified temporary native source tree for one causal test.

The intervention changes only Wave's round/continuation phase at a specified
research checkpoint. It is not a production fix, a save/restore API or permission
to discard other continuation state. The repository native tree is never edited.
"""
from __future__ import annotations
import hashlib, pathlib, shutil


def sha(data):
    return hashlib.sha256(data).hexdigest()


def prepare(repo: pathlib.Path, target: pathlib.Path):
    for name in ("include", "src"):
        shutil.copytree(repo / "native" / name, target / "native" / name, dirs_exist_ok=True)
    header = target / "native/include/cybersand/world.hpp"
    implementation = target / "native/src/world_wave.inc"
    changes = []
    modifications = [
        (header, "    [[nodiscard]] WaveFlowDiagnostics wave_flow_diagnostics() const noexcept;\n",
         "    [[nodiscard]] WaveFlowDiagnostics wave_flow_diagnostics() const noexcept;\n"
         "#ifdef CYBERSAND_RR002_WAVE_PHASE\n"
         "    // RR002 causal experiment only; not a persistence or production API.\n"
         "    void rr002_research_set_wave_round(std::uint32_t value) noexcept;\n"
         "    [[nodiscard]] std::uint32_t rr002_research_wave_round() const noexcept;\n"
         "#endif\n"),
        (implementation, "// Whole mass units moved through a face in one round.",
         "#ifdef CYBERSAND_RR002_WAVE_PHASE\n"
         "void World::rr002_research_set_wave_round(std::uint32_t value) noexcept {\n"
         "    if (wave_ != nullptr) wave_->round = value;\n"
         "}\n"
         "std::uint32_t World::rr002_research_wave_round() const noexcept {\n"
         "    return wave_ != nullptr ? wave_->round : 0;\n"
         "}\n"
         "#endif\n\n"
         "// Whole mass units moved through a face in one round.")]
    for path, old, new in modifications:
        before = path.read_bytes()
        text = before.decode()
        if text.count(old) != 1:
            raise ValueError(f"Expected one exact source insertion point: {path}")
        after = text.replace(old, new).encode()
        path.write_bytes(after)
        changes.append({"path": str(path.relative_to(target)), "before_sha256": sha(before),
                        "after_sha256": sha(after), "old_text": old, "new_text": new})
    return {"classification": "explicit diagnostic native variant: one Wave round/continuation-phase intervention",
            "patcher_sha256": sha(pathlib.Path(__file__).read_bytes()), "changes": changes,
            "production_source_modified": False}
