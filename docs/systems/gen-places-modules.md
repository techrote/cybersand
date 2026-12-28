---
title: GEN Places modules, rules and kinds of place
status: Current
document-kind: contract
scope: The open catalogue behind GEN Places. Modules, sockets, rules, landforms, styles and services as data, their recipe notation, and the two-way link with GEN's module registry
canonical-for: [gen-places-modules, gen-places-catalogue, gen-places-rules, gen-places-sockets, gen-places-custom-kinds]
keywords: [GEN, places, module, socket, rule, kind, variant, landform, style, service, catalogue, extends, tune, stamp, native module, registry, recipe, bearing, cladding]
last-reviewed: 2026-12-27
related-documents: [gen-places.md, procedural-world-generation.md, native-module-connections-v2.md, native-architectural-modules.md, architectural-generator.md, ../operations/breakable-worlds.md]
---

# GEN Places modules, rules and kinds of place

## How does GEN Places decide what to build?

By data. A district is a **landform** that offers sockets, and a list of **rules** that put **modules** on them. Every
module offers sockets of its own, so later rules build on what stands. Harbour, Power station and the other shipped
kinds are written in the same notation a recipe uses. Any of them can be extended, changed or replaced.

| Term | What it is |
|---|---|
| Module | Something that can be built. It states which sockets it stands on, what can be set, and which sockets it offers |
| Socket | A place to fix something: a role, tags, a facing and an extent. Roles in use: `ground`, `deck`, `pier`, `face`, `under`, `slope`, `water`, `dock`, `span`, `opening`, `roof`, `top` |
| Rule | "Put this module on such sockets, this often, this wide, set like so." Rules run in order |
| Landform | How the ground is shaped: `plain`, `quay`, `cliff`, `benches`, `basins`, `dug`, `valley`, `pithead`, `wild`, `caldera`, `shelter`, `campus` |
| Kind | A landform with named variants, each a list of rules. The form calls a kind a family |
| Style | A period's way of building, with materials swapped by role |
| Service | Something machines give and need: power, steam, water, air, or one of your own |

The assembler books the stretch a module takes, keeps parts under what already hangs over them, and leaves a part out
when it does not fit. It never moves one part because another was added: each rule draws its choices from its own name.

## How do I see everything there is to build with?

`CyberWorldGenerator.get_places_catalogue(own = {})` returns modules with every setting, its range, standard and
explanation; landforms with their shapes; styles, services, material names; and all kinds with their rules. It also
checks a document: `ok` is false and `error` names the entry. `Places.places_catalogue()` wraps it. Outside the game:

```sh
make places-planes && build/places_planes --describe [catalogue.json]
```

## How do I add a kind of place, or change one?

Put a document under `places.catalogue`. It lives in the recipe and travels with the saved map.

```json
{"schema": 5, "seed": 3, "candidate": "places", "places": {
  "families": {"salt-coast": 1, "harbour": 1},
  "catalogue": {
    "styles":   {"tar": {"base": "concrete", "wall": "oak-tarred", "frame": "paint-banded"}},
    "services": {"brine": {"body": "verdigris", "thick": 4}},
    "modules":  {"stilt-street": {"on": ["water"], "width": [260, 420], "parts": [
      {"id": "legs", "module": "jacket", "on": "water", "take": "fill"},
      {"id": "floors", "module": "cage", "on": "pier", "of": "legs", "style": "tar"},
      {"id": "homes", "module": "lodging", "on": "deck", "take": "fill"}]}},
    "kinds": {
      "salt-coast": {"landform": "quay", "variants": {"main": {"ground": {"edge": 0.36}, "rules": [
        {"id": "street", "module": "stilt-street", "on": "water"},
        {"id": "pans", "module": "tank", "on": "ground", "take": "pack", "needs": ["brine"]}]}}},
      "harbour": {"variants": {"twin-arms": {"extends": "harbour/slip",
        "tune": {"arm": {"set": {"reach": [230, 300]}}}, "drop": ["tank"],
        "rules": [{"id": "second-arm", "before": "bulwark", "module": "tower-crane", "on": "ground"}]}}}}}}}
```

- A paint is a name from the paints list, any catalogue material by name or number, or a pair with one of its finishes:
  `"concrete"`, `"boiler-scale"`, `256`, `["boiler-scale", 81]`.
