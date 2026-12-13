@echo off
setlocal

where cl >nul 2>nul
if not "%errorlevel%"=="0" (
    echo Microsoft C++ compiler not found. Run this from a Visual Studio Developer Command Prompt.
    exit /b 1
)

if not exist build mkdir build
set COMMON=/nologo /std:c++20 /EHsc /W4 /I native\include
set SIMULATION_SOURCES=native\src\world.cpp native\src\material_rules.cpp native\src\scheduler_geometry.cpp native\src\settled_world_discovery.cpp
set BRIDGE_SOURCES=native\src\render_snapshot.cpp native\src\c_api.cpp
set CORE_SOURCES=%SIMULATION_SOURCES% %BRIDGE_SOURCES%

echo Building and running tests...
rem The test binary compares every production physical hash with the per-byte oracle.
%CYBERSAND_MSVC_COMPILER_PREFIX% cl %COMMON% /Od /Z7 /DCYBERSAND_PHYSICAL_HASH_ORACLE %CORE_SOURCES% native\tests\test_world.cpp native\tests\test_liquid_solver_policy.cpp native\tests\test_lcb_inertial.cpp native\tests\test_water_inertial.cpp native\tests\test_lcb_pressure.cpp native\tests\test_pressure_moving_mask.cpp native\tests\test_pf_renaissance.cpp native\tests\test_pressure_setup_capacity.cpp native\tests\test_water_cellular_yield.cpp native\tests\test_water_normalization.cpp native\tests\test_liquid_run_receipt.cpp native\tests\test_liquid_construction_refusal.cpp native\tests\test_quantity_ledger.cpp native\tests\test_physical_hash_oracle.cpp native\tests\test_ballistic_water.cpp native\tests\test_workbench_pressure_heads.cpp /Fe:build\tests.exe
if not "%errorlevel%"=="0" exit /b 1
rem Preserve signed Windows exception status before TYPE replaces it.
build\tests.exe > build\msvc-native-tests.log 2>&1
set "CYBERSAND_NATIVE_TEST_STATUS=%errorlevel%"
> build\msvc-native-tests.exit-code.txt echo %CYBERSAND_NATIVE_TEST_STATUS%
type build\msvc-native-tests.log
echo CYBERSAND_MSVC_TEST_EXIT=%CYBERSAND_NATIVE_TEST_STATUS%
if not "%CYBERSAND_NATIVE_TEST_STATUS%"=="0" (
    echo Native test process failed with exit code %CYBERSAND_NATIVE_TEST_STATUS%.
    exit /b 1
)
rem Developer completion guards need no Python; CI also checks every registered case.
findstr /R /X /C:"[1-9][0-9]* tests passed" build\msvc-native-tests.log >nul
if not "%errorlevel%"=="0" (
    echo Native test completion trailer is missing.
    exit /b 1
)
findstr /R /X /C:"physical hash oracle: [1-9][0-9]* production hashes compared with the per-byte oracle in this run, 0 differences" build\msvc-native-tests.log >nul
if not "%errorlevel%"=="0" (
    echo Final native production fingerprint oracle trailer is missing.
    exit /b 1
)

echo Building benchmark...
%CYBERSAND_MSVC_COMPILER_PREFIX% cl %COMMON% /O2 /GL /DNDEBUG %SIMULATION_SOURCES% native\bench\benchmark.cpp /Fe:build\benchmark.exe /link /LTCG
if not "%errorlevel%"=="0" exit /b 1

echo Building shared library...
%CYBERSAND_MSVC_COMPILER_PREFIX% cl %COMMON% /O2 /GL /DNDEBUG /LD /DCYBERSAND_BUILD_SHARED %CORE_SOURCES% /Fe:build\cybersand.dll /link /LTCG
if not "%errorlevel%"=="0" exit /b 1

echo Build completed successfully.
endlocal
exit /b 0
