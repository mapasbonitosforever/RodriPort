@echo off
rem Turns "start RodriPort with Windows" on or off for the current user.
rem   startup.cmd on  "<path to Rainmeter.exe>"
rem   startup.cmd off
set "KEY=HKCU\Software\Microsoft\Windows\CurrentVersion\Run"
if /i not "%~1"=="on" (
  reg delete "%KEY%" /v RodriPort /f >nul 2>&1
  exit /b 0
)
set "OPENER=%ProgramFiles%\RodriPort\open-rodriport.vbs"
if exist "%OPENER%" (
  reg add "%KEY%" /v RodriPort /t REG_SZ /d "\"%SystemRoot%\System32\wscript.exe\" \"%OPENER%\" \"%~2\"" /f >nul
) else (
  reg add "%KEY%" /v RodriPort /t REG_SZ /d "\"%~2\"" /f >nul
)