- A variant can `extends` any variant of any kind, then `tune` rules by id, `drop` some and add more. `replace` starts empty.
- `when` limits a variant or a rule: `era`, `rock`, `depth`, `skyline`, `cladding`, `mixing`, `wear`, `water`, `relief`, `length`;
  for a variant also `bedrock` and `fall`, for a rule also `extent` of the socket.
- `families` and `districts` accept the new names. Choose **Salt coast** in Examples or use `--places=salt-coast` for a recipe that adds its own family.

## What can a rule say?

| Entry | Meaning | Standard |
|---|---|---|
| `id`, `module`, `on` | Its name, what to build, the socket role | required (`id`: the module's name) |
| `of`, `without` | Only sockets that carry, or do not carry, one of these rule ids, module names or tags | any |
| `take` | `one`, `each`, `fill`, `pack` (one after another), `all` | `one` |
| `count`, `chance`, `dense` | How many; how likely; how full a `pack` is | 1, 1, 1 |
| `width`, `share`, `gap`, `inset` | Cells, share of the socket, cells between, cells kept free at the ends | the module's own |
| `align`, `order` | Where on a socket; which socket first (`first`, `last`, `widest`, `highest`, `lowest`) | `any` |
| `style` | `same`, `mixed`, `later`, or a style by name | `same` |
| `set` | The module's settings: a number, `[from, to]`, a name, or a list of names | each module's |
| `to`, `to_of` | The far end, for `skipway`, `gangway` and `line` | |
| `needs`, `gives` | Services, run at the end round openings, joined into trunks, slung over gaps | none |
| `before` | When adding to a variant: the rule to go in front of | last |

## Can I use my own drawn or harvested parts?

Yes. `"modules": {"shrine": {"stamp": <document>}}` takes a `cybersand-native-module-v1` or `-v2` document as harvested in
Batch Lab. Its attachments become sockets: facing up is `deck`, down `under`, sideways `face`, and its compatibility tags
and role become tags. It is mirrored only if it allows `mirror_x`. The module library stays the authority on the
document; placement here does not check v2 contact capacity. A stamp carries material IDs, no looks.

## How does it work together with GEN's other modules?

Both ways, and neither replaces the other. GEN's grammar, brushes, paths, modifiers and modules still compose over a place.

- **In a place:** the module `gen` builds any registered GEN module in a box of its own: `{"module": "gen", "on": "ground",
  "set": {"name": "lattice_tower", "height": 150}}`. Up to three numeric settings go through `n1`/`p1` to `n3`/`p3`. If the box is
  too small for it, it is left out; an unknown name or a setting it never takes is refused.
- **In any other recipe:** every module that stands on ground is registered as `place_<name>`, for example `place_hold`,
  `place_cage`, `place_tower_crane`, with numeric settings and `period` 0–2. It keeps materials, not looks. At most 1,024 × 640.

## Which parts carry, and which only cover?

What carries is on Play: piers, columns, girders, brackets, hangers, legs. Cladding and fillings are on Play too but have no
load on them. Steel on the rear layer is scenery, drawn thinner and in iron. `get_places_parts()` lists every part with
`bearing` points, where a cut takes the load path away, and `cover` points, where it only opens the building.

Breakable sends weight down the shortest way through touching cells. A filling that touched the arch over it would carry the
arch, so fillings stop two cells short of it and sheeting hangs from its beam. The native test `loads` checks both on the
drawn cells, and that solid parts have a way to the ground.

In Breakable on 27 December 2026 (TITAN RTX, Vulkan, 58 to 61 fps), share of the picture above the cut that changed:

| Map | Untouched | Hole in cladding | Support cut |
|---|---|---|---|
| `breaking-yard` | 0.0% | 0.0% | three columns 45.9%; one crane leg 34.5% |
| `falling-water` | 0.0% | 0.0% | one pier 18.6% |

## How do I add a module in C++?

One entry in `bare_catalogue()` (`generation_places_catalogue.inc`) and one planner in `generation_places_modules.inc`. A
planner decides everything, offers its sockets, and returns how to draw it. Drawing must follow only from what was
decided: the tests rebuild every module on every landform from narrow slices.

## What are the limits?

Document 1 MiB (a Workbench recipe: 64 KiB); 64 kinds, 16 variants, 64 rules each; 160 modules; 12 services; 700 parts a
district; modules nest six deep. A rear layer holds 32,768 rectangles; a dense document can exceed that, and the
Workbench then refuses the map.
