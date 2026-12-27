function Import-KokoroLibrary
{
    <#
        .SYNOPSIS
            Loads KokoroSharp and the assemblies it needs into the session.

        .DESCRIPTION
            Loads each managed assembly in the kokoro folder's lib. .NET loads the native ones itself when they're
            first used, from the same folder. Does nothing when KokoroSharp is already loaded.

        .EXAMPLE
            Import-KokoroLibrary

            #### DESCRIPTION
            Makes the KokoroSharp types available. Returns nothing.

        .NOTES
            Author: adrian.andersson
    #>

    [CmdletBinding()]
    PARAM()
    begin{
        #Return the script name when running verbose, makes it tidier
        write-verbose "===========Executing $($MyInvocation.InvocationName)==========="
        #Return the sent variables when running debug
        Write-Debug "BoundParams: $($MyInvocation.BoundParameters|Out-String)"
    }
    process{
        if($script:kokoroLibraryLoaded)
        {
            write-verbose 'KokoroSharp is already loaded'
            return
        }

        $lib = Join-Path -Path (Get-KokoroFolder) -ChildPath 'lib'
        #The native libraries aren't .NET assemblies, so Add-Type can't load them
        $assemblies = Get-ChildItem -LiteralPath $lib -Filter '*.dll' | Where-Object { $_.Name -notlike 'onnxruntime*' -and $_.Name -notlike 'soft_oal*' }
        foreach($assembly in $assemblies)
        {
            write-verbose "Loading $($assembly.Name)"
            Add-Type -LiteralPath $assembly.FullName -ErrorAction Stop
        }
        #Its pronunciation data takes half a second to load, so do that alongside the model. If it fails, speaking will say why
        $null = Start-ThreadJob -ScriptBlock { [KokoroSharp.Processing.Tokenizer]::Tokenize('Ready', 'en-us', $true) }
        $script:kokoroLibraryLoaded = $true
    }
}
