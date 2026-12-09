@echo off
REM Editor de notas de White: abre el servidor local (si no está abierto) y la página en el navegador.
cd /d "%~dp0.."
powershell -NoProfile -Command "try { Invoke-WebRequest -UseBasicParsing http://localhost:8765/api/estado -TimeoutSec 1 | Out-Null; exit 0 } catch { exit 1 }"
if errorlevel 1 (
  start "Editor de notas (servidor)" /min python editor\servidor.py 8765
  timeout /t 2 /nobreak >nul
)
start "" http://localhost:8765
