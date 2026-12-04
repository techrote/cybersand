# 004 Engine Capture forensic correction

Original Chromium Threaded failed artifact: 15869119542 (run 47388283132). Original Firefox Compatibility passing artifact: 15867384852.

Chromium armed: native tick 100, frame 335, active, 6,930,454 us remaining. Paused: tick 124, frame 349, both owner flags true, capture inactive, same start. Host elapsed between snapshots: 8.487 s. Capture completion was 507,500 us late on the first callback after its unchanged deadline (prior callback 170969345 us, deadline 171064000 us, last callback 171571466 us). Firefox paused while active, with 7,481,220 us remaining, and retained its paused native tick through completion.

The old route made a full state/GL/RAF/memory observation and disk report before the pause, then performed repeated control waits, full state transfer and another full snapshot. These are avoidable costs in a wall-deadline-sensitive witness. This commit removes them from the specific critical path, uses an actual observed visible Pause button and ordinary mouse click, returns the actual first observed dual-owner acknowledgement, and records both compact clock/owner witnesses. No hidden input, timer mutation, arbitrary sleep, deadline increase or acceptance of an inactive capture. The original assertion remains and adds generation equality. Original later native-tick freeze, download, clock, identity and retirement checks remain.

Status: causally supported qualification-path correction, not proven root-cause closure until matched actual Chromium and Firefox results. No production clock change. Historical failures retained.
