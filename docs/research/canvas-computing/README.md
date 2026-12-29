---
title: The Logic Foundry
status: Current
document-kind: guide
scope: Opening, modifying and replaying the editable material computer on Windows
canonical-for: [logic-foundry]
last-reviewed: 2026-12-29
related-documents: [WIP-JOURNAL.md]
---

# The Logic Foundry

In Shared Workbench open **Maps → The Logic Foundry**. Press **P**.
Look at the eight racks left to right, starting with the least significant bit.
The default 93 + 78 produces 171. Q0 enables glass recovery and Q1 feeds
the salt line. Wait for the delayed startup interlocks. Restore start replenishes
stock. Save under a new name to keep an editable starting arrangement.

Run `python tools/worlds/logic_foundry.py` to rebuild the Play and JSON files.
Run `godot --headless --path godot -s res://tests/test_foundry.gd` for the
native trials and `godot --path godot -s res://tests/test_workbench_foundry.gd -- --lighting --panorama --independent-simulation`
on a Vulkan desktop for Workbench. See the [integration log](WIP-JOURNAL.md).
