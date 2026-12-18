@echo off
setlocal EnableExtensions DisableDelayedExpansion
chcp 65001 >nul
title UHD DOWNLOADER

set "BASEDIR=%~dp0"
set "YTDLP=%BASEDIR%yt-dlp.exe"
set "FFMPEG=%BASEDIR%ffmpeg.exe"
set "FFPROBE=%BASEDIR%ffprobe.exe"
set "UHD_SELF=%~f0"
set "UHD_DIR=%BASEDIR%UHD"
set "COOKIES=%BASEDIR%cookies.txt"
set "NAMETPL=%%(title)s.%%(ext)s"
set "BASEFLAGS=--ignore-config --no-color --no-playlist --windows-filenames --restrict-filenames --trim-filenames 120 --concurrent-fragments 1 --sleep-requests 3 --sleep-interval 5 --max-sleep-interval 10 --retries 1 --fragment-retries 1 --extractor-retries 1 --retry-sleep http:60 --retry-sleep fragment:30 --retry-sleep extractor:60 --abort-on-unavailable-fragments"

cls
echo UHD DOWNLOADER
echo.
set "NEW_YTDLP="
if not exist "%YTDLP%" set "NEW_YTDLP=1"
if not exist "%YTDLP%" goto INSTALL_TOOLS
if not exist "%FFMPEG%" goto INSTALL_TOOLS
if not exist "%FFPROBE%" goto INSTALL_TOOLS
goto CHECK_TOOLS

:INSTALL_TOOLS
echo [INSTALL]
echo.
if not exist "%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" goto MISSING_POWERSHELL
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command "$parts=(Get-Content -LiteralPath $env:UHD_SELF -Raw) -split '(?m)^# UHD_(?:BOOTSTRAP|SUBTITLE)_PAYLOAD\r?$'; if($parts.Count -ne 3){throw 'Installer payload missing'}; & ([scriptblock]::Create($parts[1]))"
if errorlevel 1 goto INSTALL_FAILED

:CHECK_TOOLS
if not exist "%YTDLP%" goto INSTALL_FAILED
if not exist "%FFMPEG%" goto INSTALL_FAILED
if not exist "%FFPROBE%" goto INSTALL_FAILED
if exist "%UHD_DIR%\" goto START
mkdir "%UHD_DIR%"
if not exist "%UHD_DIR%\" goto MISSING_OUTPUT

:START
"%YTDLP%" --ignore-config --version >nul 2>&1
if errorlevel 1 goto INVALID_TOOLS
"%FFMPEG%" -version >nul 2>&1
if errorlevel 1 goto INVALID_TOOLS
"%FFPROBE%" -version >nul 2>&1
if errorlevel 1 goto INVALID_TOOLS
echo.
if defined NEW_YTDLP goto MAIN_MENU
call :READ_OPTION "Update yt-dlp stable? [S/N]: " "SN"
if /I "%ANSWER%"=="N" goto MAIN_MENU
"%YTDLP%" --ignore-config --update-to stable
set /p "WAIT_ENTER=Press ENTER... "

:MAIN_MENU
cls
echo UHD DOWNLOADER
echo.
echo 1^) Download VIDEO
echo 2^) Download AUDIO ^(MP3/WAV^)
echo 3^) Download SUBTITLES SRT
echo 4^) Download THUMBNAIL PNG
echo 5^) Exit
echo.
call :READ_OPTION "Option [1-5]: " "12345"
if "%ANSWER%"=="5" goto EXIT_APP
if "%ANSWER%"=="4" goto THUMB_FLOW
if "%ANSWER%"=="3" goto SUBS_FLOW
if "%ANSWER%"=="2" goto AUDIO_FLOW

:VIDEO_FLOW
set "MODE=video"
goto COMMON_ASKS

:AUDIO_FLOW
set "MODE=audio"
goto COMMON_ASKS

