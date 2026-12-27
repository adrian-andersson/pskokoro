function Invoke-KokoroSpeech
{
    <#
        .SYNOPSIS
            Speaks text through the speakers.

        .DESCRIPTION
            Speaks each piece of text in turn, and returns once it's been spoken. Ctrl+C stops it. The first call in
            a session loads the model, which takes a second or two. After that, any voice starts quickly.

            Wireless headphones and HDMI screens can miss the first words while they wake up, so it plays a short
            silence first, and keeps them awake for two minutes after. Change how long with -LeadInSeconds.

        .EXAMPLE
            Invoke-KokoroSpeech 'The build has finished.'

            #### DESCRIPTION
            Speaks with the default voice, which Set-KokoroVoice changes.

            #### OUTPUT
            Nothing. It plays through the speakers.

        .EXAMPLE
            Get-Content ./notes.txt | Invoke-KokoroSpeech -Voice bf_emma -Speed 1.2

            #### DESCRIPTION
            Reads a file aloud, a line at a time, in a British voice and a little faster than usual.

            #### OUTPUT
            Nothing. It plays through the speakers.

        .EXAMPLE
            Invoke-KokoroSpeech 'End of line.' -Voice fenrir -Effect Mcp

            #### DESCRIPTION
            Speaks like the Master Control Program.

            #### OUTPUT
            Nothing. It plays through the speakers.

        .NOTES
            Author: adrian.andersson
    #>

    [CmdletBinding()]
    PARAM(
        #The text to speak. Blank lines are skipped
        [Parameter(Mandatory, Position = 0, ValueFromPipeline)]
        [AllowEmptyString()]
        [string]$Text,
        #The voice's name, such as bf_emma, or its speaker's, such as emma. The session's default without it
        [ArgumentCompleter({
            #The third argument is the word being completed
            (Get-KokoroVoice -Name "$($args[2])*").Name
        })]
        [string]$Voice,
        #How fast to speak, where 1 is normal
        [ValidateRange(0.5, 2.0)]
        [double]$Speed = 1,
        #A sound effect. Program is lightly digital, Ring buzzes, Grid is a synthesiser chord, and Mcp is deep and synthetic
        [ValidateSet('None', 'Program', 'Ring', 'Grid', 'Mcp')]
        [string]$Effect = 'None',
        #How long to give a sleeping audio device to wake up. Raise it if the first words are missing, or use 0 for none
        [ValidateRange(0, 10)]
        [double]$LeadInSeconds = 1.5
    )
    begin{
        #Return the script name when running verbose, makes it tidier
        write-verbose "===========Executing $($MyInvocation.InvocationName)==========="
        #Return the sent variables when running debug
        Write-Debug "BoundParams: $($MyInvocation.BoundParameters|Out-String)"
        $voiceData = Get-KokoroVoiceData -Name $Voice
        #Without a device, KokoroSharp fails on a background thread, which would end the whole PowerShell process
        if($IsWindows -and [NAudio.Wave.WaveInterop]::waveOutGetNumDevs() -eq 0)
        {
            throw 'There is no audio device to play speech on. Export-KokoroSpeech can save it to a file instead'
        }
        #Before the engine, so the time the model takes to load counts towards waking the device
        $readyAt = Start-KokoroAudioDevice -Seconds $LeadInSeconds
        $engine = Get-KokoroEngine -Type Speech
        $script:kokoroEffectPlayer.Effect = $Effect
        #The player holds the speech until then, so making it overlaps with the device waking up
        $script:kokoroEffectPlayer.ReadyAt = $readyAt
        $config = [KokoroSharp.Processing.KokoroTTSPipelineConfig]::new()
        $config.Speed = $Speed
    }
    process{
        #KokoroSharp throws on emoji, and anything else outside Unicode's first 65,536 characters
        $Text = $Text -replace '[\uD800-\uDFFF]', ' '
        if([string]::IsNullOrWhiteSpace($Text))
        {
            write-verbose 'Skipping blank text'
            return
        }
        write-verbose "Speaking $($Text.Length) characters as $($voiceData.Name)"
        try
        {
            Wait-KokoroSpeech -Handle $engine.SpeakFast($Text, $voiceData, $config)
        }
        finally
        {
            #Ctrl+C lands here too, and the audio would otherwise carry on without us
            $engine.StopPlayback()
        }
    }
}
