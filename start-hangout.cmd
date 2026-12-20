@echo off
setlocal
cd /d "%~dp0"
if not exist "build\web\main.dart.js" (
  setlocal EnableDelayedExpansion
  set "FLAGS="
  if exist "hangout.local.json" set "FLAGS=--dart-define-from-file=hangout.local.json"
  call flutter-local.cmd build web --no-web-resources-cdn --no-wasm-dry-run !FLAGS!
  if errorlevel 1 exit /b 1
)
node server/start.mjs
if errorlevel 1 pause
