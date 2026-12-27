function Get-KokoroVoiceData
{
    <#
        .SYNOPSIS
            Loads a voice for KokoroSharp to speak with.

        .DESCRIPTION
            Takes a voice's full name or its speaker's, or uses the session's default when there's neither. Each
            voice is read once, then kept. Throws when there's no such voice.

        .EXAMPLE
            Get-KokoroVoiceData -Name emma

            #### DESCRIPTION
            Loads bf_emma.

            #### OUTPUT
            A KokoroSharp.Core.KokoroVoice.

        .NOTES
            Author: adrian.andersson
    #>

    [CmdletBinding()]
    PARAM(
        #The voice, such as bf_emma, or emma. The session's default when it's empty
        [string]$Name
    )
    begin{
        #Return the script name when running verbose, makes it tidier
        write-verbose "===========Executing $($MyInvocation.InvocationName)==========="
        #Return the sent variables when running debug
        Write-Debug "BoundParams: $($MyInvocation.BoundParameters|Out-String)"
    }
    process{
        $voice = Resolve-KokoroVoice -Name $Name

        if(!$script:kokoroVoiceData){ $script:kokoroVoiceData = @{} }
        if(!$script:kokoroVoiceData[$voice.Name])
        {
            Import-KokoroLibrary
            write-verbose "Loading $($voice.Path)"
            $script:kokoroVoiceData[$voice.Name] = [KokoroSharp.Core.KokoroVoice]::FromPath($voice.Path)
        }
        $script:kokoroVoiceData[$voice.Name]
    }
}
