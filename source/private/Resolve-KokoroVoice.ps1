function Resolve-KokoroVoice
{
    <#
        .SYNOPSIS
            Finds the one voice with a name.

        .DESCRIPTION
            Takes a voice's full name or its speaker's, or finds the session's default when there's neither. Unlike
            Get-KokoroVoice, it takes no wildcards, and throws when there's no such voice.

        .EXAMPLE
            Resolve-KokoroVoice -Name emma

            #### DESCRIPTION
            Finds bf_emma.

            #### OUTPUT
            The voice, as Get-KokoroVoice returns it.

        .NOTES
            Author: adrian.andersson
    #>

    [CmdletBinding()]
    [OutputType([PSCustomObject])]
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
        $voice = Get-KokoroVoice | Where-Object { if($Name){ $Name -in $_.Name, $_.Speaker }else{ $_.IsDefault } }
        if(!$voice)
        {
            throw "There's no Kokoro voice called '$Name'. Get-KokoroVoice lists them"
        }
        $voice
    }
}
