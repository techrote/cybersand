"""Exact cumulative Workbench audition-frame extension (not a runtime claim)."""

# Retain the original40-frame contract (seven base frames plus these33) for
# explicitly historical evidence and adversarial fixtures. Current execution
# includes the eight authored Living Landscapes in the ordinary catalogue.
HISTORICAL_AUDITION_SCENES = (
    "material-industrial-bench", "material-programmable-garden",
    "material-living-terrarium", "material-mixed-playground",
    "mr002-capillary-orchard", "mr002-crystal-garden", "mr002-foam-foundry",
    "mr002-boundary-atelier", "mr002-nutrient-conservatory", "mr002-remembering-arbor",
    "megaflora-young-woodland", "megaflora-forest-succession",
    "megaflora-scrubland", "megaflora-reed-marsh", "megaflora-mangrove-bank",
    "megaflora-kelp-forest", "megaflora-fungal-cavern", "megaflora-alien-garden",
    "megaflora-burned-landscape", "megaflora-recovering-landscape",
    "megaflora002-redwood-forest", "megaflora002-tree-sanctuary",
    "megaflora002-temperate-woodland", "megaflora002-tropical-megaforest",
    "megaflora002-prehistoric-understory", "megaflora002-overgrown-cloister",
    "megaflora002-wetland-mosaic", "megaflora002-shoreline-kelp",
    "megaflora002-fungal-undercity", "megaflora002-alien-biosphere",
    "megaflora002-lantern-grotto", "megaflora002-megatransect",
    "megaflora002-recovery-nursery",
)

LIVING_LANDSCAPE_SCENES = (
    "megaflora006-wetland-succession", "megaflora006-alpine-conifers",
    "megaflora006-fungal-underworld", "megaflora006-mangrove-delta",
    "megaflora006-redwood-valley", "megaflora006-riparian-woodland",
    "megaflora006-redwood-ravine", "megaflora006-epiphyte-canyon",
)

# Exact current population: all40 original frames plus all8 Living frames.
# Validators still refuse missing, duplicate, extra or changed frame bytes.
AUDITION_SCENES = HISTORICAL_AUDITION_SCENES + LIVING_LANDSCAPE_SCENES
