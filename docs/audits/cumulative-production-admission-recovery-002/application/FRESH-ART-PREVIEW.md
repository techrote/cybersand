# Fresh standalone Art preview qualification

4 December 2026. **Draft/HOLD.** The complete original standalone World Art
preview fixture passed on Linux and Windows in
[run 47368876094](https://github.com/techrote/cybersand/actions/runs/47368876094).
This establishes the preview and export coverage below. It does not close the
separate collaborative Workbench qualification, admit native playability of
synthetic art, or establish physical owner acceptance.

## Exact source and retained population

The run used source `c6fb494a5a67a055866bac5604774aaf503e8267`, tree
`fc0c201eec0c8d7182eb47e692efbfe03e42840f`. Independent Git-object comparison found
that the preview scene, renderer, adapter, original smoke fixture, adapter
fixture, launcher, palette selector and three production shader files were
unchanged from preserved predecessor
`8e1b46056fdbf30cfc9b2b74c1791f80ab24ecc8`.

All fifteen source packs remain present, with eight reusable features each.
Independent source enumeration confirms the 120-feature population. The original
fixture navigated all 120 features on each platform. The source records and
complete artifact readback are in
[fresh-art-preview-readback.json](fresh-art-preview-readback.json).

| Platform | Actual graphical backend | Complete smoke checks | Adapter assertions | PNGs retained and independently decoded |
| --- | --- | ---: | ---: | ---: |
| Linux | X11, OpenGL, llvmpipe | 374 passed, zero failed | 37 passed | 17 |
| Windows | Windows, OpenGL ANGLE, Microsoft Basic Render Driver | 375 passed, zero failed | 37 passed | 17 |

The extra Windows check is the original case-alias export protection. Each main
smoke count already includes the five passing direct-pack subprocess checks;
those five are not added again. Both jobs completed successfully. The Linux
workflow also retains its original standalone scene launch log.

## Independent evidence checks

Both original GitHub artifact ZIPs were downloaded separately from the workflow
execution. Their exact size and SHA-256 matched the authenticated artifact
metadata. All ZIP member CRCs passed; members had safe relative paths and no
symbolic-link entries.

| Artifact | Bytes | SHA-256 |
| --- | ---: | --- |
| Linux `15859216571` | 3,569,437 | `41415075b0b5a0fc38e90713433c5142c6d18f13da82ff1dd944a8c0e2c8ed2b` |
| Windows `15857408336` | 3,332,983 | `a3ea98e6125ef48171d20c97746ac86253fe68da6dedc7fec5e697835e81bc42` |

The printed terminal smoke JSON exactly matched each retained report. Every
check was true, each report retained the exact run source, and all original
adapter assertions passed. None of the seven retained raw logs contained a
script error, parse error or extension-load error. Their complete hashes remain
in the machine-readable readback.

Each platform retained eight complete export records: seven main-fixture
exports and the direct-pack subprocess export. Every PNG hash matched both its
metadata and completion record; decoded dimensions matched the metadata. All
34 PNGs independently decoded and contained varying RGB pixels. The two original
application-window captures were visually reviewed: both show the full preview
window, collection list, composed Emberglass scene, export controls and source
identity. They are real framebuffer captures from their respective backends.

Export metadata binds the production palette source bytes to
`ca77dae5687f0ba9e8393918b28971ffea751c9a6bcbd3fa3a36ad50495e1d32`.
Linux retained the existing `full_crossfade` selection; Windows retained the
existing `angle_bounded_crossfade` selection. The selector and production shader
sources were not changed by this recovery. These are the inherited selections,
not a new shader experiment.

The independent direct-pack launch deliberately records `unverified external
checkout` in its export metadata. Its copied source bytes and export protection
checks passed. This readback preserves that limited source label instead of
assigning the parent revision to an externally selected pack.

## What remains open

The simultaneous collaborative Art run failed its package-guide self-containment
preflight before either application job executed. That separate event remains
`infrastructure_blocked_before_application`; it is documented in
[ART-GUIDE-PACKAGING-RECOVERY.md](ART-GUIDE-PACKAGING-RECOVERY.md). Its corrected
complete collaborative replay is separate from this successful preview run.

The unattended capture campaign also has its own original population and
artifacts. Its qualification must be read independently. Preview completion
does not substitute for capture, collaborative Workbench behavior, the retained
Water and botanical timeouts, native/mechanical qualification or owner review.