:SUBS_FLOW
set "MODE=subs"
goto COMMON_ASKS

:THUMB_FLOW
set "MODE=thumb"
goto COMMON_ASKS

:COMMON_ASKS
set "URL="
set "AUTH="
set "SUBLANG="
set "LASTVIDEO="
set "LASTFILE="
echo.
set /p "URL=URL: "
if not defined URL goto MAIN_MENU
set "URL=%URL:"=%"
if not defined URL goto MAIN_MENU
echo.
call :READ_OPTION "Use cookies.txt? [S/N]: " "SN"
if /I "%ANSWER%"=="N" goto ASK_FORMAT
if not exist "%COOKIES%" goto MISSING_COOKIES
set AUTH=--cookies "%COOKIES%"

:ASK_FORMAT
if /I "%MODE%"=="subs" goto ASK_SUBS
if /I "%MODE%"=="thumb" goto DOWNLOAD_THUMB
if /I "%MODE%"=="audio" goto ASK_AUDIO
echo.
echo 1^) Best available
echo 2^) Up to 1080p
echo 3^) Up to 720p
call :READ_OPTION "Video quality [1-3]: " "123"
if "%ANSWER%"=="3" goto FMT_720
if "%ANSWER%"=="2" goto FMT_1080
set "FMT=bv*+ba/best"
goto DOWNLOAD_VIDEO

:FMT_1080
set "FMT=bv*[height<=1080]+ba/best[height<=1080]"
goto DOWNLOAD_VIDEO

:FMT_720
set "FMT=bv*[height<=720]+ba/best[height<=720]"
goto DOWNLOAD_VIDEO

:ASK_AUDIO
echo.
echo 1^) MP3
echo 2^) WAV
call :READ_OPTION "Audio format [1-2]: " "12"
if "%ANSWER%"=="2" goto FMT_WAV
set "AUDIOFMT=mp3"
goto DOWNLOAD_AUDIO

:FMT_WAV
set "AUDIOFMT=wav"
goto DOWNLOAD_AUDIO

:DOWNLOAD_VIDEO
set "LASTFILE=%TEMP%\uhd_last_%RANDOM%_%RANDOM%.txt"
if exist "%LASTFILE%" del /q "%LASTFILE%" >nul 2>&1
echo.
echo [VIDEO]
"%YTDLP%" %BASEFLAGS% %AUTH% --ffmpeg-location "%FFMPEG%" --no-write-thumbnail --no-write-subs --no-write-auto-subs -f "%FMT%" --merge-output-format mkv --remux-video mp4 --no-simulate --progress --print-to-file "after_move:%%(filepath)s" "%LASTFILE%" -o "%UHD_DIR%\%NAMETPL%" -- "%URL%"
set "DL_ERR=%ERRORLEVEL%"
if exist "%LASTFILE%" set /p "LASTVIDEO="<"%LASTFILE%"
if exist "%LASTFILE%" del /q "%LASTFILE%" >nul 2>&1
if not "%DL_ERR%"=="0" goto MAIN_FAILED
echo.
echo [OK] VIDEO
goto ASK_CUT

:DOWNLOAD_AUDIO
echo.
echo [AUDIO]
"%YTDLP%" %BASEFLAGS% %AUTH% --ffmpeg-location "%FFMPEG%" --no-write-thumbnail --no-write-subs --no-write-auto-subs -x --audio-format "%AUDIOFMT%" -o "%UHD_DIR%\%NAMETPL%" -- "%URL%"
set "DL_ERR=%ERRORLEVEL%"
if not "%DL_ERR%"=="0" goto MAIN_FAILED
echo.
echo [OK] AUDIO
goto POST_DOWNLOAD

:ASK_SUBS
echo.
set "SUBLANG="
set /p "SUBLANG=Language [es/en/ja]: "
if not defined SUBLANG goto MAIN_MENU
set SUBLANG | "%SystemRoot%\System32\findstr.exe" /R /X "SUBLANG=[a-zA-Z][a-zA-Z0-9-]*" >nul
if errorlevel 1 goto INVALID_SUBLANG
if /I "%SUBLANG%"=="all" goto INVALID_SUBLANG

