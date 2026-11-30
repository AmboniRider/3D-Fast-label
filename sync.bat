@echo off
setlocal enabledelayedexpansion
cd /d "%~dp0"

where git >nul 2>&1
if errorlevel 1 (
    echo [ERRORE] Git non trovato nel PATH.
    if /i not "%~1"=="--auto" pause
    exit /b 1
)

if not exist ".git" (
    echo [ERRORE] Questa cartella non e' un repository Git.
    if /i not "%~1"=="--auto" pause
    exit /b 1
)

set "AUTO_MODE=0"
if /i "%~1"=="--auto" set "AUTO_MODE=1"

set "BRANCH=main"
for /f "delims=" %%B in ('git rev-parse --abbrev-ref HEAD 2^>nul') do set "BRANCH=%%B"

echo === Sincronizzazione bidirezionale (!BRANCH!) ===

set "HAS_CHANGES="
for /f "delims=" %%S in ('git status --porcelain') do set "HAS_CHANGES=1"

if defined HAS_CHANGES (
    echo.
    echo Modifiche locali rilevate:
    git status --short
    echo.
    set "MSG="
    if "%AUTO_MODE%"=="0" (
        if not "%~1"=="" (
            set "MSG=%~1"
        ) else (
            set /p "MSG=Messaggio commit (Invio per automatico): "
        )
    )
    if "!MSG!"=="" (
        for /f "delims=" %%D in ('powershell -NoProfile -Command "Get-Date -Format 'yyyy-MM-dd HH:mm'" 2^>nul') do set "NOW=%%D"
        if "!NOW!"=="" set "NOW=locale"
        set "MSG=Sync locale !NOW!"
    )
    git add -A
    if errorlevel 1 goto :fail
    git commit -m "!MSG!"
    if errorlevel 1 goto :fail
) else (
    echo Nessuna modifica locale da committare.
)

set "BEFORE_HEAD="
for /f "delims=" %%H in ('git rev-parse HEAD 2^>nul') do set "BEFORE_HEAD=%%H"

echo.
echo [1/2] Scarico aggiornamenti da origin/!BRANCH!...
git pull --rebase origin "!BRANCH!"
if errorlevel 1 (
    echo.
    echo [ERRORE] Conflitto o errore durante git pull --rebase.
    echo Risolvi i conflitti e poi esegui: git rebase --continue
    echo Oppure annulla con: git rebase --abort
    goto :fail
)

set "AFTER_HEAD="
for /f "delims=" %%H in ('git rev-parse HEAD 2^>nul') do set "AFTER_HEAD=%%H"

if not "!BEFORE_HEAD!"=="!AFTER_HEAD!" (
    git diff --name-only "!BEFORE_HEAD!" "!AFTER_HEAD!" | findstr /i "pyproject.toml uv.lock" >nul 2>&1
    if not errorlevel 1 (
        where uv >nul 2>&1
        if not errorlevel 1 (
            echo.
            echo Dipendenze aggiornate: eseguo uv sync...
            uv sync
            if errorlevel 1 goto :fail
        )
    )
)

echo.
echo [2/2] Invio modifiche locali verso origin/!BRANCH!...
git push origin "!BRANCH!"
if errorlevel 1 goto :fail

echo.
echo [OK] Repository sincronizzato con origin/!BRANCH!.
git status -sb
if "%AUTO_MODE%"=="0" pause
exit /b 0

:fail
echo.
echo [ERRORE] Sincronizzazione non completata.
if "%AUTO_MODE%"=="0" pause
exit /b 1
