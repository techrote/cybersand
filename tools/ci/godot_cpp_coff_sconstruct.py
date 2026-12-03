"""Experiment-only SCons entry point for the pinned Windows dependency.

Copy this exact source into the fresh dependency root before invoking SCons
with ``-f``. The pinned SConstruct still owns every target and original flag.
The one added compiler option disables only the COFF object timestamp; no
object or archive bytes are rewritten after compilation.
"""

env = Environment(tools=["default"], PLATFORM="")
env.Append(CXXFLAGS=["-mno-incremental-linker-compatible"])
env = SConscript("SConstruct", exports={"env": env})
