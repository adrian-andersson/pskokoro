function Get-KokoroVoice
{
    <#
        .SYNOPSIS
            Lists the American and British English voices.

        .DESCRIPTION
            Returns one object per installed voice, with its speaker, accent and gender, and whether it's the one
            used when no voice is given. The accent changes how words are pronounced, not only how they sound.

        .EXAMPLE
            Get-KokoroVoice -Accent British -Gender Female

            #### DESCRIPTION
            Lists the British female voices.

            #### OUTPUT
            Name        Speaker  Accent  Gender IsDefault
            ----        -------  ------  ------ ---------
            bf_alice    alice    British Female     False
            bf_emma     emma     British Female     False
            bf_isabella isabella British Female     False
            bf_lily     lily     British Female     False

        .EXAMPLE
            Get-KokoroVoice -Accent British | ForEach-Object { Invoke-KokoroSpeech "Hello, I'm $($_.Speaker)" -Voice $_.Name }

            #### DESCRIPTION
            Has each British voice introduce itself.

            #### OUTPUT
            Nothing. It plays through the speakers.

        .NOTES
            Author: adrian.andersson
    #>

    [CmdletBinding()]
    [OutputType([PSCustomObject])]
    PARAM(
        #The voice's name, such as bf_emma, or its speaker's, such as emma. Takes wildcards
        [Parameter(Position = 0)]
        [SupportsWildcards()]
        [string]$Name = '*',
        #Only voices with this accent
        [ValidateSet('American', 'British')]
        [string]$Accent,
        #Only voices of this gender
        [ValidateSet('Female', 'Male')]
        [string]$Gender
    )
    begin{
        #Return the script name when running verbose, makes it tidier
        write-verbose "===========Executing $($MyInvocation.InvocationName)==========="
        #Return the sent variables when running debug
        Write-Debug "BoundParams: $($MyInvocation.BoundParameters|Out-String)"
        $accents = @{ a = 'American'; b = 'British' }
        $genders = @{ f = 'Female'; m = 'Male' }
        $defaultVoice = $script:kokoroDefaultVoice ?? 'af_aoede'
    }
    process{
        $folder = Join-Path -Path (Get-KokoroFolder) -ChildPath 'voices'
        write-verbose "Reading the voices in $folder"
        foreach($file in Get-ChildItem -LiteralPath $folder -Filter '*.npy' | Sort-Object -Property Name)
        {
            #Kokoro names a voice by its accent, its gender, then its speaker, such as bf_emma
            if($file.BaseName -notmatch '^([ab])([fm])_(.+)$'){ continue }
            $voice = [PSCustomObject]@{
                PSTypeName = 'pskokoro.Voice'
                Name = $file.BaseName
                Speaker = $Matches[3]
                Accent = $accents[$Matches[1]]
                Gender = $genders[$Matches[2]]
                IsDefault = $file.BaseName -eq $defaultVoice
                Path = $file.FullName
            }
            if($Accent -and $voice.Accent -ne $Accent){ continue }
            if($Gender -and $voice.Gender -ne $Gender){ continue }
            if($voice.Name -like $Name -or $voice.Speaker -like $Name){ $voice }
        }
    }
}
