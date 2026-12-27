# pskokoro

Text to speech in PowerShell, using [KokoroSharp](https://github.com/Lyrcaxis/KokoroSharp) to run the [Kokoro](https://huggingface.co/hexgrad/Kokoro-82M) model on your own machine. It has 28 American and British English voices, and needs PowerShell 7.6 or newer.

This is a proof of concept. It has been tried on Windows x64. The installer also covers Linux and macOS, which haven't been tried.

## Set up

KokoroSharp, the voices and the model are about 430 MB, so they aren't in git. Download them into `kokoro/`, then build the module and import it:

```powershell
./scripts/Install-Kokoro.ps1
Invoke-MFBuildPreRelease -Import
```

The module looks for a `kokoro` folder beside itself, then in each folder above. To use it from anywhere else, set `$env:PSKOKORO_PATH` to the folder.

## Use

```powershell
Invoke-KokoroSpeech 'Hello from PowerShell.'
Invoke-KokoroSpeech 'Hello from London.' -Voice bf_emma -Speed 1.1

Get-KokoroVoice -Accent British
Set-KokoroVoice bm_george  # The default is af_aoede

Export-KokoroSpeech 'Welcome to the show.' -Path ./welcome.wav
```

To hear every voice:

```powershell
Get-KokoroVoice | ForEach-Object { Invoke-KokoroSpeech "Hello, I'm $($_.Speaker)." -Voice $_.Name }
```

| Accent | Female | Male |
| --- | --- | --- |
| American | alloy, aoede, bella, heart, jessica, kore, nicole, nova, river, sarah, sky | adam, echo, eric, fenrir, liam, michael, onyx, puck, santa |
| British | alice, emma, isabella, lily | daniel, fable, george, lewis |

### Effects

`-Effect` works on both `Invoke-KokoroSpeech` and `Export-KokoroSpeech`:

```powershell
Invoke-KokoroSpeech 'Greetings, program. End of line.' -Voice fenrir -Effect Mcp
```

| Effect | Sounds |
| --- | --- |
| `Program` | Lightly digital, with short metallic echoes |
| `Ring` | Buzzing, like an old-school robot |
| `Grid` | Musical, with a synthesiser chord speaking along |
| `Mcp` | Deep and almost all synthesiser |

### If the first words are missing

Wireless headphones and HDMI screens sleep when nothing is playing, and can miss the start while they wake. `Invoke-KokoroSpeech` plays 1.5 seconds of silence first to allow for that, then keeps them awake for two minutes, so anything else you say starts sooner. If yours needs longer, raise it:

```powershell
Invoke-KokoroSpeech 'Hello from PowerShell.' -LeadInSeconds 3
```

## Licences

KokoroSharp is MIT. The Kokoro model, its voices and MisakiSharp, which works out pronunciation, are Apache 2.0.
