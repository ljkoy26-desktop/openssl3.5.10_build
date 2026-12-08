@echo off
rem ===========================================================================
rem  OpenSSL 3.5.10 Windows x64 build (VC-WIN64A, VS2019 v142) -> Output\
rem
rem  Usage : build_openssl_win64.bat [notest]
rem          notest : skip "nmake test"
rem
rem  Layout (relative to this script):
rem    openssl-3.5.10.tar.gz (+ .sha256)   source archive
rem    openssl-3.5.10\                     extracted source (kept pristine, out-of-tree build)
rem    tools.zip                           strawberry-perl-5.42.3.1\, nasm-3.02\
rem    _work\tools\                        tools.zip extracted here (once)
rem    _work\build\                        build tree (recreated every run)
rem    _work\stage\                        nmake install_sw DESTDIR
rem    Output\{bin,include,lib,License_txt} result
rem
rem  Override VS location with:  set "VCVARS=...\vcvars64.bat"
rem ===========================================================================
setlocal EnableExtensions

set "OSSL_VER=3.5.10"
set "ROOT=%~dp0"
if "%ROOT:~-1%"=="\" set "ROOT=%ROOT:~0,-1%"

set "SRC_TGZ=%ROOT%\openssl-%OSSL_VER%.tar.gz"
set "SRC_DIR=%ROOT%\openssl-%OSSL_VER%"
set "TOOLS_ZIP=%ROOT%\tools.zip"
set "WORK=%ROOT%\_work"
set "TOOLS_DIR=%WORK%\tools"
set "BUILD_DIR=%WORK%\build"
set "STAGE_DIR=%WORK%\stage"
set "OUT_DIR=%ROOT%\Output"

set "PERL_DIR=%TOOLS_DIR%\strawberry-perl-5.42.3.1\perl\bin"
set "NASM_DIR=%TOOLS_DIR%\nasm-3.02"

if not defined VCVARS set "VCVARS=C:\Program Files (x86)\Microsoft Visual Studio\2019\Professional\VC\Auxiliary\Build\vcvars64.bat"

set "RUN_TEST=1"
if /I "%~1"=="notest" set "RUN_TEST=0"

rem --- 1. Check SHA256 of source archive ----------------------------------
if exist "%SRC_TGZ%" if exist "%SRC_TGZ%.sha256" (
    echo [1/7] Verifying SHA256 of openssl-%OSSL_VER%.tar.gz
    powershell -NoProfile -Command ^
      "$exp=((Get-Content -LiteralPath '%SRC_TGZ%.sha256' -Raw).Trim() -split '\s+')[0];" ^
      "$act=(Get-FileHash -Algorithm SHA256 -LiteralPath '%SRC_TGZ%').Hash;" ^
      "if($act -ieq $exp){Write-Host '      OK' $act; exit 0}else{Write-Host '      MISMATCH expected' $exp 'actual' $act; exit 1}"
    if errorlevel 1 goto :fail
)

rem --- 2. Source folder ---------------------------------------------------
if not exist "%SRC_DIR%\Configure" (
    if not exist "%SRC_TGZ%" ( echo [ERROR] Neither %SRC_DIR% nor %SRC_TGZ% exists. & goto :fail )
    echo [2/7] Extracting openssl-%OSSL_VER%.tar.gz
    "%SystemRoot%\System32\tar.exe" -xzf "%SRC_TGZ%" -C "%ROOT%" || goto :fail
) else (
    echo [2/7] Using existing source: %SRC_DIR%
)
if exist "%SRC_DIR%\configdata.pm" (
    echo [ERROR] %SRC_DIR% contains a previous in-tree build ^(configdata.pm^).
    echo         Out-of-tree build is not possible. Delete the folder and re-extract the tar.gz.
    goto :fail
)

rem --- 3. Tools (Strawberry Perl, NASM) -----------------------------------
if not exist "%PERL_DIR%\perl.exe" (
    if not exist "%TOOLS_ZIP%" ( echo [ERROR] %TOOLS_ZIP% not found. & goto :fail )
    echo [3/7] Extracting tools.zip ^(takes a while^)
    if not exist "%TOOLS_DIR%" mkdir "%TOOLS_DIR%"
    "%SystemRoot%\System32\tar.exe" -xf "%TOOLS_ZIP%" -C "%TOOLS_DIR%" strawberry-perl-5.42.3.1 nasm-3.02 || goto :fail
) else (
    echo [3/7] Using extracted tools: %TOOLS_DIR%
)
if not exist "%PERL_DIR%\perl.exe" ( echo [ERROR] perl.exe not found in %PERL_DIR% & goto :fail )
if not exist "%NASM_DIR%\nasm.exe" ( echo [ERROR] nasm.exe not found in %NASM_DIR% & goto :fail )

