@echo off
setlocal
set "PATH=%USERPROFILE%\.rokit\bin;%PATH%"

echo === 1. Regenerating Rojo Sourcemap ===
rojo sourcemap default.project.json -o sourcemap.json
if errorlevel 1 exit /b 1

echo.
echo === 2. Running Lune Unit Tests ===
lune run tests/run_tests.luau
if errorlevel 1 exit /b 1

echo.
echo === 3. Running Selene Static Lint ===
selene src/
if errorlevel 1 exit /b 1

echo.
echo === 4. Verifying Rojo Build ===
rojo build default.project.json -o "%TEMP%\ragdoll-city-verify.rbxlx"
if errorlevel 1 exit /b 1
del "%TEMP%\ragdoll-city-verify.rbxlx" >nul 2>&1

echo.
echo ALL CHECKS PASSED!
endlocal
