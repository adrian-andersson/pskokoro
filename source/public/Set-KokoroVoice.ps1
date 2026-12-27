function Set-KokoroVoice
{
    <#
        .SYNOPSIS
            Sets the voice to use when none is given.

        .DESCRIPTION
            Changes the voice Invoke-KokoroSpeech and Export-KokoroSpeech use without -Voice, for the rest of the
            session. It's af_aoede until then. Put it in your profile to keep it.

        .EXAMPLE
            Set-KokoroVoice bm_george

            #### DESCRIPTION
            Speaks as George, who is British, from now on.

            #### OUTPUT
            Nothing.

        .NOTES
            Author: adrian.andersson
    #>

    [CmdletBinding(SupportsShouldProcess)]
    PARAM(
        #The voice's name, such as bm_george, or its speaker's, such as george. Get-KokoroVoice lists them
        [Parameter(Mandatory, Position = 0, ValueFromPipelineByPropertyName)]
        [ArgumentCompleter({
            #The third argument is the word being completed
            (Get-KokoroVoice -Name "$($args[2])*").Name
        })]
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
        if($PSCmdlet.ShouldProcess($voice.Name, 'Use as the default voice'))
        {
            write-verbose "The default voice is now $($voice.Name)"
            $script:kokoroDefaultVoice = $voice.Name
        }
    }
}
