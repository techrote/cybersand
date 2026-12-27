---
title: GEN Places, what the Workbench side still needs
status: Current
document-kind: guide
scope: Contract between the GEN Places planner and the Workbench form, save slots and persistence. Lists what the generator now offers and what the Workbench does not use yet
canonical-for: [gen-places-workbench-handover]
last-reviewed: 2026-12-27
related-documents: [../systems/gen-places.md, ../systems/gen-places-modules.md]
---

# GEN Places, what the Workbench side still needs

The generator is done with these; the Workbench side is not started. Nothing here was changed in the form.

## What must the form carry that it drops today?

`places.catalogue`. `gen_places_dialog.gd` rebuilds a recipe from its own fields, so opening the form on a map with its own
kinds of place loses them, and the preview then refuses the unknown family by name. The installed map is not harmed. Until
this is done such recipes open with `--places=salt-coast` or through `Places.install`, and are not in the form's list.

## Where do the lists come from?

`Places.places_catalogue(own)` is the authority: kinds, variants and titles for the district lists, and one weight per kind.
`Places.FAMILIES` repeats the shipped ones; a test keeps the two equal. Every setting comes with `least`, `most`, `standard`,
`names` and a sentence, enough to build controls for any module without knowing it.

## What can be shown on the map?

`CyberWorldGenerator.get_places_parts()` lists each part's rule, module, bounds, bearing and cover points in canvas cells.

## How should a saved map say which planner made it?

The start's recipe carries it: `gen_places.places.planner`, currently 3. A start without the number is from version 1 or 2.
`Places.earlier()` compares it, the native planner refuses a recipe that names another version, and a saved map is always opened
from its cells, never planned again.

## Which persistence issue is known and left alone?

The stale Authored start name after switching maps with Breakable on.
