function Wait-KokoroSpeech
{
    <#
        .SYNOPSIS
            Waits until KokoroSharp has finished speaking.

        .DESCRIPTION
            Waits for the audio to be made, then played. KokoroSharp never marks audio as finished if the device
            playing it goes away, so once it's all made, this waits no longer than it should take to play, plus a
            margin, then warns.

        .EXAMPLE
            Wait-KokoroSpeech -Handle $engine.SpeakFast('Hello', $voice, $config)

            #### DESCRIPTION
            Returns once Hello has been spoken. Returns nothing.

        .NOTES
            Author: adrian.andersson
    #>

    [CmdletBinding()]
    PARAM(
        #What KokoroSharp's SpeakFast returned
        [Parameter(Mandatory)]
        [object]$Handle,
        #Seconds to allow beyond the length of the audio, for starting the device
        [double]$MarginSeconds = 15
    )
    begin{
        #Return the script name when running verbose, makes it tidier
        write-verbose "===========Executing $($MyInvocation.InvocationName)==========="
        #Return the sent variables when running debug
        Write-Debug "BoundParams: $($MyInvocation.BoundParameters|Out-String)"
    }
    process{
        write-verbose 'Waiting for the audio to be made'
        while(!$Handle.Job.isDone){ Start-Sleep -Milliseconds 20 }

        $samplesPerSecond = 24000
        $samples = ($Handle.ReadyPlaybackHandles | ForEach-Object { $_.Samples.Count } | Measure-Object -Sum).Sum
        #Each piece can be followed by a pause, and an effect's echoes
        $secondsAfterEach = 2
        $extra = $Handle.ReadyPlaybackHandles.Count * $secondsAfterEach
        $limit = [timespan]::FromSeconds($samples / $samplesPerSecond + $extra + $MarginSeconds)
        write-verbose "Waiting up to $limit for it to play"
        $timer = [System.Diagnostics.Stopwatch]::StartNew()
        while($Handle.ReadyPlaybackHandles | Where-Object { "$($_.State)" -notin 'Completed', 'Aborted' })
        {
            if($timer.Elapsed -gt $limit)
            {
                Write-Warning 'The speech should have finished by now, so the audio device may have been disconnected. Not waiting any longer'
                return
            }
            Start-Sleep -Milliseconds 20
        }
    }
}