rem --- 4. Visual Studio environment ---------------------------------------
if not exist "%VCVARS%" ( echo [ERROR] vcvars64.bat not found: %VCVARS% & goto :fail )
echo [4/7] Setting up VS2019 x64 environment
call "%VCVARS%" >nul || goto :fail
rem Strawberry perl\bin only (not c\bin: it has gcc/make that must not shadow MSVC tools)
set "PATH=%PERL_DIR%;%NASM_DIR%;%PATH%"
where cl >nul 2>&1 || ( echo [ERROR] cl.exe not found after vcvars64. & goto :fail )
perl -v | findstr /C:"This is perl"
nasm -v

rem --- 5. Configure + build -----------------------------------------------
echo [5/7] Configure VC-WIN64A ^(out-of-tree: %BUILD_DIR%^)
if exist "%BUILD_DIR%" rmdir /S /Q "%BUILD_DIR%"
if exist "%STAGE_DIR%" rmdir /S /Q "%STAGE_DIR%"
mkdir "%BUILD_DIR%" || goto :fail
pushd "%BUILD_DIR%" || goto :fail

perl "%SRC_DIR%\Configure" VC-WIN64A || goto :fail_pop
perl configdata.pm -d | findstr /B /C:"    OPENSSLDIR" /C:"    CFLAGS" /C:"Command line"

echo [5/7] nmake ^(about 1 hour^)
nmake || goto :fail_pop

if "%RUN_TEST%"=="1" (
    echo [6/7] nmake test
    nmake test || goto :fail_pop
) else (
    echo [6/7] nmake test skipped ^(notest^)
)

rem --- 7. Install to stage and copy to Output -----------------------------
echo [7/7] Installing to stage and copying to Output
nmake install_sw "DESTDIR=%STAGE_DIR%" || goto :fail_pop
popd

rem Default prefix is "%ProgramFiles%\OpenSSL" -> staged under DESTDIR without the drive letter
set "STAGE_TOP="
for /f "delims=" %%P in ('dir /s /b "%STAGE_DIR%\libcrypto-3-x64.dll" 2^>nul') do set "STAGE_TOP=%%~dpP.."
if defined STAGE_TOP for %%P in ("%STAGE_TOP%") do set "STAGE_TOP=%%~fP"
if not exist "%STAGE_TOP%\bin\libcrypto-3-x64.dll" ( echo [ERROR] install result not found in %STAGE_TOP% & goto :fail )

for %%D in (bin include lib License_txt) do if exist "%OUT_DIR%\%%D" rmdir /S /Q "%OUT_DIR%\%%D"
mkdir "%OUT_DIR%\bin" "%OUT_DIR%\lib\engines-3" "%OUT_DIR%\lib\ossl-modules" "%OUT_DIR%\include\openssl" "%OUT_DIR%\License_txt" || goto :fail

rem bin : DLLs, openssl.exe and their PDBs
for %%F in (libcrypto-3-x64.dll libcrypto-3-x64.pdb libssl-3-x64.dll libssl-3-x64.pdb openssl.exe openssl.pdb) do (
    copy /Y "%STAGE_TOP%\bin\%%F" "%OUT_DIR%\bin\" >nul || goto :fail
)
rem include : headers + applink.c
xcopy /Y /Q "%STAGE_TOP%\include\openssl\*" "%OUT_DIR%\include\openssl\" >nul || goto :fail
rem lib : import libs, static libs (+ pdb) from build tree
for %%F in (libcrypto.lib libssl.lib) do copy /Y "%STAGE_TOP%\lib\%%F" "%OUT_DIR%\lib\" >nul || goto :fail
for %%F in (libcrypto_static.lib libssl_static.lib ossl_static.pdb) do copy /Y "%BUILD_DIR%\%%F" "%OUT_DIR%\lib\" >nul || goto :fail
xcopy /Y /Q "%STAGE_TOP%\lib\engines-3\*" "%OUT_DIR%\lib\engines-3\" >nul || goto :fail
xcopy /Y /Q "%STAGE_TOP%\lib\ossl-modules\*" "%OUT_DIR%\lib\ossl-modules\" >nul || goto :fail
rem license
copy /Y "%SRC_DIR%\LICENSE.txt" "%OUT_DIR%\License_txt\" >nul || goto :fail

echo.
"%OUT_DIR%\bin\openssl.exe" version -a | findstr /C:"OpenSSL" /C:"platform" /C:"OPENSSLDIR"
echo.
echo === Done: %OUT_DIR% ===
endlocal
exit /b 0

:fail_pop
popd
:fail
echo.
echo === BUILD FAILED ===
endlocal
exit /b 1
