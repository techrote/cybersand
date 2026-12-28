"""Private intake registration for retained qualification contexts.

Keep Architecture/Batch producer groups and selected feature protocols intact
when their existing fixtures are discovered by the shared platform runners.
"""

from pathlib import Path
import mainline_feature_context
import water_dynamics_context
import creative_gallery_context


COMPONENTS = (
    ("stages", (
        "test_architecture_stage_native", "test_architecture_stage_reopen",
        "test_architecture_module_compositions", "test_architecture_stage_render",
    ), {
        "ARCHITECTURE_EVIDENCE_DIR": "architecture/stages",
        "ARCHITECTURE_MODULE_COMPOSITIONS_DIR": "architecture/stages",
    }),
    ("catalogue", (
        "test_native_module_catalogue_native", "test_native_module_catalogue_render",
        "test_architecture_collaborative_ui",
    ), {
        "NATIVE_CATALOGUE_EVIDENCE_DIR": "architecture/collaborative/catalogue",
        "NATIVE_CATALOGUE_RENDER_DIR": "architecture/collaborative/catalogue/rendered",
        "ARCHITECTURE_MODULE_CATALOGUE_DIR": "architecture/collaborative/catalogue",
        "ARCHITECTURE_COLLABORATIVE_UI_DIR": "architecture/collaborative/ui",
    }),
    ("flagships-and-gameplay", (
        "test_architecture_flagships_native", "test_architecture_flagships_render",
        "test_architecture_gameplay", "test_architecture_gameplay_reopen",
    ), {
        "ARCHITECTURE_FLAGSHIP_DIR": "architecture/collaborative/flagships",
        "ARCHITECTURE_GAMEPLAY_MANIFEST": "architecture/collaborative/flagships/flagships-native.json",
        "ARCHITECTURE_GAMEPLAY_EVIDENCE_DIR": "architecture/collaborative/gameplay",
    }),
    ("hierarchy", (
        "test_architecture_hierarchy_native", "test_architecture_hierarchy_reopen",
        "test_architecture_hierarchy_render",
    ), {
        "ARCHITECTURE_HIERARCHY_DIR": "architecture/collaborative/hierarchy",
    }),
    ("comparison", ("test_architecture_comparison",), {
        "ARCHITECTURE_COMPARISON_DIR": "architecture/comparison",
    }),
    ("composition-comparison", ("test_architecture_composition_comparison",), {
        "M67_COMPARISON_EVIDENCE_DIR": "architecture/collaborative/comparison",
    }),
    ("detail", ("test_native_detail_jobs_native",), {
        "NATIVE_DETAIL_EVIDENCE_DIR": "architecture/collaborative/detail",
    }),
    ("batch-provider-workbench", ("test_batch_lab_provider", "test_batch_lab_workbench"), {}),
    ("workbench-preferences", (
        "test_workbench_maintenance_preferences_restart",
        "test_workbench_maintenance_preferences_restart_reopen",
    ), {"WB_RESTART_ROOT": "workbench/preferences"}),
    ("workbench-canvas", (
        "test_workbench_canvas", "test_workbench_canvas_reopen",
    ), {"WB_RESTART_ROOT": "workbench/canvas"}),
    ("batch-ui", ("test_batch_lab_ui",), {
        "BATCH_LAB_EVIDENCE_DIR": "batch/ui",
    }),
)

# The dedicated Batch driver shares a profile across provider -> mounted editor,
# while retaining the original processes' separate evidence directories.
_BATCH_PROCESS_EVIDENCE = {
    "test_batch_lab_provider": "batch/provider-protocol",
    "test_batch_lab_workbench": "batch/workbench",
}