:DOWNLOAD_SUBS
echo.
echo [SUBTITLES]
if not exist "%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" goto MISSING_POWERSHELL
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command "$parts=(Get-Content -LiteralPath $env:UHD_SELF -Raw) -split '(?m)^# UHD_(?:BOOTSTRAP|SUBTITLE)_PAYLOAD\r?$'; if($parts.Count -ne 3){throw 'Subtitle payload missing'}; & ([scriptblock]::Create($parts[2]))"
set "DL_ERR=%ERRORLEVEL%"
if not "%DL_ERR%"=="0" goto MAIN_FAILED
goto POST_DOWNLOAD

:DOWNLOAD_THUMB
echo.
echo [PNG]
"%YTDLP%" %BASEFLAGS% %AUTH% --ffmpeg-location "%FFMPEG%" --skip-download --write-thumbnail --convert-thumbnails png --no-write-subs --no-write-auto-subs -o "%UHD_DIR%\%NAMETPL%" -- "%URL%"
set "DL_ERR=%ERRORLEVEL%"
if not "%DL_ERR%"=="0" goto MAIN_FAILED
goto POST_DOWNLOAD

:INVALID_SUBLANG
echo [ERROR] Invalid language.
goto ASK_SUBS

:ASK_CUT
if /I not "%MODE%"=="video" goto POST_DOWNLOAD
if not defined LASTVIDEO goto POST_DOWNLOAD
if not exist "%LASTVIDEO%" goto POST_DOWNLOAD
echo.
call :READ_OPTION "Cut video? [S/N]: " "SN"
if /I "%ANSWER%"=="N" goto POST_DOWNLOAD
goto TRIM_VIDEO

:TRIM_VIDEO
set "SRC=%LASTVIDEO%"
for %%A in ("%SRC%") do set "OUTFILE=%%~dpA%%~nA_cut.mp4"
set "TSTART="
set "TEND="
echo.
set /p "TSTART=Start [hh:mm:ss]: "
if not defined TSTART goto POST_DOWNLOAD
set /p "TEND=End [hh:mm:ss]: "
if not defined TEND goto POST_DOWNLOAD
echo [CUT]
"%FFMPEG%" -hide_banner -loglevel error -n -i "%SRC%" -ss "%TSTART%" -to "%TEND%" -vf "scale=trunc(iw/2)*2:trunc(ih/2)*2" -c:v libx264 -preset veryfast -crf 20 -c:a aac -b:a 192k -movflags +faststart "%OUTFILE%"
if errorlevel 1 goto CUT_FAILED
echo [OK] "%OUTFILE%"
goto POST_DOWNLOAD

:CUT_FAILED
echo [ERROR] FFmpeg cut.
goto POST_DOWNLOAD

:MAIN_FAILED
echo.
echo [ERROR] DOWNLOAD: %DL_ERR%
goto POST_DOWNLOAD

:MISSING_COOKIES
echo [ERROR] Missing cookies.txt.
goto POST_DOWNLOAD

:MISSING_POWERSHELL
echo [ERROR] Missing PowerShell.
set /p "WAIT_ENTER=Press ENTER... "
exit /b 1

:INSTALL_FAILED
echo.
echo [ERROR] Installation failed.
set /p "WAIT_ENTER=Press ENTER... "
exit /b 1

:INVALID_TOOLS
echo [ERROR] Invalid executable.
set /p "WAIT_ENTER=Press ENTER... "
exit /b 1

:MISSING_OUTPUT
echo [ERROR] "%UHD_DIR%"
set /p "WAIT_ENTER=Press ENTER... "
exit /b 1

:POST_DOWNLOAD
echo.
set /p "WAIT_ENTER=Press ENTER... "
goto MAIN_MENU

