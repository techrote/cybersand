---
title: GEN Places in the Workbench
status: Current
document-kind: guide
scope: Editing and reopening a Places recipe, the native catalogue and the identity of saved stretches
canonical-for: [gen-places-workbench-handover]
last-reviewed: 2026-12-27
related-documents: [../systems/gen-places.md, ../systems/gen-places-modules.md]
---

# GEN Places in the Workbench

## How do I revisit the recipe of a painted map?

Open **GEN Places**. The installed map starts with **Return to map**. Its seed, location, size, planner and
pinned choices describe where it began. **Save recipe** exports those instructions. Use **Save start** in
Workbench to keep the cells you painted and their separate layers as well.

On an installed stretch, tick **Generate it afresh** to preview the original recipe without your changes.
Changing a setting previews the revised recipe. Only **Open in Workbench** installs that proposal.
Untick the box on the original recipe to return without applying it. For another stretch with a saved
start in the suggested slot, **Open your saved map** opens its cells directly. Use **My starts** to
find a map saved under a different name or under a previous build's naming scheme.

## Where do the lists come from?

Choose **Salt coast** under Examples to see a document extend Harbour and add a family. The
[recipe catalogue](../systems/gen-places-modules.md) supplies the district titles and choices through
`Places.places_catalogue(own)`. Zero weight leaves a family out of random choice. An
explicit district pin can still name it. Scroll the weights to see additional families and eras.
The planner also exposes each part's rule, module, bounds, bearing and cover points through
`CyberWorldGenerator.get_places_parts()`.

## Which planner made my map?

The [site plan](../systems/gen-places.md) records `gen_places.places.planner`, currently 3.
A missing stamp can also mean an early version 3 build. The form keeps it absent on export and warns
about joins. The native planner refuses to continue a recipe explicitly stamped with another version.
The painted map can still open.

## What changed during integration?

The earlier form rebuilt settings from its built-in choices and lost the sky and custom kinds. The
current form starts with a private copy and edits the fields that changed. A loaded non-preset size
becomes a choice for that recipe. Declaration order survives saving, so an extension can still name a
variant defined above it. The suggested slot now distinguishes different canvas widths for a seed.

The donor handover separately reported a stale authored name after switching maps with Breakable on.
That report concerns map switching, outside the scope of the recipe round-trip.

## Windows authoring check · 27 December 2026

The form and save changes over `618b1036939d9f0ff0716023b6b2373b0d19c8e9` used Godot 4.7
`5b4e0cb0f`, Forward+ on a TITAN RTX and the local preflight extension with SHA-256
`0e71a38e58d084920fe2a2f4ac43c2e95cdfce4f274acbda0430f99093da28f2`. Run
`godot --path godot --script res://tests/test_gen_places_reopen.gd` in an isolated profile.
This scripted check passed 25 assertions with the default workers and a 185 s process timeout.
It compared every cell in the original 198-material `setup-wave-hybrid-eval.json` against its
painted rectangles. It also used a 1152 × 1216 Salt coast recipe with a dependent variant, exported it,
reopened a separately named start and checked a hand-painted material 260 with finish 82.

During integration the existing `test_gen_places.gd` and `test_gen_places_wide.gd` passed 72 and 50
checks respectively. A scripted check of Caldera Works, Last Shelter and the research tower opened
each form, exported the original recipe, explicitly previewed it and returned without replacing the map.
Each preview's Play bytes matched the shipped Play plane on that build. This evidence covers the
preflight planner and form. Later native revisions and the packaged player need their own evidence.