DEPENDENCIES = {
    "test_architecture_stage_reopen": ("test_architecture_stage_native",),
    "test_architecture_stage_render": ("test_architecture_stage_native", "test_architecture_module_compositions"),
    "test_native_module_catalogue_render": ("test_native_module_catalogue_native",),
    "test_architecture_collaborative_ui": ("test_native_module_catalogue_native",),
    "test_architecture_flagships_render": ("test_architecture_flagships_native",),
    "test_architecture_gameplay": ("test_architecture_flagships_native",),
    "test_architecture_gameplay_reopen": ("test_architecture_gameplay",),
    "test_architecture_hierarchy_reopen": ("test_architecture_hierarchy_native",),
    "test_architecture_hierarchy_render": ("test_architecture_hierarchy_native",),
    "test_batch_lab_workbench": ("test_batch_lab_provider",),
    "test_workbench_maintenance_preferences_restart_reopen": ("test_workbench_maintenance_preferences_restart",),
    "test_workbench_canvas_reopen": ("test_workbench_canvas",),
}

WORKBENCH_WATER_GRAPHICAL_CASES = frozenset({
    "test_workbench_water_composition_native", "test_workbench_retained_water_hold_native",
    "test_workbench_continuous_actor_pick",
})

# The stock full-image fixtures read real textures. Each requires a registered
# publisher depth, including the three-slot recovery challenge.
FULL_IMAGE_HISTORY_SLOTS = {
    "test_full_image_ring_main_recovery": 3,
    "test_full_image_ring_publication": 3,
    "test_material_deadline_main_history": 2,
    "test_material_steps_main_history": 2,
}
PUBPRES_STOCK_GRAPHICAL_CASES = WORKBENCH_WATER_GRAPHICAL_CASES | frozenset(FULL_IMAGE_HISTORY_SLOTS) | {
    "test_workbench_presentation_submission", "test_material_staging_reachability",
}
# The material-domain differential uses actual ANGLE and the original lossless
# HDR readback. It is an applicable Windows pixel gate as well as a Linux gate;
# the general historical exclusion of unregistered rendered cases cannot omit it.
PALETTE_GRAPHICAL_CASES = frozenset({"test_palette_material_domain_render",
                                  "test_palette_static_region_cache_render",
                                  "test_palette_static_region_cache_domain_render",
                                  "test_palette_static_region_prefix_render"}) | frozenset(
    f"test_palette_material_domain_masks_batch{batch}_render" for batch in range(1, 6))
GRAPHICAL_CASES = (PUBPRES_STOCK_GRAPHICAL_CASES | PALETTE_GRAPHICAL_CASES
                   | mainline_feature_context.GRAPHICAL_CASES | water_dynamics_context.GRAPHICAL_CASES
                   | creative_gallery_context.GRAPHICAL_CASES) | frozenset({
    # The coated wide-ID stock check reads the live material and finish textures.
    "test_workbench_stock", "test_wave_hybrid_canvas",
    "test_architecture_stage_render", "test_native_module_catalogue_render",
    "test_architecture_flagships_render", "test_architecture_gameplay",
    "test_architecture_gameplay_reopen", "test_architecture_collaborative_ui",
    "test_architecture_hierarchy_render",
    "test_batch_lab_ui",
    "test_workbench_maintenance_preferences_restart", "test_workbench_maintenance_preferences_restart_reopen",
    "test_workbench_canvas", "test_workbench_canvas_reopen", "test_workbench_persistent_reflow",
    # This existing ordinary application experiment explicitly requires real
    # rendered frames. Headless dispatch cannot qualify its original contract.
    "test_megaflora_performance_app",
    # PLAY-UI005 contains five display-only popup/layout predicates. Keeping it
    # headless silently omits those original obligations on both platforms.
    "test_play_ui005_session_selection",
    "test_cumulative_vehicle_navigation",
    # Original owner-observer lifecycle fixtures exercise displayed Menu/F2.
    "test_art_owner_evaluator_sessions", "test_art_owner_evaluator_transition_close",
    "test_pixelboats_large_world_display", "test_pixelboats_large_world_display_compact",
    # This additive opt-in material control reads real pixels and must retain
    # Windows ANGLE execution as well as the automatic Linux render routing.
    "test_material_primitive_render",
    # The panorama is Windows only and its pace meter needs the drawn blit publisher.
    "test_workbench_paced_kettle", "test_workbench_paced_meridian",
})


