function Get-KokoroEngine
{
    <#
        .SYNOPSIS
            Gets the KokoroSharp engine that speaks, or the one that makes WAV audio.

        .DESCRIPTION
            Loads the model the first time each engine is asked for, which takes a second or two, and keeps it for
            the rest of the session. They're separate as KokoroSharp has one class that plays audio as it's made,
            and another that returns it.

        .EXAMPLE
            Get-KokoroEngine -Type Speech

            #### DESCRIPTION
            Gets the engine that plays audio.

            #### OUTPUT
            A KokoroSharp.KokoroTTS.

        .NOTES
            Author: adrian.andersson
    #>

    [CmdletBinding()]
    PARAM(
        #Speech plays through the speakers. Wave returns the audio
        [Parameter(Mandatory)]
        [ValidateSet('Speech', 'Wave')]
        [string]$Type
    )
    begin{
        #Return the script name when running verbose, makes it tidier
        write-verbose "===========Executing $($MyInvocation.InvocationName)==========="
        #Return the sent variables when running debug
        Write-Debug "BoundParams: $($MyInvocation.BoundParameters|Out-String)"
    }
    process{
        if(!$script:kokoroEngines){ $script:kokoroEngines = @{} }
        if(!$script:kokoroEngines[$Type])
        {
            Import-KokoroLibrary
            $model = Join-Path -Path (Get-KokoroFolder) -ChildPath 'models' -AdditionalChildPath 'kokoro.onnx'
            if(!(Test-Path -LiteralPath $model))
            {
                throw "The Kokoro model isn't at $model. Run scripts/Install-Kokoro.ps1 to download it"
            }

            write-verbose "Loading the $Type engine from $model"
            $script:kokoroEngines[$Type] = if($Type -eq 'Speech')
            {
                Import-KokoroEffect
                #KokoroSharp takes a custom player only as an engine is made. Cleared after, so nothing else shares it
                $script:kokoroEffectPlayer = [Pskokoro.KokoroEffectPlayer]::new()
                [KokoroSharp.Utilities.CrossPlatformHelper]::CustomAudioPlayer = $script:kokoroEffectPlayer
                try
                {
                    [KokoroSharp.KokoroTTS]::LoadModel($model)
                }
                finally
                {
                    [KokoroSharp.Utilities.CrossPlatformHelper]::CustomAudioPlayer = $null
                }
            }
            else
            {
                [KokoroSharp.KokoroWavSynthesizer]::LoadModel($model)
            }
        }
        $script:kokoroEngines[$Type]
    }
}
