function Get-KokoroFolder
{
    <#
        .SYNOPSIS
            Finds the folder holding KokoroSharp's libraries, voices and model.

        .DESCRIPTION
            Uses $env:PSKOKORO_PATH when it's set. Otherwise looks for a kokoro folder beside the module, then in
            each folder above it, which finds the project's own from source or from a local build. Throws, saying
            how to install it, when there isn't one.

        .EXAMPLE
            Get-KokoroFolder

            #### DESCRIPTION
            Finds the folder.

            #### OUTPUT
            C:\code\pskokoro\kokoro

        .NOTES
            Author: adrian.andersson
    #>

    [CmdletBinding()]
    [OutputType([string])]
    PARAM()
    begin{
        #Return the script name when running verbose, makes it tidier
        write-verbose "===========Executing $($MyInvocation.InvocationName)==========="
        #Return the sent variables when running debug
        Write-Debug "BoundParams: $($MyInvocation.BoundParameters|Out-String)"
    }
    process{
        $candidates = [System.Collections.Generic.List[string]]::new()
        if($env:PSKOKORO_PATH)
        {
            write-verbose "Using PSKOKORO_PATH, $env:PSKOKORO_PATH"
            $candidates.Add($env:PSKOKORO_PATH)
        }
        else
        {
            $folder = if($mockPsScriptRoot){ $mockPsScriptRoot }else{ $PSScriptRoot }
            while($folder)
            {
                $candidates.Add((Join-Path -Path $folder -ChildPath 'kokoro'))
                $folder = Split-Path -Path $folder -Parent
            }
        }

        foreach($candidate in $candidates)
        {
            write-verbose "Looking in $candidate"
            if(Test-Path -LiteralPath (Join-Path -Path $candidate -ChildPath 'lib' -AdditionalChildPath 'KokoroSharp.dll'))
            {
                return $candidate
            }
        }
        throw "Kokoro isn't installed. Run scripts/Install-Kokoro.ps1 from the pskokoro project, or set the PSKOKORO_PATH environment variable to a folder it installed into"
    }
}
