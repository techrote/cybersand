"""Build the committed Logic Foundry III portable Windows Vulkan evaluator.

python tools/windows/logic_foundry3_package.py DESTINATION GODOT_DIRECTORY
Use the official Windows x64 Godot 4.7 stable editor and a Vulkan desktop.
"""
from logic_foundry2_package import Edition, Preset, V2, build as build_edition, main

V3 = Edition(
    key="foundry3",
    numeral="III",
    maps={"foundry3": "The Logic Foundry V2.56", **V2.maps},
    helpers=("tools/windows/logic_foundry3_package.py", *V2.helpers),
    timeout=2400,
    capture_args=("--presentation",),
    presets=(
        Preset("Alternate", ((266,425,0), (266,465,1), (266,1081,0)),
               "Add 2, send Oil to the press and branch to instruction 2."),
        Preset("Countdown", (
            (266,425,0), (266,465,1), (266,585,1), (266,625,1), (266,1001,0),
            (344,325,0), (344,425,1), (344,465,0), (344,505,0), (344,625,0),
            (344,865,1), (344,1041,1), (344,1081,1)),
            "Load 2 into R0 and subtract 1 until zero selects Brine and the halt address.", ("loop",)),
    ),
)


def build(out, editor_dir):
    build_edition(out, editor_dir, V3)


if __name__ == "__main__":
    main(V3, __doc__)
