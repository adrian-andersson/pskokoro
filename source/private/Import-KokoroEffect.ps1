function Import-KokoroEffect
{
    <#
        .SYNOPSIS
            Compiles the sound effects, and the audio player that applies them.

        .DESCRIPTION
            They're C# files in the module's resource folder, compiled the first time they're needed in a session,
            as PowerShell is too slow to change audio sample by sample. Loads KokoroSharp first, which the player
            builds on. Throws, asking for a new session, when this one has loaded a different version of them.

        .EXAMPLE
            Import-KokoroEffect

            #### DESCRIPTION
            Makes the Pskokoro.KokoroEffect and Pskokoro.KokoroEffectPlayer types available. Returns nothing.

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
        Import-KokoroLibrary
        $lib = Join-Path -Path (Get-KokoroFolder) -ChildPath 'lib'
        $resource = Join-Path -Path ($mockPsScriptRoot ? $mockPsScriptRoot : $PSScriptRoot) -ChildPath 'resource'
        $source = 'KokoroEffect.cs', 'KokoroEffectPlayer.cs' | ForEach-Object { Join-Path -Path $resource -ChildPath $_ }

        #Kept for the whole process, as the types are: they outlive the module when it's imported again
        $process = [System.AppDomain]::CurrentDomain
        $version = (Get-FileHash -LiteralPath $source).Hash -join ' '
        if($process.GetData('pskokoro.effects') -eq $version)
        {
            write-verbose 'The effects are already loaded'
            return
        }

        $references = @(
            Join-Path -Path $lib -ChildPath 'KokoroSharp.dll'
            Join-Path -Path $lib -ChildPath 'NAudio.Core.dll'
            'netstandard', 'System.Runtime', 'System.Linq', 'System.Threading.Thread', 'System.Threading.Tasks.Parallel'
        )
        write-verbose "Compiling the effects in $resource"
        try
        {
            #CS1701 only says KokoroSharp was built for an older .NET than this one, but Add-Type fails on warnings
            Add-Type -LiteralPath $source -ReferencedAssemblies $references -CompilerOptions '-nowarn:CS1701' -ErrorAction Stop
        }
        catch
        {
            if('Pskokoro.KokoroEffectPlayer' -as [type])
            {
                throw 'This session has already loaded a different version of the pskokoro effects, and .NET cannot replace it. Start a new PowerShell session, then import pskokoro again'
            }
            throw
        }
        $process.SetData('pskokoro.effects', $version)
    }
}
