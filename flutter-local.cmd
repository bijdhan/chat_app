@echo off
setlocal
if not exist "%~dp0..\flutter\bin\flutter.bat" (
  call flutter %*
  exit /b
)
set "APPDATA=%~dp0..\work\appdata"
set "LOCALAPPDATA=%~dp0..\work\local"
set "FLUTTER_SUPPRESS_ANALYTICS=true"
set "PATH=%~dp0..\flutter\bin;%PATH%"
set "PUB_CACHE=%~dp0..\work\pub-cache"
call "%~dp0..\flutter\bin\flutter.bat" %*
exit /b %errorlevel%
