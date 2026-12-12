@echo off
cd /d "%~dp0"
echo Starting Rojo for [TALKING] Realistic Ragdoll City on http://localhost:34873 ...
rojo serve --port 34873 default.project.json
pause
