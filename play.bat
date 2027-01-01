@echo off
cd /d "%~dp0"
set "BASH="
for %%P in ("%ProgramFiles%\Git\bin\bash.exe" "%LocalAppData%\Programs\Git\bin\bash.exe" "%ProgramFiles(x86)%\Git\bin\bash.exe") do if exist %%P set "BASH=%%~P"
if not defined BASH (
  echo Please install Git for Windows first: https://git-scm.com/download/win
  echo All the standard choices are fine. Then start this again.
  pause
  exit /b 1
)
"%BASH%" tools/play.sh %*
if errorlevel 1 pause
