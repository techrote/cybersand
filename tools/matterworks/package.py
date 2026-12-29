"""package.py DESTINATION GODOT_FOLDER [--zip]   the Matterworks evaluator, staged from the committed HEAD by tools/salt_choir/package.py"""
import importlib.util, sys
from pathlib import Path
SHARED = Path(__file__).resolve().parents[1]/'salt_choir'; sys.path.insert(0, str(SHARED))
spec = importlib.util.spec_from_file_location('shared_package', SHARED/'package.py'); shared = importlib.util.module_from_spec(spec); spec.loader.exec_module(shared)
shared.STARTS, shared.TITLES = {'matterworks': 'Matterworks'}, {'1 Matterworks': 'matterworks', '2 Workbench': None}
shared.GUIDE, shared.NAME, shared.EXTRA = 'docs/operations/matterworks.md', 'Matterworks', ('tools/matterworks',)
if __name__ == '__main__': shared.main()
