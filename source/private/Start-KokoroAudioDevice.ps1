function Start-KokoroAudioDevice
{
    <#
        .SYNOPSIS
            Wakes the audio device with silence, so it doesn't miss the start of the speech.

        .DESCRIPTION
            Wireless headphones and HDMI screens often sleep when nothing is playing, and lose the first second or
            so of sound while they wake. This starts playing silence in the background and returns at once, with the
            time the device should be ready. The silence runs on for 10 seconds after that, to cover the time it
            takes to make the speech. Plays nothing when the device was in use within the last few seconds.

        .EXAMPLE
            Start-KokoroAudioDevice -Seconds 1.5

            #### DESCRIPTION
            Starts waking the device.

            #### OUTPUT
            The time to start speaking, 1.5 seconds from now.

        .NOTES
            Author: adrian.andersson
    #>

    [CmdletBinding(SupportsShouldProcess)]
    [OutputType([datetime])]
    PARAM(
        #How long the device needs to wake up
        [Parameter(Mandatory)]
        [double]$Seconds
    )
    begin{
        #Return the script name when running verbose, makes it tidier
        write-verbose "===========Executing $($MyInvocation.InvocationName)==========="
        #Return the sent variables when running debug
        Write-Debug "BoundParams: $($MyInvocation.BoundParameters|Out-String)"
    }
    process{
        $now = Get-Date
        if($Seconds -le 0 -or ($script:kokoroAwakeUntil -and $now -lt $script:kokoroAwakeUntil))
        {
            write-verbose 'Not waking the audio device, as it was just in use or no lead-in was asked for'
            return $now
        }

        if($PSCmdlet.ShouldProcess('The audio device', 'Play silence'))
        {
            write-verbose "Waking the audio device with $Seconds seconds of silence"
            if(!$script:kokoroSilence){ $script:kokoroSilence = [KokoroSharp.KokoroPlayback]::new() }
            $samplesPerSecond = 24000
            $script:kokoroSilence.Enqueue([float[]]::new([int](($Seconds + 10) * $samplesPerSecond)))
        }
        $now.AddSeconds($Seconds)
    }
}
