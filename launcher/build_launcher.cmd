@echo off
setlocal
set "CSC=C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe"
if not exist "%CSC%" (
    echo .NET Framework csc.exe not found.
    exit /b 1
)
if not exist "%~dp0..\dist" mkdir "%~dp0..\dist"
"%CSC%" /nologo /optimize+ /target:exe /platform:x64 /out:"%~dp0..\dist\NightOwlLauncher.exe" ^
    /reference:System.dll ^
    /reference:System.Core.dll ^
    /reference:System.Net.Http.dll ^
    /reference:System.IO.Compression.dll ^
    /reference:System.IO.Compression.FileSystem.dll ^
    "%~dp0Program.cs"
if errorlevel 1 exit /b 1
echo Built NightOwlLauncher.exe successfully.
