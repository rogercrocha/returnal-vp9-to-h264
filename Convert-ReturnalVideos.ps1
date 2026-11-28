<#
.SYNOPSIS
    Converte no lugar os vídeos VP9 do Returnal (PC) para H.264, para reprodução suave.
    Converts Returnal (PC) VP9 videos to H.264 in place, for smooth playback.

.DESCRIPTION
    PT: Converte para H.264 os vídeos VP9 da pasta Content\Movies do jogo, direto na
        própria pasta. No início pergunta se os originais devem ser guardados em
        Content\Movies (original VP9) ou apagados. Para restaurar os originais a
        qualquer momento, use Steam > Propriedades > Arquivos instalados >
        Verificar integridade dos arquivos.
        Detecta a placa de vídeo e usa o encoder dela (AMD h264_amf, NVIDIA
        h264_nvenc ou Intel h264_qsv). Se ele falhar num arquivo, refaz aquele
        arquivo pelo processador (libx264).
    EN: Converts the VP9 videos in the game's Content\Movies folder to H.264, in place.
        At start it asks whether the originals should be kept in
        Content\Movies (original VP9) or deleted. To restore the originals at any
        time, use Steam > Properties > Installed Files > Verify integrity of game files.
        Detects the GPU and uses its encoder (AMD h264_amf, NVIDIA h264_nvenc or
        Intel h264_qsv). If it fails on a file, that file is redone on the CPU
        (libx264).
.PARAMETER KeepOriginals
    Guarda os originais sem perguntar / Keep the originals without asking.

.PARAMETER DeleteOriginals
    Apaga os originais sem perguntar / Delete the originals without asking.

.PARAMETER HideNames
    Oculta os nomes dos vídeos para evitar spoilers / Hide video names to avoid spoilers.

.PARAMETER ShowNames
    Mostra os nomes dos vídeos sem perguntar / Show video names without asking.

.PARAMETER Encoder
    auto (padrão / default), amd, nvidia, intel ou / or cpu.
#>

param(
    [switch]$KeepOriginals,
    [switch]$DeleteOriginals,
    [switch]$HideNames,
    [switch]$ShowNames,
    [ValidateSet("auto","amd","nvidia","intel","cpu")]
    [string]$Encoder = "auto"
)

# Caminho do jogo (Steam, instalação padrão) / Game path (Steam, default install)
$source = "C:\Program Files (x86)\Steam\steamapps\common\Returnal\Returnal\Content\Movies"
# Onde guardar os originais, se escolhido / Where originals are kept, if chosen
$backup = Join-Path (Split-Path $source -Parent) "Movies (original VP9)"
$tempSuffix = ".converting.mp4"
# Ao lado do script; no one-liner (sem arquivo), em Downloads / Next to the script; for the one-liner (no file), in Downloads
$logDir = if ($PSScriptRoot) { $PSScriptRoot } else { Join-Path $env:USERPROFILE "Downloads" }
$logFile = Join-Path $logDir "Convert-ReturnalVideos.log"

if ($KeepOriginals -and $DeleteOriginals) {
    Write-Host "Use either -KeepOriginals or -DeleteOriginals, not both." -ForegroundColor Red
    return
}
if ($HideNames -and $ShowNames) {
    Write-Host "Use either -HideNames or -ShowNames, not both." -ForegroundColor Red
    return
}