:READ_OPTION
set "ANSWER="
set /p "ANSWER=%~1"
if not defined ANSWER goto READ_OPTION_INVALID
set ANSWER | "%SystemRoot%\System32\findstr.exe" /I /R /X "ANSWER=[%~2]" >nul
if errorlevel 1 goto READ_OPTION_INVALID
exit /b 0

:READ_OPTION_INVALID
echo [ERROR] Invalid option.
goto READ_OPTION

:EXIT_APP
exit /b 0

# UHD_BOOTSTRAP_PAYLOAD
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$base = [System.IO.Path]::GetDirectoryName($env:UHD_SELF)
$tmp = $null

function Download-File {
    param([string]$Uri, [string]$Destination)
    Invoke-WebRequest -UseBasicParsing -Uri $Uri -OutFile $Destination -TimeoutSec 600
    if ((Get-Item -LiteralPath $Destination).Length -le 0) {
        throw ('Downloaded file is empty: ' + $Destination)
    }
}

function Install-IfMissing {
    param([string]$Source, [string]$Destination)
    if (Test-Path -LiteralPath $Destination -PathType Leaf) {
        return
    }
    [System.IO.File]::Move($Source, $Destination)
    Write-Host ('[OK] Installed ' + [System.IO.Path]::GetFileName($Destination))
}

try {
    $arch = $env:PROCESSOR_ARCHITEW6432
    if (-not $arch) { $arch = $env:PROCESSOR_ARCHITECTURE }
    if ($arch -ne 'AMD64') {
        throw 'Automatic installation requires Windows 10/11 x64 (Intel/AMD). Install compatible executables manually on other architectures.'
    }
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $tmp = Join-Path $base ('.uhd_setup_' + [Guid]::NewGuid().ToString('N'))
    [void][System.IO.Directory]::CreateDirectory($tmp)

    $yt = Join-Path $base 'yt-dlp.exe'
    $ff = Join-Path $base 'ffmpeg.exe'
    $probe = Join-Path $base 'ffprobe.exe'

    if (-not (Test-Path -LiteralPath $yt -PathType Leaf)) {
        Write-Host '[DOWNLOAD] yt-dlp.exe'
        $ytRoot = 'https://github.com/yt-dlp/yt-dlp/releases/latest/download/'
        $ytFile = Join-Path $tmp 'yt-dlp.exe'
        Download-File ($ytRoot + 'yt-dlp.exe') $ytFile
        Install-IfMissing $ytFile $yt
    }

    if ((-not (Test-Path -LiteralPath $ff -PathType Leaf)) -or
        (-not (Test-Path -LiteralPath $probe -PathType Leaf))) {
        Write-Host '[DOWNLOAD] FFmpeg'
        $ffUrl = 'https://www.gyan.dev/ffmpeg/builds/ffmpeg-release-essentials.zip'
        $ffZip = Join-Path $tmp 'ffmpeg.zip'
        Download-File $ffUrl $ffZip
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        $archive = [System.IO.Compression.ZipFile]::OpenRead($ffZip)
        try {
            foreach ($name in @('ffmpeg.exe', 'ffprobe.exe')) {
                $destination = Join-Path $base $name
                if (Test-Path -LiteralPath $destination -PathType Leaf) {
                    continue
                }
                $pattern = '(?:^|/)bin/' + [regex]::Escape($name) + '$'
                $entries = @($archive.Entries | Where-Object { $_.FullName -match $pattern })
                if ($entries.Count -ne 1) {
                    throw ('Expected exactly one ' + $name + ' in the FFmpeg archive.')
                }
                $staged = Join-Path $tmp $name
                [System.IO.Compression.ZipFileExtensions]::ExtractToFile($entries[0], $staged, $false)
                if ((Get-Item -LiteralPath $staged).Length -le 0) {
                    throw ('Empty executable in FFmpeg archive: ' + $name)
                }
                Install-IfMissing $staged $destination
            }
        } finally {
            $archive.Dispose()
        }
    }

    foreach ($required in @($yt, $ff, $probe)) {
        if (-not (Test-Path -LiteralPath $required -PathType Leaf)) {
            throw ('Required file not found: ' + $required)
        }
    }
    Write-Host '[OK] INSTALL'
    exit 0
} catch {
    Write-Host ('[ERROR] Portable installer: ' + $_.Exception.Message) -ForegroundColor Red
    exit 1
} finally {
    if ($tmp -and (Test-Path -LiteralPath $tmp -PathType Container)) {
        Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
    }
}

