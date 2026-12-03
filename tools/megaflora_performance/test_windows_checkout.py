"""The retained botanical evidence must be materializable by Windows Git.

The original 38803161 campaign failed before compilation/application startup
because long paths were not enabled until after checkout. These checks inspect
the actual six Windows checkout environments and ask Git to interpret them;
they do not claim target-OS execution or replace that separate hosted gate.
"""
from pathlib import Path
import os
import re
import subprocess
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[2]
WORKFLOW = ROOT / ".github/workflows/megaflora-performance-001.yml"
JOBS = ("windows-app", "windows-legacy-app", "windows-package", "windows", "windows-native", "independent-windows")


def checkout_environment(text, job):
    """Read the deliberately explicit scalar env block in one checkout step."""
    match = re.search(r"(?ms)^  " + re.escape(job) + r":\n(.*?)(?=^  [\w-]+:\n|\Z)", text)
    if match is None:
        raise ValueError("Required Windows job missing: " + job)
    checkout = re.search(r"(?ms)^      - uses: actions/checkout@[^\n]+\n(.*?)(?=^      - |\Z)", match[1])
    if checkout is None:
        raise ValueError("Required checkout missing: " + job)
    environment = re.search(r"(?ms)^        env:\n(.*?)(?=^        \S|\Z)", checkout[1])
    if environment is None:
        raise ValueError("Checkout-scoped Git configuration missing: " + job)
    result = {}
    for line in environment[1].splitlines():
        setting = re.fullmatch(r"          (GIT_CONFIG_(?:COUNT|KEY_\d+|VALUE_\d+)):\s*['\"]?([^'\"]+)['\"]?", line)
        if setting:
            if setting[1] in result:
                raise ValueError("Duplicate checkout setting: " + setting[1])
            result[setting[1]] = setting[2].strip()
    return result


def effective_configuration(environment, directory):
    inherited = {key: value for key, value in os.environ.items()
                 if not key.startswith("GIT_CONFIG_") and key not in
                 {"GIT_DIR", "GIT_WORK_TREE", "GIT_COMMON_DIR", "GIT_CONFIG"}}
    inherited.update(GIT_CONFIG_NOSYSTEM="1", GIT_CONFIG_GLOBAL=os.devnull)
    inherited.update(environment)
    result = subprocess.run(["git", "config", "--null", "--list"], cwd=directory,
                            env=inherited, capture_output=True, check=True)
    return dict(row.split("\n", 1) for row in result.stdout.decode().split("\0") if "\n" in row)


class WindowsCheckout(unittest.TestCase):
    def setUp(self):
        self.workflow = WORKFLOW.read_text(encoding="utf-8")
        temporary = tempfile.TemporaryDirectory(prefix="botanical checkout config ")
        self.addCleanup(temporary.cleanup)
        self.directory = Path(temporary.name)

    def test_every_windows_checkout_enables_long_paths_before_materialization(self):
        for job in JOBS:
            with self.subTest(job=job):
                environment = checkout_environment(self.workflow, job)
                effective = effective_configuration(environment, self.directory)
                self.assertEqual(effective.get("core.longpaths"), "true")
                if job != "windows-native":
                    self.assertEqual(effective.get("core.autocrlf"), "false")
                    self.assertEqual(effective.get("core.eol"), "lf")

    def test_config_count_must_include_the_long_path_pair(self):
        environment = checkout_environment(self.workflow, "windows-app")
        environment["GIT_CONFIG_COUNT"] = str(int(environment["GIT_CONFIG_COUNT"]) - 1)
        self.assertNotIn("core.longpaths", effective_configuration(environment, self.directory))

    def test_after_checkout_only_configuration_cannot_satisfy_the_guard(self):
        original = "  windows-native:\n    steps:\n      - uses: actions/checkout@pinned\n        with:\n          ref: frozen\n      - run: git config --local core.longpaths true\n"
        with self.assertRaisesRegex(ValueError, "Checkout-scoped"):
            checkout_environment(original, "windows-native")

    def test_false_long_path_value_is_not_enabled(self):
        environment = checkout_environment(self.workflow, "windows-native")
        for key in tuple(environment):
            if key.startswith("GIT_CONFIG_KEY_") and environment[key] == "core.longpaths":
                environment[key.replace("KEY", "VALUE")] = "false"
        self.assertEqual(effective_configuration(environment, self.directory).get("core.longpaths"), "false")


if __name__ == "__main__":
    unittest.main()
