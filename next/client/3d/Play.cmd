@echo off
setlocal
pushd "%~dp0..\..\.." || exit /b 1
set "PYTHONUTF8=1"
if "%~1"=="" (
    python -B next\tools\play_3d.py --save
) else (
    python -B next\tools\play_3d.py %*
)
set "result=%errorlevel%"
popd
if not "%result%"=="0" pause
exit /b %result%
