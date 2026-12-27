function Start-KokoroAudioDevice
{
    <#
        .SYNOPSIS
            Wakes the audio device with silence, so it doesn't miss the start of the speech.

        .DESCRIPTION
            Wireless headphones and HDMI screens often sleep when nothing is playing, and lose the first second or
            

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
        if($Seconds -le 0)
        {
            write-verbose 'Not waking the audio device, as no lead-in was asked for'
            return $now
        }

        $isAwake = $script:kokoroAwakeUntil -and $now -lt $script:kokoroAwakeUntil
        if($PSCmdlet.ShouldProcess('The audio device', 'Play silence'))
        {
            write-verbose "Keeping the audio device awake with silence. Awake already: $([bool]$isAwake)"
            if(!$script:kokoroSilence){ $script:kokoroSilence = [KokoroSharp.KokoroPlayback]::new() }
            if(!$isAwake){ $script:kokoroAwakeUntil = $now }
            #In short pieces, as KokoroSharp converts each whole piece before it starts playing it
            $samplesPerSecond = 24000
            $pieceSeconds = 10
            $piece = [float[]]::new($pieceSeconds * $samplesPerSecond)
            while($script:kokoroAwakeUntil -lt $now.AddSeconds(120))
            {
                $script:kokoroSilence.Enqueue($piece)
                $script:kokoroAwakeUntil = $script:kokoroAwakeUntil.AddSeconds($pieceSeconds)
            }
        }
        if($isAwake){ $now }else{ $now.AddSeconds($Seconds) }
    }
}
