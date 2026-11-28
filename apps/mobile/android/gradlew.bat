@echo off
setlocal
set "APP_HOME=%~dp0"
set "WRAPPER_JAR=%APP_HOME%gradle\wrapper\gradle-wrapper.jar"
set "WRAPPER_URL=https://raw.githubusercontent.com/gradle/gradle/v8.14.8/gradle/wrapper/gradle-wrapper.jar"
set "EXPECTED_SHA256=ad16bca46cb71bb5887c546860d93992aeee35c1fdaf4a242b0a612375d937e0"

if not exist "%WRAPPER_JAR%" (
    echo Downloading the official Gradle 8.14.8 wrapper...
    powershell -NoProfile -ExecutionPolicy Bypass -Command "$ErrorActionPreference='Stop'; Invoke-WebRequest -Uri '%WRAPPER_URL%' -OutFile '%WRAPPER_JAR%.tmp'; $actual=(Get-FileHash '%WRAPPER_JAR%.tmp' -Algorithm SHA256).Hash.ToLowerInvariant(); if ($actual -ne '%EXPECTED_SHA256%') { Remove-Item '%WRAPPER_JAR%.tmp' -Force; throw 'Gradle wrapper checksum mismatch' }; Move-Item '%WRAPPER_JAR%.tmp' '%WRAPPER_JAR%' -Force"
    if errorlevel 1 exit /b 1
)

powershell -NoProfile -ExecutionPolicy Bypass -Command "$actual=(Get-FileHash '%WRAPPER_JAR%' -Algorithm SHA256).Hash.ToLowerInvariant(); if ($actual -ne '%EXPECTED_SHA256%') { throw 'Gradle wrapper checksum mismatch' }"
if errorlevel 1 exit /b 1

if defined JAVA_HOME (
    set "JAVA_EXE=%JAVA_HOME%\bin\java.exe"
) else (
    set "JAVA_EXE=java.exe"
)
"%JAVA_EXE%" %JAVA_OPTS% %GRADLE_OPTS% -Dorg.gradle.appname=gradlew -classpath "%WRAPPER_JAR%" org.gradle.wrapper.GradleWrapperMain %*
exit /b %ERRORLEVEL%
