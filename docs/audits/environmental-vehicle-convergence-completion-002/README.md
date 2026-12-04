# Environmental vehicle preflight completion 002

Draft/HOLD; no owner acceptance or production default changes.

## Initial actual-engine failure retained

Source 97d1aa5e075f0433464bf4a108689bf82cbb1577; tree 8ba53375f60fefc3b826c6dce87110087741e18f.
Run https://github.com/techrote/cybersand/actions/runs/47365581113.
Windows artifact 15855834142 independently downloaded and both original terminal logs inspected:
- Original #891 fixture: 922 checks, three failures; import exit 0, fixture exit 1.
- Additive native occupancy fixture: 1447 checks, four failures; import exit 0, fixture exit 1.
- Both completed 1/2/4 segments wet and 4 segments dry, exactly six native ticks per completed case.
- The 16-segment case failed before the first mechanical step; model translation reason flight_model.
- FlightModel._validate_step admits ordinary 1/600..1/20 s, while the selected 16-segment native interval requires 1/960 s. No native occupancy or backend defect is implicated by this failure.
- New occupancy fixture completed 66 native occupancy commits across those four cases, with 3 immutable native proxies, actual terrain support removal and stale serial refusal. All native contact row counts were zero; no reciprocal native reaction or conservative material exchange proven.
- Optimized ObjectShard native campaign job 145154359147 passed (exit 0, 38.880 s). This is native predecessor control, not proof of mixed environmental exchange.

## Correction

Add opt-in FlightModel.advance_mechanical_segment for exactly 1/60 divided by 1..16,
with 1e-12 seconds tolerance for floating point final-segment remainder. Ordinary
FlightModel.advance admission remains unchanged. Both use identical original
force/actuator code with actual duration; no altered gravity, atmosphere or force
law. Original #891 source remains historical; corrected successor fixture
retains all original checks and segments and the occupancy witness adds negative
duration/count controls. New evidence must be recorded under the corrected source.
