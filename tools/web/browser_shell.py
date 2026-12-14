"""Add source-bound browser controls to the pinned official Godot Web shell.

This is presentation and browser transport only. Godot keeps its adaptive
canvas sizing and input coordinates; no runtime or saved-profile identity is
rewritten. Run before deriving the isolated Goblin entry and sealing files.
"""
from __future__ import annotations

import hashlib
import json
from pathlib import Path
import re


SHELL_ROOT = Path(__file__).resolve().parent
ENGINE_MARKER = "const engine = new Engine(GODOT_CONFIG);"
IDENTITY_MARKER = "CyberSandBrowserIdentity"
ASSETS = {"browser_shell.mjs": "cybersand-browser.js",
          "browser_shell.css": "cybersand-browser.css"}


def _digest(value: object, name: str, length: int) -> str:
    if not isinstance(value, str) or re.fullmatch(r"[0-9a-f]{%d}" % length, value) is None:
        raise ValueError(f"Browser shell requires an exact {name}")
    return value


def browser_identity(identity: dict) -> dict:
    if identity.get("profile") not in ("compat", "threaded"):
        raise ValueError("Browser shell requires an explicit compatibility/threaded profile")
    dirty = identity.get("has_local_changes")
    if dirty is not None and not isinstance(dirty, bool):
        raise ValueError("Browser shell requires a boolean or unavailable checkout change status")
    tree = identity.get("source_tree")
    native = identity.get("water_runtime", {})
    return {
        "schema": "cybersand-web-browser-identity-v1",
        "profile": identity["profile"],
        "source_commit": _digest(identity.get("source_commit"), "application commit", 40),
        "source_tree": None if tree is None else _digest(tree, "application tree", 40),
        "source_dirty": dirty,
        "source_identity_kind": str(identity.get("source_identity_kind", "git-checkout")),
        "application_inputs_sha256": _digest(identity.get("application_inputs_sha256"), "application input hash", 64),
        "native_sha256": _digest(native.get("sha256"), "native WASM hash", 64),
        "godot": str(identity.get("godot", "")),
    }


def install_browser_shell(output_dir: Path, identity: dict) -> dict:
    """Install once, refusing an unexpected shell instead of partial injection."""
    path = output_dir / "index.html"
    html = path.read_text(encoding="utf-8")
    if (html.count(ENGINE_MARKER) != 1 or html.count("</head>") != 1
            or html.count("</body>") != 1 or IDENTITY_MARKER in html):
        raise ValueError("Official Web shell changed or browser controls are already installed")
    public = browser_identity(identity)
    # JSON is data even if a future non-hash descriptive field contains '<'.
    encoded = json.dumps(public, sort_keys=True, separators=(",", ":")).replace("<", "\\u003c")
    bootstrap = (
        "// Sealed application/native identity for browser presentation and owner diagnostics.\n"
        "Object.defineProperty(window, 'CyberSandBrowserIdentity', {\n"
        f"  value: Object.freeze({encoded}), writable: false, configurable: false\n"
        "});\n"
    )
    # Read each asset once: even a concurrent local edit cannot make the bytes
    # copied into this export disagree with their input receipt.
    asset_bytes = {name: (SHELL_ROOT / name).read_bytes() for name in ASSETS}
    sources = {name: hashlib.sha256(data).hexdigest() for name, data in asset_bytes.items()}
    sources["browser_shell.py"] = hashlib.sha256((SHELL_ROOT / "browser_shell.py").read_bytes()).hexdigest()
    for source, target in ASSETS.items():
        (output_dir / target).write_bytes(asset_bytes[source])
    startup = (SHELL_ROOT / "browser_startup.js").read_text(encoding="utf-8")
    if "</script" in startup.lower() or "CYBERSAND_STARTUP_BEGIN" in startup or "CYBERSAND_STARTUP_END" in startup:
        raise ValueError("Startup script cannot be embedded safely")
    sources["browser_startup.js"] = hashlib.sha256(startup.encode("utf-8")).hexdigest()
    html = html.replace(ENGINE_MARKER, bootstrap + ENGINE_MARKER + "\n/* CYBERSAND_STARTUP_BEGIN */\n"
                        + startup + "\n/* CYBERSAND_STARTUP_END */\n")
    html = html.replace("</head>", '<link rel="stylesheet" href="cybersand-browser.css?v=' + sources["browser_shell.css"] + '">\n</head>')
    html = html.replace("</body>", '<script type="module" src="cybersand-browser.js?v=' + sources["browser_shell.mjs"] + '"></script>\n</body>')
    path.write_text(html, encoding="utf-8")
    return {"schema": "cybersand-web-browser-shell-v1", "inputs": sources,
            "assets": list(ASSETS.values()), "canvas_resize_policy": "Godot adaptive (unchanged)",
            "service_worker": False}
