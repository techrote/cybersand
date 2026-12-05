@echo off
setlocal

where cl >nul 2>nul
if errorlevel 1 (
    echo Microsoft C++ compiler not found. Run this from a Visual Studio Developer Command Prompt.
    exit /b 1
)

if not exist build mkdir build
set COMMON=/nologo /std:c++20 /EHsc /W4 /I native\include
set SIMULATION_SOURCES=native\src\world.cpp native\src\material_rules.cpp native\src\scheduler_geometry.cpp native\src\settled_world_discovery.cpp
set BRIDGE_SOURCES=native\src\render_snapshot.cpp native\src\c_api.cpp
set CORE_SOURCES=%SIMULATION_SOURCES% %BRIDGE_SOURCES%

echo Building and running tests...
%CYBERSAND_MSVC_COMPILER_PREFIX% cl %COMMON% /Od /Z7 %CORE_SOURCES% native\tests\test_world.cpp native\tests\test_liquid_solver_policy.cpp native\tests\test_lcb_inertial.cpp native\tests\test_water_inertial.cpp native\tests\test_lcb_pressure.cpp native\tests\test_pressure_moving_mask.cpp native\tests\test_pf_renaissance.cpp native\tests\test_pressure_setup_capacity.cpp native\tests\test_water_cellular_yield.cpp native\tests\test_water_normalization.cpp native\tests\test_liquid_run_receipt.cpp native\tests\test_liquid_construction_refusal.cpp native\tests\test_quantity_ledger.cpp native\tests\test_ballistic_water.cpp native\tests\test_workbench_pressure_heads.cpp /Fe:build\tests.exe
if not "%errorlevel%"=="0" exit /b %errorlevel%
build\tests.exe
set TEST_EXIT=%errorlevel%
echo CYBERSAND_MSVC_TEST_EXIT=%TEST_EXIT%
if not "%TEST_EXIT%"=="0" exit /b %TEST_EXIT%

echo Building benchmark...
%CYBERSAND_MSVC_COMPILER_PREFIX% cl %COMMON% /O2 /GL /DNDEBUG %SIMULATION_SOURCES% native\bench\benchmark.cpp /Fe:build\benchmark.exe /link /LTCG
if not "%errorlevel%"=="0" exit /b %errorlevel%

echo Building shared library...
%CYBERSAND_MSVC_COMPILER_PREFIX% cl %COMMON% /O2 /GL /DNDEBUG /LD /DCYBERSAND_BUILD_SHARED %CORE_SOURCES% /Fe:build\cybersand.dll /link /LTCG
if not "%errorlevel%"=="0" exit /b %errorlevel%

echo Build completed successfully.
endlocal
