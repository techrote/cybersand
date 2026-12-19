@echo off
setlocal
"C:\Program Files (x86)\Microsoft Visual Studio\Installer\vswhere.exe" -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath > "%TEMP%\epic1-vsroot.txt"
set /p VSROOT=<"%TEMP%\epic1-vsroot.txt"
if not defined VSROOT exit /b 1
call "%VSROOT%\VC\Auxiliary\Build\vcvars64.bat" || exit /b 1
set flags=/nologo /EHsc /bigobj /std:c++20 /O2 /DNDEBUG /Inative/include /Itools/objectshard_m5/native_debris
for %%i in (world material_rules scheduler_geometry settled_world_discovery object_shard object_shard_coordinator) do (cl %flags% /c native/src/%%i.cpp /Fo%%i.obj || exit /b 1)
set objs=world.obj material_rules.obj scheduler_geometry.obj settled_world_discovery.obj object_shard.obj object_shard_coordinator.obj
for %%i in (qualification_main fuzz_main) do (
  cl %flags% tools/moving_release/stress16/%%i.cpp %objs% /Fe:%%i-stock.exe /link /STACK:67108864 || exit /b 1
  cl /DCYBERSAND_M5_EXPERIMENT_LOCAL_FRONT %flags% tools/moving_release/stress16/%%i.cpp %objs% /Fe:%%i-v2.exe /link /STACK:67108864 || exit /b 1
)
