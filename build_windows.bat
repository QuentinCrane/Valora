@echo off
setlocal
pushd "%~dp0" || exit /b 1
if exist "E:\Dev-tmp\Flutter\3.50.1\bin\flutter.bat" set "PATH=E:\Dev-tmp\Flutter\3.50.1\bin;%PATH%"
where flutter.bat >nul 2>&1 || (
  echo [ERROR] Add Flutter to PATH.
  goto :fail
)
for %%F in (android\settings.gradle android\app\build.gradle android\gradlew.bat) do (
  if not exist "%%F" (
    echo [ERROR] Missing %%F. Check local changes before restoring this file.
    goto :fail
  )
)

call flutter.bat pub get --enforce-lockfile || goto :fail
call flutter.bat analyze --no-pub --fatal-warnings --no-fatal-infos || goto :fail
call flutter.bat build apk --debug --no-pub || goto :fail
popd
exit /b 0

:fail
popd
exit /b 1
