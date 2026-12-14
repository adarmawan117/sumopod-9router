@echo off
setlocal

set "TARGET=%ProgramFiles%\FlyEnv-Data\env\node\node_modules\9router\app\.next-cli-build\server\chunks\5330.js"
set "BACKUP=%TARGET%.bak"
set "NODE_EXE=%ProgramFiles%\FlyEnv-Data\env\node\node.exe"
if not exist "%NODE_EXE%" set "NODE_EXE=node"

echo ==================================================
echo  9Router Patch: Sumopod / OpenAI-Compatible Tools
echo ==================================================
echo.

if not exist "%TARGET%" goto :missing_target
if exist "%BACKUP%" goto :has_backup

echo [1/3] Membuat backup file asli...
copy /y "%TARGET%" "%BACKUP%" >nul
if errorlevel 1 goto :backup_err
echo [OK] Backup tersimpan di: %BACKUP%
goto :apply_patch

:has_backup
echo [1/3] Backup asli sudah ada: %BACKUP%

:apply_patch
echo [2/3] Menerapkan patch pada 5330.js...
"%NODE_EXE%" -e "const fs=require('fs');const p=process.argv[1];let s=fs.readFileSync(p,'utf8');const marker='\"string\"==typeof a&&(a.startsWith(\"openai-compatible-\")||a.startsWith(\"anthropic-compatible-\"))&&Array.isArray(c.tools)&&h(c.tools);';if(s.includes(marker)){console.log('[INFO] Patch sudah terpasang sebelumnya.');process.exit(0);}const target='function i(a,b,c){if(!b||!c||\"object\"!=typeof c)return c;';if(!s.includes(target)){console.error('[ERROR] Target kode tidak ditemukan. Kemungkinan versi 9router berbeda.');process.exit(2);}s=s.replace(target,target+marker);fs.writeFileSync(p,s,'utf8');console.log('[OK] Patch berhasil ditulis.');" "%TARGET%"
if errorlevel 1 goto :patch_err

echo [3/3] Memverifikasi sintaks JavaScript...
"%NODE_EXE%" --check "%TARGET%"
if errorlevel 1 goto :syntax_err

echo.
echo [SUKSES] Patch aktif dan lolos verifikasi sintaks.
echo PENTING: Restart 9router Anda agar perubahan langsung berlaku.
echo.
if not "%~1"=="--nopause" pause
exit /b 0

:missing_target
echo [ERROR] File target tidak ditemukan:
echo %TARGET%
if not "%~1"=="--nopause" pause
exit /b 1

:backup_err
echo [ERROR] Gagal membuat backup!
if not "%~1"=="--nopause" pause
exit /b 1

:patch_err
echo [ERROR] Patch gagal diterapkan!
if not "%~1"=="--nopause" pause
exit /b 1

:syntax_err
echo [ERROR] Verifikasi sintaks gagal! Mengembalikan backup...
copy /y "%BACKUP%" "%TARGET%" >nul
if not "%~1"=="--nopause" pause
exit /b 1
