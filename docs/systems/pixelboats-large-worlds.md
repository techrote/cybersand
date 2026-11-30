---
title: Pixelboats large worlds
status: Draft / HOLD
canonical: pixelboats-large-worlds
---

# Pixelboats large worlds

The finite Workbench admission contract permits sides of 512 through 8192
cells, aligned to 64 cells, with a maximum area of 8,388,608 cells. Native
historical fixtures retain their existing 256-cell minimum. These limits are
shared by authored setup validation, material baseline files, painting and
native prepared construction. Individual edit budgets remain unchanged.

Pixelboats offers seven presets, labelled as **height × width**: 512×512,
512×768 (legacy), 512×2048, 1024×1024, 1024×2048, 1024×4096 and 1024×8192.
Internal Vector2i values use width first. The principal material-ID plane
requires 16 MiB and an RGBA8 plane requires 32 MiB; native simulation,
rendering and checkpoint storage are additional.

The complete finite canvas remains the physical simulation region. Camera
visibility is not permission to suspend physically active offscreen Water.
Existing sparse native activity, Wave sleeping, dirty rendering packets and
regional hard-surface invalidation remain the intended processing facilities.

## Qualification and recovery status

The original local admission implementation passed the standalone native
extent contract and 47 Godot assertions on pinned Godot 4.7 official before the
execution environment became unavailable. The GitHub recovery reconstruction
must be retested independently; original test results do not qualify
reconstructed source merely because its behavior is intended to match.

Canvas admission alone does not establish realistic 8192-wide navigation,
frame rates, physical Windows qualification or save/reopen correctness.
Those remain explicit gates for the integrated production candidate.