# Um log novo a cada execução / A fresh log on every run
# return em vez de exit: o one-liner não fecha a janela do usuário
# return instead of exit: the one-liner does not close the user's window
Start-Transcript -Path $logFile -Force | Out-Null
try {

    # Verifica o ffmpeg e oferece instalar / Check ffmpeg and offer to install it
    function Test-Ffmpeg {
        (Get-Command ffmpeg -ErrorAction SilentlyContinue) -and (Get-Command ffprobe -ErrorAction SilentlyContinue)
    }
    if (-not (Test-Ffmpeg)) {
        $manual = "Download it from https://www.gyan.dev/ffmpeg/builds/ and add its bin folder to PATH, or install it with:  winget install --id Gyan.FFmpeg -e --scope user"
        if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
            Write-Host "ffmpeg not found, and winget is not available to install it." -ForegroundColor Red
            Write-Host $manual -ForegroundColor Red
            return
        }
        if ([Console]::IsInputRedirected -or [Console]::IsOutputRedirected) {
            Write-Host "ffmpeg not found. $manual" -ForegroundColor Red
            return
        }
        Write-Host ""
        Write-Host "ffmpeg was not found on this PC." -ForegroundColor Yellow
        Write-Host ""
        Write-Host "What it is:"
        Write-Host "  ffmpeg is a free, open-source tool for converting audio and video. It is one of the"
        Write-Host "  most widely used programs of its kind, and many video players and editors are built on it."
        Write-Host ""
        Write-Host "Why it is needed:"
        Write-Host "  Windows has no built-in tool to convert videos from the command line. This script uses"
        Write-Host "  ffmpeg to read the game's VP9 videos and write them as H.264, using your GPU when possible."
        Write-Host ""
        Write-Host "Why it is safe to install:"
        Write-Host "  - It is installed with winget, the official Windows package manager from Microsoft."
        Write-Host "  - The package (Gyan.FFmpeg) is the Windows build from gyan.dev, the one linked from the"
        Write-Host "    official ffmpeg.org download page."
        Write-Host "  - winget checks the download against the package's published hash before installing."
        Write-Host "  - It goes only into your user profile: no administrator rights, no system changes,"
        Write-Host "    nothing running in the background."
        Write-Host "  - To remove it later:  winget uninstall --id Gyan.FFmpeg -e"
        Write-Host ""
        do {
            $answer = (Read-Host "Install ffmpeg now with winget? [y/n]").Trim().ToLower()
        } until ($answer -match '^(y|yes|s|sim|n|no|nao|não)$')
        if ($answer -notmatch '^(y|yes|s|sim)$') {
            Write-Host "ffmpeg is required. $manual" -ForegroundColor Red
            return
        }
        winget install --id Gyan.FFmpeg -e --scope user --accept-source-agreements --accept-package-agreements
        # Recarrega o PATH nesta janela / Reload PATH in this window
        $env:Path = [Environment]::GetEnvironmentVariable("Path","Machine") + ";" + [Environment]::GetEnvironmentVariable("Path","User") + ";" + (Join-Path $env:LOCALAPPDATA "Microsoft\WinGet\Links")
        if (-not (Test-Ffmpeg)) {
            Write-Host "ffmpeg installation failed or ffmpeg is still not on PATH." -ForegroundColor Red
            Write-Host "Open a new window and run the script again. If it still fails: $manual" -ForegroundColor Red
            return
        }
        Write-Host "ffmpeg installed." -ForegroundColor Green
    }
    if (-not (Test-Path $source)) {
        Write-Host "Game folder not found: $source" -ForegroundColor Red
        return
    }
    $probe = Join-Path $source ".write-test.tmp"
    try {
        New-Item -ItemType File -Path $probe -Force -ErrorAction Stop | Out-Null
        Remove-Item $probe -Force
    } catch {
        Write-Host "No write access to the game folder: $source" -ForegroundColor Red
        return
    }
    if (Get-Process -Name "Returnal*" -ErrorAction SilentlyContinue) {
        Write-Host "Close Returnal before running this script." -ForegroundColor Red
        return
    }

    # Remove sobras de uma rodada interrompida / Clean up leftovers from an interrupted run
    Get-ChildItem $source -Recurse -File -Filter "*$tempSuffix" | Remove-Item -Force

    $encoders = [ordered]@{
        nvidia = @{ Name = "NVIDIA GPU"; Args = @("-c:v","h264_nvenc","-preset","p5","-tune","hq","-rc","vbr","-cq","19","-b:v","0","-pix_fmt","yuv420p") }
        amd    = @{ Name = "AMD GPU";    Args = @("-c:v","h264_amf","-usage","transcoding","-quality","quality","-rc","cqp","-qp_i","18","-qp_p","20","-qp_b","22","-pix_fmt","nv12") }
        intel  = @{ Name = "Intel GPU";  Args = @("-c:v","h264_qsv","-preset","medium","-global_quality","20","-pix_fmt","nv12") }
        cpu    = @{ Name = "CPU";        Args = @("-c:v","libx264","-preset","veryfast","-crf","18","-pix_fmt","yuv420p") }
    }

    function Test-Encoder($key) {
        $a = $encoders[$key].Args
        ffmpeg -hide_banner -loglevel quiet -f lavfi -i "color=black:s=1280x720:r=30:d=0.5" @a -f null - 2>$null
        return ($LASTEXITCODE -eq 0)
    }

    function Get-Duration($file) {
        $d = ffprobe -v error -show_entries format=duration -of csv=p=0 $file
        if ($d -and $d -ne "N/A") { [double]::Parse($d, [Globalization.CultureInfo]::InvariantCulture) } else { 0 }
    }
    function Get-Codec($file) {
        ffprobe -v error -select_streams v:0 -show_entries stream=codec_name -of csv=p=0 $file
    }

    # Escolhe o encoder / Pick the encoder
    if ($Encoder -eq "auto") {
        $gpus = @(Get-CimInstance Win32_VideoController -ErrorAction SilentlyContinue | ForEach-Object { "$($_.Name) $($_.AdapterCompatibility)" })
        $found = @()
        if ($gpus -match "NVIDIA") { $found += "nvidia" }
        if ($gpus -match "AMD|ATI|Radeon|Advanced Micro Devices") { $found += "amd" }
        if ($gpus -match "Intel") { $found += "intel" }
        Write-Host "GPUs: $($gpus -join '; ')"
        $Encoder = "cpu"
        foreach ($k in $found) {
            if (Test-Encoder $k) { $Encoder = $k; break }
            Write-Host "$($encoders[$k].Name) encoder not available, trying next option." -ForegroundColor Yellow
        }
    } elseif ($Encoder -ne "cpu" -and -not (Test-Encoder $Encoder)) {
        Write-Host "$($encoders[$Encoder].Name) encoder not available, using CPU." -ForegroundColor Yellow
        $Encoder = "cpu"
    }
    $gpuArgs = $encoders[$Encoder].Args
    $cpuArgs = $encoders["cpu"].Args
    Write-Host "Encoder: $($encoders[$Encoder].Name)" -ForegroundColor Cyan

    $files = @(Get-ChildItem $source -Recurse -File -Include *.mp4 | Where-Object { (Get-Codec $_.FullName) -eq "vp9" })
    $total = $files.Count
    if ($total -eq 0) {
        Write-Host "No VP9 videos found. Nothing to do." -ForegroundColor Green
        return
    }

    Write-Host "$total VP9 videos will be converted to H.264 in place."
    Write-Host "Originals can always be restored with Steam > Properties > Installed Files > Verify integrity of game files."
    if ($KeepOriginals) {
        $keep = $true
    } elseif ($DeleteOriginals) {
        $keep = $false
    } elseif ([Console]::IsInputRedirected -or [Console]::IsOutputRedirected) {
        Write-Host "Cannot ask about the originals because input or output is redirected." -ForegroundColor Red
        Write-Host "Run the script directly, or pass -KeepOriginals or -DeleteOriginals." -ForegroundColor Red
        return
    } else {
        do {
            $answer = (Read-Host "Keep the original VP9 files in '$backup'? [y/n]").Trim().ToLower()
        } until ($answer -match '^(y|yes|s|sim|n|no|nao|não)$')
        $keep = $answer -match '^(y|yes|s|sim)$'
    }

    # Nomes podem dar spoilers / File names may contain spoilers
    if ($HideNames) {
        $hide = $true
    } elseif ($ShowNames) {
        $hide = $false
    } elseif ([Console]::IsInputRedirected -or [Console]::IsOutputRedirected) {
        $hide = $true
    } else {
        do {
            $answer = (Read-Host "Video file names may contain spoilers. Hide them in the output and log? [y/n]").Trim().ToLower()
        } until ($answer -match '^(y|yes|s|sim|n|no|nao|não)$')
        $hide = $answer -match '^(y|yes|s|sim)$'
    }

    if ($keep) { Write-Host "Originals will be kept." } else { Write-Host "Originals will be deleted after each successful conversion." }

    $common = @("-colorspace","bt709","-color_primaries","bt709","-color_trc","bt709",
                "-c:a","aac","-b:a","192k","-movflags","+faststart")
    $i = 0; $ok = 0; $failed = 0

    foreach ($f in $files) {
        $i++
        $label = if ($hide) { "video $i" } else { $f.Name }
        $temp = Join-Path $f.DirectoryName ($f.BaseName + $tempSuffix)
        $sourceDuration = Get-Duration $f.FullName

        $width = [int](ffprobe -v error -select_streams v:0 -show_entries stream=width -of csv=p=0 $f.FullName)

        if ($Encoder -ne "cpu" -and $width -gt 4096) {
            # Encoders H.264 de GPU costumam parar em 4096 px / GPU H.264 encoders usually stop at 4096 px
            Write-Host "[$i/$total] $label (wider than 4096 px, using CPU)" -ForegroundColor Yellow
            ffmpeg -hide_banner -loglevel error -stats -y -i $f.FullName -map 0:v:0 -map 0:a? @cpuArgs @common $temp
        } else {
            Write-Host "[$i/$total] $label ($($encoders[$Encoder].Name))" -ForegroundColor Cyan
            # GPU com loglevel fatal: uma falha esperada não polui a saída / fatal loglevel: an expected failure stays quiet
            $level = if ($Encoder -eq "cpu") { "error" } else { "fatal" }
            ffmpeg -hide_banner -loglevel $level -stats -y -i $f.FullName -map 0:v:0 -map 0:a? @gpuArgs @common $temp

            if ($LASTEXITCODE -ne 0 -and $Encoder -ne "cpu") {
                Write-Host "[$i/$total] $label (GPU encoder failed, using CPU)" -ForegroundColor Yellow
                ffmpeg -hide_banner -loglevel error -stats -y -i $f.FullName -map 0:v:0 -map 0:a? @cpuArgs @common $temp
            }
        }

        if ($LASTEXITCODE -ne 0 -or (Get-Codec $temp) -ne "h264" -or [math]::Abs((Get-Duration $temp) - $sourceDuration) -gt 1) {
            Remove-Item $temp -Force -ErrorAction SilentlyContinue
            Write-Host "[$i/$total] $label conversion FAILED, original kept" -ForegroundColor Red
            $failed++
            continue
        }

        try {
            if ($keep) {
                $rel = $f.DirectoryName.Substring($source.Length).TrimStart("\")
                $backupDir = Join-Path $backup $rel
                New-Item -ItemType Directory -Force -Path $backupDir | Out-Null
                $backupFile = Join-Path $backupDir $f.Name
                Move-Item $f.FullName $backupFile -Force -ErrorAction Stop
                try {
                    Move-Item $temp $f.FullName -ErrorAction Stop
                } catch {
                    Move-Item $backupFile $f.FullName -Force
                    throw
                }
            } else {
                Move-Item $temp $f.FullName -Force -ErrorAction Stop
            }
            $ok++
        } catch {
            Remove-Item $temp -Force -ErrorAction SilentlyContinue
            Write-Host "[$i/$total] $label replace FAILED, original kept" -ForegroundColor Red
            $failed++
        }
    }

    Write-Host "Done: $ok converted, $failed failed." -ForegroundColor Green
    if ($keep) { Write-Host "Originals: $backup" }
    Write-Host "Log: $logFile"
} finally {
    Stop-Transcript | Out-Null
}
