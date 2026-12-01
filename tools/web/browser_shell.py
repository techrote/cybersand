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
UX_ASSETS = {name: name for name in (
    "ux_lab.mjs", "ux_lab.css", "ux_display_input.mjs", "ux_display_input.css",
    "ux_files.mjs", "ux_files.css", "ux_offline_share.mjs",
)}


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
    asset_bytes = {name: (SHELL_ROOT / name).read_bytes() for name in ASSETS | UX_ASSETS}
    sources = {name: hashlib.sha256(data).hexdigest() for name, data in asset_bytes.items()}
    sources["browser_shell.py"] = hashlib.sha256((SHELL_ROOT / "browser_shell.py").read_bytes()).hexdigest()
    for source, target in (ASSETS | UX_ASSETS).items():
        (output_dir / target).write_bytes(asset_bytes[source])
    urls = {key: "./" + filename + "?v=" + sources[filename] for key, filename in (
        ("display", "ux_display_input.mjs"), ("files", "ux_files.mjs"),
        ("share", "ux_offline_share.mjs"))}
    styles = ["./" + name + "?v=" + sources[name] for name in UX_ASSETS if name.endswith(".css")]
    # A fixed presentation buffer is an explicit LAB startup option. It must be
    # selected before engine construction; adaptive policy and CSS scaling must
    # never compete for the backing dimensions. Normal launches are untouched.
    lab_bootstrap = (
        "if (new URLSearchParams(location.search).get('web_ux') === '1') {\n"
        "  const canvas = document.querySelector('canvas');\n"
        "  GODOT_CONFIG.canvasResizePolicy = 0;\n"
        "  canvas.width = 1280; canvas.height = 800;\n"
        "  window.CyberSandUXDisplayBootstrap = Object.freeze({schema:'cybersand-web-ux-display-bootstrap-v1',width:1280,height:800});\n"
        "  let refusal = '';\n"
        "  try { if (navigator.serviceWorker?.controller) refusal = 'An existing offline cache controls this page. Open the complete verified evaluator at a fresh address. Keep backups before changing browser site data.'; }\n"
        "  catch { refusal = 'The browser could not check offline cache ownership. Open the complete verified evaluator using its local launcher.'; }\n"
        "  window.CyberSandUXBootstrap = Object.freeze({enabled:true,refusal});\n"
        f"  window.CyberSandUXAssetURLs = Object.freeze({json.dumps(urls, separators=(',', ':'))});\n"
        f"  for (const href of {json.dumps(styles, separators=(',', ':'))}) {{\n"
        "    const link = document.createElement('link'); link.rel = 'stylesheet'; link.href = href; document.head.appendChild(link);\n"
        "  }\n"
        "}\n"
    )
    # The official shell catches the startGame Promise and displays its error.
    # Refuse before WASM/PCK load under an observed existing cache controller.
    # This neither unregisters a worker nor deletes any profile/site storage.
    lab_gate = (
        "\nif (window.CyberSandUXBootstrap?.refusal) {\n"
        "  engine.startGame = () => Promise.reject(new Error(window.CyberSandUXBootstrap.refusal));\n"
        "}\n"
    )
    html = html.replace(ENGINE_MARKER, bootstrap + lab_bootstrap + ENGINE_MARKER + lab_gate)
    html = html.replace("</head>", '<link rel="stylesheet" href="cybersand-browser.css?v=' + sources["browser_shell.css"] + '">\n</head>')
    html = html.replace("</body>", '<script type="module" src="cybersand-browser.js?v=' + sources["browser_shell.mjs"] + '"></script>\n'
                        '<script type="module">if (window.CyberSandUXBootstrap?.enabled) import("./ux_lab.mjs?v=' + sources["ux_lab.mjs"] + '");</script>\n</body>')
    path.write_text(html, encoding="utf-8")
    return {"schema": "cybersand-web-browser-shell-v1", "inputs": {key: value for key, value in sources.items() if key not in UX_ASSETS},
            "assets": list(ASSETS.values()), "canvas_resize_policy": "Godot adaptive (unchanged)",
            "service_worker": False,
            "ux_lab": {"schema": "cybersand-web-ux-assets-v1", "enabled_by": "web_ux=1",
                       "reference_size": [1280, 800], "service_worker": False,
                       "inputs": {name: sources[name] for name in UX_ASSETS},
                       "assets": list(UX_ASSETS.values())}}