# UHD_SUBTITLE_PAYLOAD
$ErrorActionPreference = 'Stop'
$work = $null

function Language-Rank {
    param([string]$Actual, [string]$Wanted)
    if (-not $Actual -or -not $Wanted) { return 99 }
    if ($Actual -ieq $Wanted) { return 0 }
    if ($Actual.StartsWith($Wanted + '-', [StringComparison]::OrdinalIgnoreCase)) { return 1 }
    if ($Wanted.StartsWith($Actual + '-', [StringComparison]::OrdinalIgnoreCase)) { return 2 }
    return 99
}

try {
    $desired = $env:SUBLANG.ToLowerInvariant()
    $work = Join-Path $env:UHD_DIR ('.uhd_subs_' + [Guid]::NewGuid().ToString('N'))
    [void][System.IO.Directory]::CreateDirectory($work)
    $infoPath = Join-Path $work 'metadata.json'
    $utf8 = [System.Text.UTF8Encoding]::new($false)
    [Console]::OutputEncoding = $utf8

    $common = @($env:BASEFLAGS -split '\s+' | Where-Object { $_ })
    $common += @('--encoding', 'utf-8', '--ffmpeg-location', $env:FFMPEG, '--ignore-no-formats-error')
    if ($env:AUTH) { $common += @('--cookies', $env:COOKIES) }
    $inspectArgs = $common + @('--simulate', '--dump-single-json', '--no-write-thumbnail',
        '--write-subs', '--write-auto-subs', '--sub-langs', 'all,-live_chat', '--', $env:URL)

    $ErrorActionPreference = 'Continue'
    $lines = @(& $env:YTDLP @inspectArgs)
    $inspectExit = $LASTEXITCODE
    $ErrorActionPreference = 'Stop'
    if ($inspectExit -ne 0 -or $lines.Count -eq 0) {
        throw ('Could not inspect YouTube subtitles. Exit code: ' + $inspectExit)
    }
    $jsonText = $lines -join [Environment]::NewLine
    [System.IO.File]::WriteAllText($infoPath, $jsonText, $utf8)

    Add-Type -AssemblyName System.Web.Extensions
    $serializer = New-Object System.Web.Script.Serialization.JavaScriptSerializer
    $serializer.MaxJsonLength = [int]::MaxValue
    $serializer.RecursionLimit = 256
    $info = $serializer.DeserializeObject($jsonText)
    if (-not $info -or -not $info['id']) { throw 'Invalid video metadata.' }

    $manual = $info['subtitles']
    $automatic = $info['automatic_captions']
    $manualKeys = @()
    if ($manual) {
        $manualKeys = @($manual.Keys | Where-Object {
            $_ -match '^[a-zA-Z][a-zA-Z0-9-]*$' -and $manual[$_] -and $_ -ne 'live_chat'
        } | Sort-Object)
    }
    if ($manualKeys.Count -eq 0) {
        throw 'No manual subtitles available. Automatic speech recognition is disabled.'
    }

    $original = [string]$info['language']
    if ($info['formats']) {
        $originalAudio = @($info['formats'] | Where-Object {
            $_['language'] -and $_['acodec'] -and $_['acodec'] -ne 'none' -and
            $_['format_note'] -match '(?i)\boriginal\b'
        } | Select-Object -First 1)
        if ($originalAudio.Count -gt 0) { $original = [string]$originalAudio[0]['language'] }
    }

    $selected = $null
    $translated = $false
    $manualMatches = @(foreach ($key in $manualKeys) {
        $rank = Language-Rank $key $desired
        if ($rank -lt 99) {
            [PSCustomObject]@{ Key=$key; Rank=$rank }
        }
    })
    if ($manualMatches.Count -gt 0) {
        $selected = ($manualMatches | Sort-Object Rank,Key | Select-Object -First 1).Key
    } elseif ($automatic) {
        $translationMatches = @(foreach ($source in $manualKeys) {
            $suffix = '-' + $source
            foreach ($key in $automatic.Keys) {
                if ($key -notmatch '^[a-zA-Z][a-zA-Z0-9-]*$' -or
                    -not $automatic[$key] -or
                    -not $key.EndsWith($suffix, [StringComparison]::OrdinalIgnoreCase)) { continue }
                $target = $key.Substring(0, $key.Length - $suffix.Length)
                if ((Language-Rank $target $desired) -lt 99) {
                    [PSCustomObject]@{
                        Key=$key; Rank=(Language-Rank $target $desired);
                        SourceRank=(Language-Rank $source $original)
                    }
                }
            }
        })
        if ($translationMatches.Count -gt 0) {
            $selected = ($translationMatches | Sort-Object Rank,SourceRank,Key | Select-Object -First 1).Key
            $translated = $true
        }
    }
    if (-not $selected) {
        throw ('No subtitles in ' + $desired + '. Manual tracks: ' + ($manualKeys -join ', '))
    }

    if ($translated) {
        Write-Host ('[TRACK] ' + $selected + ' (translated)')
        $subOptions = @('--no-write-subs', '--write-auto-subs', '--sleep-subtitles', '60')
    } else {
        Write-Host ('[TRACK] ' + $selected + ' (manual)')
        $subOptions = @('--write-subs', '--no-write-auto-subs')
    }
    $template = Join-Path $work '%(title)s.%(ext)s'
    $downloadArgs = $common + @('--skip-download', '--no-simulate', '--no-write-thumbnail') +
        $subOptions + @('--sub-langs', [regex]::Escape([string]$selected),
        '--sub-format', 'srt/vtt/ttml/best', '--convert-subs', 'srt',
        '-o', $template, '--load-info-json', $infoPath)

    $ErrorActionPreference = 'Continue'
    & $env:YTDLP @downloadArgs
    $downloadExit = $LASTEXITCODE
    $ErrorActionPreference = 'Stop'
    if ($downloadExit -ne 0) {
        throw ('Subtitle download failed. Exit code: ' + $downloadExit)
    }

    $files = @(Get-ChildItem -LiteralPath $work -File -Filter '*.srt' | Where-Object { $_.Length -gt 0 })
    if ($files.Count -ne 1) { throw 'No valid SRT file was created.' }

    $file = $files[0]
    if (-not (Select-String -LiteralPath $file.FullName -Pattern '\d{2,}:\d{2}:\d{2},\d{3}\s+-->' -Quiet)) {
        throw 'The downloaded SRT contains no valid subtitle cues.'
    }
    $destination = Join-Path $env:UHD_DIR $file.Name
    $n = 2
    while (Test-Path -LiteralPath $destination) {
        $destination = Join-Path $env:UHD_DIR ($file.BaseName + '_' + $n + '.srt')
        $n++
    }
    [System.IO.File]::Move($file.FullName, $destination)
    Write-Host ('[OK] ' + $destination)
    exit 0
} catch {
    Write-Host ('[ERROR] ' + $_.Exception.Message) -ForegroundColor Red
    exit 1
} finally {
    if ($work -and (Test-Path -LiteralPath $work -PathType Container)) {
        Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
    }
}