def windows_applicable(case) -> bool:
    """Retain original scope plus explicitly registered graphical controls."""
    return not case.requires_display or case.name in GRAPHICAL_CASES


def scheduling_units(cases):
    """Keep registered components whole and in their declared process order."""
    by_name = {case.name: case for case in cases}
    registered = {}
    for _component, names, _paths in COMPONENTS:
        present = set(names) & by_name.keys()
        if present and present != set(names):
            raise RuntimeError("Incomplete Architecture context component; missing=" + str(sorted(set(names) - present)))
        for name in names:
            registered[name] = names
    registered.update(mainline_feature_context.group_members(cases))
    registered.update(water_dynamics_context.group_members(cases))
    registered.update(creative_gallery_context.group_members(cases))
    units = []
    seen = set()
    for case in cases:
        if case.name in seen:
            continue
        names = registered.get(case.name, (case.name,))
        units.append([by_name[name] for name in names])
        seen.update(names)
    return units


def registered_names(cases) -> set[str]:
    """Cases that share files, a profile or a process order with another case."""
    return {name for _component, names, _paths in COMPONENTS for name in names}.union(*(
        {case.name for case in cases if adapter.registered(case.name)}
        for adapter in (mainline_feature_context, water_dynamics_context, creative_gallery_context)))


def prepare_contexts(cases, output: Path) -> dict[str, dict[str, str]]:
    """Create fresh directories only; producers must create every input file."""
    scheduling_units(cases)  # Refuse a missing producer before creating context.
    selected = {case.name for case in cases}
    active = [(component, names, paths) for component, names, paths in COMPONENTS if selected.intersection(names)]
    contexts = mainline_feature_context.prepare_contexts(cases, output)
    contexts.update(water_dynamics_context.prepare_contexts(cases, output))
    contexts.update(creative_gallery_context.prepare_contexts(cases, output))
    if not active:
        return contexts
    root = output.resolve() / "architecture-context"
    # A reused shard directory must never let a failed producer consume an old
    # successful run's manifests or authored starts.
    root.mkdir(exist_ok=False)
    for component, names, paths in active:
        profile = root / "userdata" / component
        overrides = {name: str(root / relative) for name, relative in paths.items()}
        overrides.update({"APPDATA": str(profile / "appdata"),
                          "LOCALAPPDATA": str(profile / "localappdata"),
                          "XDG_DATA_HOME": str(profile / "xdg-data"),
                          "XDG_CONFIG_HOME": str(profile / "xdg-config"),
                          "XDG_CACHE_HOME": str(profile / "xdg-cache")})
        if component in {"workbench-preferences", "workbench-canvas"}:
            # Match the dedicated Workbench qualification's exact profile layout.
            overrides.update(APPDATA=str(profile / "roaming"),
                             LOCALAPPDATA=str(profile / "local"), XDG_DATA_HOME=str(profile / "data"))
        for name, value in overrides.items():
            path = Path(value)
            (path.parent if name == "ARCHITECTURE_GAMEPLAY_MANIFEST" else path).mkdir(parents=True, exist_ok=True)
        for name in names:
            if name not in selected:
                continue
            contexts[name] = dict(overrides)
            if name in _BATCH_PROCESS_EVIDENCE:
                directory = root / _BATCH_PROCESS_EVIDENCE[name]
                directory.mkdir(parents=True, exist_ok=True)
                contexts[name]["BATCH_LAB_EVIDENCE_DIR"] = str(directory)
    return contexts


def failed_dependencies(name: str, results: list[dict]) -> list[str]:
    statuses = {row["name"]: row.get("status") for row in results if row.get("role") == "case"}
    return ([producer for producer in DEPENDENCIES.get(name, ()) if statuses.get(producer) != "passed"]
            + mainline_feature_context.failed_dependencies(name, results)
            + water_dynamics_context.failed_dependencies(name, results)
            + creative_gallery_context.failed_dependencies(name, results))
