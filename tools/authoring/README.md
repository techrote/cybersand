# Authoring checks

`preview.py OUT [--plain]` places a kit stamp and two dabs on Overhang and requires the picture shown before the click to equal the
picture after it, and Undo to restore the first one. Lit Vulkan by default. Needs `REACTION_ATLAS_PLAYER`.

`loop.py OUT` runs the whole loop in four maps: preview, place, Undo, Redo, Save, then reopen the file in a fresh process. It requires
identical cells and looks, and an identical picture outside animated Water. Lit Vulkan only.
