"""Immutable differential fixtures inherited from research closure c87b18e870c2."""

CASES = [
    ("mixed2048_bodies5", "game_mixed", 2048, 300, ["--bodies", "5"], {}),
    ("mixed2048_bodies5_moving", "game_mixed", 2048, 300, ["--bodies", "5", "--move-bodies"], {}),
    ("mixed2048_nobodies", "game_mixed", 2048, 300, [], {}),
    ("mixed2048_region_clip", "game_mixed", 2048, 240, ["--bodies", "5", "--region", "300", "200", "1500", "1700"], {}),
    ("mixed1024_drip", "game_mixed", 1024, 300, ["--bodies", "3", "--drip"], {}),
    ("adversary1024_all", "game_adversary", 1024, 400, ["--bodies", "3", "--move-bodies", "--drip"], {}),
    ("adversary2048", "game_adversary", 2048, 300, [], {}),
    ("adversary1024_plainwave", "wave_adversary", 1024, 300, ["--bodies", "2"], {}),
    ("adversary1024_region", "game_adversary", 1024, 300, ["--bodies", "3", "--region", "130", "130", "900", "900"], {}),
    ("adversary1024_sleep1", "game_adversary", 1024, 300, ["--bodies", "3", "--drip"], {"ENGINE_BENCH_SLEEP_AFTER": "1"}),
    ("adversary1024_sleepmax", "game_adversary", 1024, 300, ["--bodies", "3"], {"ENGINE_BENCH_SLEEP_AFTER": "3600"}),
    ("adversary1024_wake0", "game_adversary", 1024, 300, ["--bodies", "3"], {"ENGINE_BENCH_WAKE_PEAK": "0"}),
    ("adversary1024_wakemax", "game_adversary", 1024, 300, ["--bodies", "3", "--drip"], {"ENGINE_BENCH_WAKE_PEAK": "65535"}),
    ("adversary1024_substeps1", "game_adversary", 1024, 300, ["--bodies", "3"], {"ENGINE_BENCH_SUBSTEPS": "1"}),
    ("adversary1024_substeps8", "game_adversary", 1024, 200, ["--bodies", "3", "--move-bodies"], {"ENGINE_BENCH_SUBSTEPS": "8"}),
    ("mixed2048_relocate_mask", "game_mixed", 2048, 260, ["--bodies", "5", "--relocate"], {}),
    ("adversary1024_relocate_moving", "game_adversary", 1024, 300, ["--bodies", "3", "--relocate", "--move-bodies", "--drip"], {}),
    ("wave512_dam", "wave_dam", 512, 400, [], {}),
    ("wave512_dam_bodies", "wave_dam", 512, 400, ["--bodies", "2", "--move-bodies"], {}),
    ("waterwall1024_bodies", "waterwall", 1024, 300, ["--bodies", "3"], {}),
    ("mixed_owner1024", "mixed_owner", 1024, 300, ["--bodies", "2"], {}),
    ("game_dam1024_moving", "game_dam", 1024, 300, ["--bodies", "4", "--move-bodies"], {}),
]
# Wide set: epoch, activity and resident lifecycle changes on ordinary,
# PressureFlow, reactive, deferred-event and large sparse Worlds, with sleep/wake
# cycles, region clipping and >256-tick epoch wraps.
WIDE_CASES = [
    ("island4096_sleepwake", "island", 4096, 800, [], {"ENGINE_BENCH_ISLANDS": "2"}),
    ("island4096_region", "island", 4096, 400, ["--region", "1000", "2000", "3900", "4096"], {"ENGINE_BENCH_ISLANDS": "2"}),
    ("island2048_sleep1", "island", 2048, 400, [], {"ENGINE_BENCH_SLEEP_AFTER": "1"}),
    ("water512", "water_dam", 512, 400, [], {}),
    ("pf512", "pf_dam", 512, 300, [], {}),
    ("pf1024_region", "pf_dam", 1024, 300, ["--region", "100", "100", "900", "1000"], {}),
    ("pf1024_bodies", "pf_dam", 1024, 300, ["--bodies", "3", "--move-bodies", "--drip"], {}),
    ("pf2048", "pf_dam", 2048, 200, [], {}),
    ("pf512_gas0", "pf_dam", 512, 300, [], {"ENGINE_BENCH_PF_GAS": "0"}),
    ("pf_sealed1024_gas1", "pf_sealed", 1024, 200, [], {"ENGINE_BENCH_PF_GAS": "1"}),
    ("pf_sealed1024_gas0", "pf_sealed", 1024, 200, [], {"ENGINE_BENCH_PF_GAS": "0"}),
    ("pf_sealed1024_cached", "pf_sealed", 1024, 200, [], {"ENGINE_BENCH_PF_GAS": "1", "ENGINE_BENCH_PF_VARIANT": "1"}),
    ("pf_sealed1024_dormant", "pf_sealed", 1024, 200, ["--bodies", "2", "--move-bodies"], {"ENGINE_BENCH_PF_GAS": "1", "ENGINE_BENCH_PF_VARIANT": "2"}),
    ("pf_sealed512_gas0_dormant", "pf_sealed", 512, 300, [], {"ENGINE_BENCH_PF_GAS": "0", "ENGINE_BENCH_PF_VARIANT": "2"}),
    ("sand1024", "sand_rain", 1024, 300, [], {}),
    ("react_combustion1024", "react_combustion", 1024, 300, [], {}),
    ("react_layered1024", "react_layered", 1024, 300, [], {}),
    ("react_compound1024", "react_compound", 1024, 300, [], {}),
    ("react_lava_water1024", "react_lava_water", 1024, 300, [], {}),
    ("react_acid1024", "react_acid", 1024, 300, [], {}),
    ("game_react_compound1024", "game_react_compound", 1024, 300, ["--bodies", "3", "--move-bodies"], {}),
    ("blast1024_8", "react_blast", 1024, 300, ["--blasts", "8"], {}),
    ("blast2048_32", "react_blast", 2048, 300, ["--blasts", "32"], {}),
    ("brine512", "brine_inertial", 512, 300, [], {}),
    ("mixed2048_bodies5_wide", "game_mixed", 2048, 300, ["--bodies", "5", "--move-bodies"], {}),
]
WIDE_WORKER_VARIANTS = [("island4096_sleepwake", 1), ("blast2048_32", 12), ("pf512", 1), ("pf_sealed1024_gas1", 1), ("react_compound1024", 3), ("water512", 2)]
WORKER_VARIANTS = [("mixed2048_bodies5", 1), ("mixed2048_bodies5", 3), ("adversary1024_all", 1), ("adversary1024_all", 12)]

# Cover more than two wraps in the integrated eight-channel oracle.
CASES += [("wave512_multiwrap", "wave_dam", 512, 800, [], {})]
WORKER_VARIANTS += [("mixed2048_bodies5", 4), ("adversary1024_all", 4), ("wave512_multiwrap", 1), ("wave512_multiwrap", 4), ("wave512_multiwrap", 12)]
