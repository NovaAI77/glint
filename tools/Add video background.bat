@echo off
setlocal DisableDelayedExpansion
title Glint - add video background
rem Drag one or more videos (MP4, MOV, WebM...) onto this file.
cd /d "%~dp0"
if "%~1"=="" (
  echo Drag a video file onto this file to turn it into a game background.
  goto done
)
set "FF=ffmpeg"
if exist "%~dp0ffmpeg.exe" set "FF=%~dp0ffmpeg.exe"
"%FF%" -version >nul 2>&1
if errorlevel 1 (
  echo FFmpeg is needed to convert videos. To install it, open PowerShell and run:
  echo.
  echo    winget install Gyan.FFmpeg
  echo.
  echo Then drag the video onto this file again.
  goto done
)
if not exist "pictures\" (
  echo Can't find the pictures folder. Keep this file next to Glint.exe.
  goto done
)
echo Your picture packs:
dir /b /ad "pictures"
echo.
set "PACK=My pictures"
set /p "PACK=Which pack? Press Enter for My pictures: "
if not exist "pictures\%PACK%\" (
  echo There's no pack with that name.
  goto done
)
if not exist "pictures\%PACK%\background\" mkdir "pictures\%PACK%\background"
:next
if "%~1"=="" goto finished
echo.
echo Converting %~nx1 ...
"%FF%" -y -loglevel error -stats -i "%~1" -an -vf "scale='min(1920,iw)':-2,fps=30,format=yuv420p" -c:v libtheora -q:v 8 -g:v 64 "pictures\%PACK%\background\%~n1.ogv"
if errorlevel 1 (echo That one didn't convert.) else (echo Added %~n1.ogv)
shift
goto next
:finished
echo.
echo Done. Start the game to see it.
:done
echo.
pause
