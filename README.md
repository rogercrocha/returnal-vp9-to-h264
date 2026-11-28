# Returnal VP9 → H.264

[Português](#português) | [English](#english)

## Português

Script PowerShell que converte os vídeos VP9 do Returnal (PC) para H.264, direto na pasta do jogo.

Os vídeos do jogo (cinemáticas, tutoriais, logos) ficam em `Content\Movies` e quase todos estão em VP9, a maioria em 4K. Sem decodificação VP9 por hardware, a reprodução trava. Em H.264 ela fica suave. O próprio jogo já usa vídeos H.264 (os `.m4v`), então ele aceita o formato.

### O que o script faz

* Procura os vídeos `.mp4` em VP9 na pasta do jogo. Os `.m4v`, que já são H.264, ficam de fora.
* No início pergunta se você quer guardar os originais. Se sim, eles vão para `Content\Movies (original VP9)`. Se não, cada original é apagado assim que a versão convertida fica pronta.
* Converte cada vídeo para MP4 H.264 com áudio AAC, na própria pasta, e confere o resultado (codec e duração) antes de colocá-lo no lugar do original. Se algo falhar, o original fica onde estava.
* Detecta a placa de vídeo e usa o encoder dela: AMD (`h264_amf`), NVIDIA (`h264_nvenc`) ou Intel (`h264_qsv`). Antes de começar, testa se o encoder funciona; se nenhum funcionar, usa o processador (`libx264`).
* Vídeos com mais de 4096 px de largura (os logos ultrawide de 5120 px) vão direto para o processador, porque muitas placas só codificam H.264 até essa largura. Se a placa recusar algum outro arquivo, ele é refeito pelo processador.
* Os nomes dos arquivos podem dar spoilers da história. No início o script pergunta se deve ocultá-los; se sim, mostra só "video 1", "video 2" e assim por diante, na tela e no log.
* Pode ser interrompido e rodado de novo: os vídeos já convertidos não são mais VP9 e ficam de fora.

### Requisitos

* Windows com PowerShell 5.1 ou mais recente. Não precisa de administrador: a Steam libera a pasta dela para o usuário. O script testa isso antes de começar e avisa se não conseguir gravar.
* Returnal instalado pela Steam no caminho padrão e fechado durante a conversão. Se instalou em outro lugar, edite `$source` no começo do script.
* ffmpeg, programa livre e de código aberto para converter áudio e vídeo. Se ele não estiver instalado, o script explica o que é, por que é necessário e por que a instalação é segura, e oferece instalar pelo winget (o gerenciador de pacotes oficial do Windows), sem administrador. Depois continua na mesma janela. Para instalar antes, manualmente:

  ```powershell
  winget install --id Gyan.FFmpeg -e --scope user
  ```

### Como usar

Há três jeitos de rodar. Em todos, o PowerShell normal basta, sem administrador.

#### 1. Baixar o ZIP e dar dois cliques

1. Baixe [o ZIP do repositório](https://github.com/rogercrocha/returnal-vp9-to-h264/archive/refs/heads/main.zip) e extraia.
2. Dê dois cliques em `Convert-ReturnalVideos.bat`. A janela fica aberta no final para você ler o resultado.

Se o Windows mostrar "O Windows protegeu o computador", clique em "Mais informações" > "Executar assim mesmo", ou antes de abrir clique com o botão direito no `.bat` > Propriedades > marque "Desbloquear".

#### 2. Baixar e rodar pelo PowerShell

```powershell
$d = "$env:USERPROFILE\Downloads\returnal-vp9-to-h264"
Invoke-WebRequest https://github.com/rogercrocha/returnal-vp9-to-h264/archive/refs/heads/main.zip -OutFile "$d.zip"
Expand-Archive "$d.zip" -DestinationPath $d -Force
Get-ChildItem $d -Recurse -File | Unblock-File
& "$d\returnal-vp9-to-h264-main\Convert-ReturnalVideos.bat"
```

Isso baixa o ZIP para a pasta Downloads, extrai, desbloqueia os arquivos e abre o `.bat`.

#### 3. One-liner, sem baixar nada

```powershell
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/rogercrocha/returnal-vp9-to-h264/main/Convert-ReturnalVideos.ps1).TrimStart([char]0xFEFF)))
```

O script roda direto da memória, e o log vai para a pasta Downloads. Como todo one-liner, ele executa código da internet: se preferir, [leia o script](https://raw.githubusercontent.com/rogercrocha/returnal-vp9-to-h264/main/Convert-ReturnalVideos.ps1) antes.

#### Opções

Para pular as perguntas, use `-KeepOriginals` (guarda os originais) ou `-DeleteOriginals` (apaga), e `-HideNames` ou `-ShowNames`. Para forçar um encoder, `-Encoder amd`, `nvidia`, `intel` ou `cpu`. As opções funcionam nos três jeitos:

```powershell
.\Convert-ReturnalVideos.bat -DeleteOriginals -HideNames
powershell -ExecutionPolicy Bypass -File .\Convert-ReturnalVideos.ps1 -DeleteOriginals -HideNames
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/rogercrocha/returnal-vp9-to-h264/main/Convert-ReturnalVideos.ps1).TrimStart([char]0xFEFF))) -DeleteOriginals -HideNames
```

O registro da última execução fica em `Convert-ReturnalVideos.log`, ao lado do script (no one-liner, na pasta Downloads).

### Restaurar os originais

Na Steam: clique com o botão direito no Returnal > Propriedades > Arquivos instalados > Verificar integridade dos arquivos. A Steam baixa os vídeos VP9 de novo. Atualizações do jogo também trazem os originais de volta; nesse caso, basta rodar o script outra vez.

### Escolher o encoder

Com mais de uma placa, a ordem de preferência é NVIDIA, AMD e Intel. Para forçar uma delas, use `-Encoder amd`, `-Encoder nvidia`, `-Encoder intel` ou `-Encoder cpu`.

## English

PowerShell script that converts Returnal (PC) VP9 videos to H.264, in place in the game folder.

The game's videos (cinematics, tutorials, logos) live in `Content\Movies` and almost all of them are VP9, mostly 4K. Without hardware VP9 decoding, playback stutters. As H.264 it plays smoothly. The game already ships H.264 videos (the `.m4v` files), so it accepts the format.

### What it does

* Finds the VP9 `.mp4` videos in the game folder. The `.m4v` files are already H.264 and are skipped.
* At start it asks whether to keep the originals. If yes, they go to `Content\Movies (original VP9)`. If no, each original is deleted as soon as its converted version is ready.
* Converts each video to MP4 H.264 with AAC audio, in the same folder, and checks the result (codec and duration) before putting it in place of the original. If anything fails, the original stays where it was.
* Detects the GPU and uses its encoder: AMD (`h264_amf`), NVIDIA (`h264_nvenc`) or Intel (`h264_qsv`). It tests the encoder before starting; if none works, it uses the CPU (`libx264`).
* Videos wider than 4096 px (the 5120 px ultrawide logos) go straight to the CPU, since many GPUs only encode H.264 up to that width. If the GPU rejects any other file, it is redone on the CPU.
* File names may spoil the story. At start the script asks whether to hide them; if so, it shows only "video 1", "video 2" and so on, on screen and in the log.
* Can be stopped and run again: converted videos are no longer VP9 and are skipped.

### Requirements

* Windows with PowerShell 5.1 or later. No administrator needed: Steam grants users write access to its folder. The script checks this first and warns if it cannot write.
* Returnal installed through Steam in the default location and closed while converting. If it is elsewhere, edit `$source` at the top of the script.
* ffmpeg, a free, open-source tool for converting audio and video. If it is missing, the script explains what it is, why it is needed and why installing it is safe, and offers to install it with winget (the official Windows package manager), without administrator rights. Then it continues in the same window. To install it beforehand:

  ```powershell
  winget install --id Gyan.FFmpeg -e --scope user
  ```

### Usage

There are three ways to run it. In all of them a regular PowerShell is enough, no administrator needed.

#### 1. Download the ZIP and double-click

1. Download [the repository ZIP](https://github.com/rogercrocha/returnal-vp9-to-h264/archive/refs/heads/main.zip) and extract it.
2. Double-click `Convert-ReturnalVideos.bat`. The window stays open at the end so you can read the result.

If Windows shows "Windows protected your PC", click "More info" > "Run anyway", or before opening it right-click the `.bat` > Properties > check "Unblock".

#### 2. Download and run from PowerShell

```powershell
$d = "$env:USERPROFILE\Downloads\returnal-vp9-to-h264"
Invoke-WebRequest https://github.com/rogercrocha/returnal-vp9-to-h264/archive/refs/heads/main.zip -OutFile "$d.zip"
Expand-Archive "$d.zip" -DestinationPath $d -Force
Get-ChildItem $d -Recurse -File | Unblock-File
& "$d\returnal-vp9-to-h264-main\Convert-ReturnalVideos.bat"
```

This downloads the ZIP to your Downloads folder, extracts it, unblocks the files and opens the `.bat`.

#### 3. One-liner, nothing to download

```powershell
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/rogercrocha/returnal-vp9-to-h264/main/Convert-ReturnalVideos.ps1).TrimStart([char]0xFEFF)))
```

The script runs straight from memory, and the log goes to your Downloads folder. Like any one-liner, it runs code from the internet: [read the script](https://raw.githubusercontent.com/rogercrocha/returnal-vp9-to-h264/main/Convert-ReturnalVideos.ps1) first if you prefer.

#### Options

To skip the questions, pass `-KeepOriginals` or `-DeleteOriginals`, and `-HideNames` or `-ShowNames`. To force an encoder, `-Encoder amd`, `nvidia`, `intel` or `cpu`. Options work with all three ways:

```powershell
.\Convert-ReturnalVideos.bat -DeleteOriginals -HideNames
powershell -ExecutionPolicy Bypass -File .\Convert-ReturnalVideos.ps1 -DeleteOriginals -HideNames
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/rogercrocha/returnal-vp9-to-h264/main/Convert-ReturnalVideos.ps1).TrimStart([char]0xFEFF))) -DeleteOriginals -HideNames
```

A log of the last run is written to `Convert-ReturnalVideos.log`, next to the script (for the one-liner, in your Downloads folder).

### Restoring the originals

In Steam: right-click Returnal > Properties > Installed Files > Verify integrity of game files. Steam downloads the VP9 videos again. Game updates also bring the originals back; just run the script again.

### Choosing the encoder

With more than one GPU, the preference order is NVIDIA, AMD, Intel. To force one, pass `-Encoder amd`, `-Encoder nvidia`, `-Encoder intel` or `-Encoder cpu`.

## License

MIT
