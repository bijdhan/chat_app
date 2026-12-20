@echo off
setlocal
cd /d "%~dp0"
if not exist hangout.local.json (
  echo Missing local Supabase client configuration. See README.md.
  goto failed
)
node -e "const c=require('./hangout.local.json');if(!/^https:\/\/[a-z0-9]+\.supabase\.co$/.test(c.SUPABASE_URL)||!/^sb_publishable_[A-Za-z0-9_-]+$/.test(c.SUPABASE_PUBLISHABLE_KEY)||Object.keys(c).length!==2)process.exit(1)"
if errorlevel 1 (
  echo Use only the project URL and publishable client key in hangout.local.json.
  goto failed
)
if not defined ANDROID_HOME set "ANDROID_HOME=%ANDROID_SDK_ROOT%"
if not defined ANDROID_HOME set "ANDROID_HOME=%USERPROFILE%\AppData\Local\Android\Sdk"
if not exist "%ANDROID_HOME%\platform-tools\adb.exe" (
  echo Android SDK is missing. Install Android Studio and SDK Platform 36,
  echo Android SDK Platform-Tools, Build-Tools and Command-line Tools.
  echo https://docs.flutter.dev/platform-integration/android/setup
  goto failed
)
if exist "%ProgramFiles%\Android\Android Studio\jbr\bin\java.exe" set "JAVA_HOME=%ProgramFiles%\Android\Android Studio\jbr"
call flutter-local.cmd doctor --android-licenses
if errorlevel 1 goto failed
call flutter-local.cmd build apk --release --dart-define-from-file=hangout.local.json
if errorlevel 1 goto failed
if not exist "build\app\outputs\flutter-apk\app-release.apk" goto failed
echo Internal testing only. This build uses a debug signing key.
echo %CD%\build\app\outputs\flutter-apk\app-release.apk
pause
exit /b 0
:failed
echo Android beta build stopped. No new APK was verified.
pause
exit /b 1
