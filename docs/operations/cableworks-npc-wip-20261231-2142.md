# Cableworks NPC WIP — 2026-12-31 21:42 UTC

Parent draft #1092: `3143253005a2729e95eb3510b5c49de89607b146`.
Exact stock policy blob `da4a082afd1389715606af9ba062fd32930f8acc`.
Candidate blob `700d25caf051ae80158905a3e98b036ec7ff5d39`.
Prior signed Pure Rope progress remains unchanged. No motor, rig, session,
map, player controls, native DLL, fixture map or ordinary input changes.

## Real Sidejet retreat support loss

A Sidejet that yields to a fallen shelf normally retreats onto a static
deck and waits for observed clearance. The existing conservative wait also
remained active indefinitely when **the retreat deck itself was removed**
and the actor physically fell away. This is distinct from clearing the
obstruction in the delayed-shelf fixture.

Keep the existing hold whenever missing/invalid shelf observations alone
are not proof of clearance. Only abandon that stale waiting stage when
the actual rig is unsupported and descending faster than 8 cells/s, while
the shelf observation is absent or retreat support is invalid. Issue a
normal released primary edge and clear the obsolete stage, with no jet,
force, pose write, new target, guessed clearance or new sensor. The next
decision uses the existing live catch planner. This reacts to a lost
refuge, not to a missing observation while standing safely.

## Independent native witness

DevRig, isolated headless Godot 4.7 stable official, actual Rapier2D 0.35.2.
Copied prior isolated source archive, reinstated exact latest stock policy.
Independently matched exact remote parent policy, physical_actor_rig,
physical_actor_session, cableworks_yard, and all three immediate inherited
test sources (shelf/deck/play). Not a fresh complete source rebuild.
Native DLL SHA256 `4986bf6b1e39ce3829abd5a332409b93e9ead01b908b827555cda9bce8dc6496`.
Rapier64 SHA256 `8643a3178a1eb6ff66e298f4792d6b0db0811e0a7b5f6c4c277fc578b1bffd22`.

The three arms retain the same initial actual hook, finite Sidejet pulse,
ordinary 302-cell shelf sever at turn 60, yield at 64, and 76 supported
wait samples between turns 101–179. The two cut arms then make the same
ordinary Workbench Breakable edit at turn 180, removing 233 actual
material cells of retreat-deck stock, with identical pre-cut actor
position (125.3854,220.5588). The no-cut arm keeps the deck.

| Native arm | Checks | Stale wait after edit | Abandon | New actual hook | Maximum Y after edit | Final |
|---|---:|---:|---:|---:|---:|---|
| Exact stock, cut | 8/10 (expected failure) | 240 | none | none | 275.586 | (130.1361,275.5561) |
| Candidate, cut | 10/10 | 6 | t187 | t190 | 222.257 | (104.3076,192.7885) |
| Candidate, intact | 8/8 | 0 | none | none | 220.539 | (128.2473,220.1498) |

The exact stock failure names are retained: "unsupported descending actor
abandons obsolete retreat" and "ordinary live catch after abandoned
retreat". Stock fell about 55 cells to the lower deck and continued
waiting through t420. Candidate used a real ordinary rope catch at t190;
at t192 native observer reported attached with horizontal velocity
-56.64 cells/s, and by t216 it was at (109.7202,219.4825), still attached.
The actor subsequently climbed using the standard pump and reel. Original
actor RID and goal persisted, finite native motion survived and ordinary
manual retake passed in all three arms. The intact arm never abandoned,
fell or recaught and remained on its measured deck.

The candidate did not finish the original goal by t420; this is a genuine
local movement/recovery witness, not a completed route, superiority claim
or full NPC solution. The original obstacle remains. No CUA or graphical
claim: owner was using DevRig, so this used isolated headless CPU only.

## Reproduction

From the existing supported native project:

```sh
godot --headless --path godot -s res://tests/test_cableworks_npc_sidejet_retreat_support.gd -- --map=cableworks --cable-desk --desk --pilot-by-instance --ride=cw_sidejet
godot --headless --path godot -s res://tests/test_cableworks_npc_sidejet_retreat_support.gd -- --map=cableworks --cable-desk --desk --pilot-by-instance --ride=cw_sidejet --intact-retreat
```

Matched stock uses the parent policy blob with the identical test file.

| Raw local log | SHA256 |
|---|---|
| Stock cut | f489caf51a6a350a64d5bed2f8878f0d1e772c65f2c4191b538710b6441e6a58 |
| Candidate cut | 64bb255db509715ba9bc0517864c081f63831889f531a8c810833652ff643c5e |
| Candidate intact | ab20f7a01ad6f1bc333639b85cad8f96b928d77106aa92d40a06dbcd19ce715d |
