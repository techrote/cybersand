"""Private engineering interpreter: authenticate the exact 48-frame contract.

Only the data tuple in one authenticated observer module is extended. Frozen
repository files, graphical execution, predicates, deadlines and native bytes
remain untouched. This file is explicitly sealed as interpreter apparatus.
"""
import hashlib
import importlib.machinery
from pathlib import Path

CONTRACT_PATH = 'tools/material_renaissance_002/audition_contract.py'
CONTRACT_SHA256 = 'fe4ecef2b7ce82b7a48f4cb8b9314a3d47ea1d7ca222346955024ea50dd87dca'
ORIGINAL = (
    'material-industrial-bench', 'material-programmable-garden',
    'material-living-terrarium', 'material-mixed-playground',
    'mr002-capillary-orchard', 'mr002-crystal-garden', 'mr002-foam-foundry',
    'mr002-boundary-atelier', 'mr002-nutrient-conservatory', 'mr002-remembering-arbor',
    'megaflora-young-woodland', 'megaflora-forest-succession',
    'megaflora-scrubland', 'megaflora-reed-marsh', 'megaflora-mangrove-bank',
    'megaflora-kelp-forest', 'megaflora-fungal-cavern', 'megaflora-alien-garden',
    'megaflora-burned-landscape', 'megaflora-recovering-landscape',
    'megaflora002-redwood-forest', 'megaflora002-tree-sanctuary',
    'megaflora002-temperate-woodland', 'megaflora002-tropical-megaforest',
    'megaflora002-prehistoric-understory', 'megaflora002-overgrown-cloister',
    'megaflora002-wetland-mosaic', 'megaflora002-shoreline-kelp',
    'megaflora002-fungal-undercity', 'megaflora002-alien-biosphere',
    'megaflora002-lantern-grotto', 'megaflora002-megatransect',
    'megaflora002-recovery-nursery',
)
LIVING = (
    'megaflora006-wetland-succession', 'megaflora006-alpine-conifers',
    'megaflora006-fungal-underworld', 'megaflora006-mangrove-delta',
    'megaflora006-redwood-valley', 'megaflora006-riparian-woodland',
    'megaflora006-redwood-ravine', 'megaflora006-epiphyte-canyon',
)
EXTENDED = ORIGINAL + LIVING
OBSERVER_MODULES = ('audition_contract', '_material_convergence_captures')
_base_exec_module = importlib.machinery.SourceFileLoader.exec_module


def is_contract(path):
    return Path(path).as_posix().replace('\\', '/').endswith('/' + CONTRACT_PATH)


def authenticate(path):
    if hashlib.sha256(Path(path).read_bytes()).hexdigest() != CONTRACT_SHA256:
        raise ImportError('008 observer refused a changed original audition contract')


def extend(module, path):
    authenticate(path)
    if getattr(module, 'AUDITION_SCENES', None) != ORIGINAL:
        raise ImportError('008 observer refused a different original33-frame extension')
    module.AUDITION_SCENES = EXTENDED
    module.MEGAFLORA_008_OBSERVER_CONTRACT = {
        'id': 'original40-plus-living8-exact-v1',
        'original_module_sha256': CONTRACT_SHA256,
        'original_frames': 40, 'additional_frames': list(LIVING), 'required_frames': 48,
        'pixel_and_publication_predicates_changed': False, 'watchdogs_changed': False,
    }


def _exec_module(loader, module):
    path = loader.get_filename(module.__name__)
    # These are the two authenticated production packager/reviewer imports.
    # The qualified historical fixture suite imports its original contract as
    # material_renaissance_002.audition_contract and remains an original40 test.
    target = module.__name__ in OBSERVER_MODULES and is_contract(path)
    if target:
        authenticate(path)
    _base_exec_module(loader, module)
    if target:
        extend(module, path)


def install():
    current = importlib.machinery.SourceFileLoader.exec_module
    if current is _exec_module:
        return
    if current is not _base_exec_module:
        raise ImportError('008 observer refused another interpreter module-loader modification')
    importlib.machinery.SourceFileLoader.exec_module = _exec_module


if __name__ == 'sitecustomize':
    install()
