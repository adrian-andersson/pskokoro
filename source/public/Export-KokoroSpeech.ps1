function Export-KokoroSpeech
{
    <#
        .SYNOPSIS
            Saves spoken text to a WAV file.

        .DESCRIPTION
            Makes one WAV file, 24 kHz, 16-bit and mono, from all the text it's given, without playing it. Needs no
            audio device.

        .EXAMPLE
            Export-KokoroSpeech 'Welcome to the show.' -Path ./welcome.wav -Voice bm_george

            #### DESCRIPTION
            Saves the text, spoken by George, to welcome.wav.

            #### OUTPUT
            The file, as Get-Item returns it.

        .EXAMPLE
            Get-Content ./chapter1.txt | Export-KokoroSpeech -Path ./chapter1.wav -Force

            #### DESCRIPTION
            Reads a whole text file into one WAV file, replacing it if it's there.

            #### OUTPUT
            The file, as Get-Item returns it.

        .EXAMPLE
            Export-KokoroSpeech 'Greetings, program.' -Path ./greeting.wav -Effect Grid

            #### DESCRIPTION
            Saves the text with a synthesiser chord speaking it.

            #### OUTPUT
            The file, as Get-Item returns it.

        .NOTES
            Author: adrian.andersson
    #>

    [CmdletBinding(SupportsShouldProcess)]
    [OutputType([System.IO.FileInfo])]
    PARAM(
        #The text to speak. Text from the pipeline is joined, one line each
        [Parameter(Mandatory, Position = 0, ValueFromPipeline)]
        [AllowEmptyString()]
        [string]$Text,
        #The WAV file to write. Its folder must exist
        [Parameter(Mandatory, Position = 1)]
        [string]$Path,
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
        #Replace the file if it's there
        [switch]$Force
    )
    begin{
        #Return the script name when running verbose, makes it tidier
        write-verbose "===========Executing $($MyInvocation.InvocationName)==========="
        #Return the sent variables when running debug
        Write-Debug "BoundParams: $($MyInvocation.BoundParameters|Out-String)"
        #.NET has its own current folder, so it needs the full path
        $fullPath = $PSCmdlet.GetUnresolvedProviderPathFromPSPath($Path)
        if((Test-Path -LiteralPath $fullPath) -and !$Force)
        {
            throw "$fullPath already exists. Use -Force to replace it"
        }
        $lines = [System.Collections.Generic.List[string]]::new()
    }
    process{
        $lines.Add($Text)
    }
    end{
        #KokoroSharp throws on emoji, and anything else outside Unicode's first 65,536 characters
        $allText = ($lines -join "`n") -replace '[\uD800-\uDFFF]', ' '
        if([string]::IsNullOrWhiteSpace($allText))
        {
            throw 'There is no text to speak'
        }
        if(!$PSCmdlet.ShouldProcess($fullPath, 'Save speech')){ return }

        $voiceData = Get-KokoroVoiceData -Name $Voice
        $engine = Get-KokoroEngine -Type Wave
        #The default cuts the first segment short so playback starts sooner, which only costs quality in a file
        $segments = [KokoroSharp.Processing.DefaultSegmentationConfig]::new()
        $segments.MaxFirstSegmentLength = 510
        $config = [KokoroSharp.Processing.KokoroTTSPipelineConfig]::new($segments)
        $config.Speed = $Speed

        write-verbose "Making speech from $($allText.Length) characters as $($voiceData.Name)"
        $audio = $engine.Synthesize($allText, $voiceData, $config)
        if($Effect -ne 'None')
        {
            write-verbose "Applying the $Effect effect"
            Import-KokoroEffect
            $audio = [Pskokoro.KokoroEffect]::Apply($audio, $Effect)
        }
        [KokoroSharp.KokoroWavSynthesizer]::SaveAudioToFile($audio, $fullPath)
        Get-Item -LiteralPath $fullPath
    }
}
