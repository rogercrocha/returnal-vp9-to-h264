@echo off
rem Runs Convert-ReturnalVideos.ps1 with any extra arguments (-KeepOriginals, -DeleteOriginals, -Encoder ...)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Convert-ReturnalVideos.ps1" %*
pause
