[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '', Justification='PSScriptAnalyzer cannot see Pester BeforeAll scoping')]
param()

BeforeAll{
    #Walk up from this test to the project root, so it runs the same from any working directory, wherever the test is
    $projectRoot = $PSScriptRoot
    while(!(Test-Path (Join-Path -Path $projectRoot -ChildPath 'moduleForgeConfig.xml'))){ $projectRoot = Split-Path -Path $projectRoot -Parent; if(!$projectRoot){ throw 'Unable to find moduleForgeConfig.xml above this test' } }
    $sourcePath = Join-Path -Path $projectRoot -ChildPath 'source'
    #Functions that read source/resource use this in place of the built module's folder
    $mockPsScriptRoot = $sourcePath

    #The function under test, and anything it needs, by file name anywhere under source/, loaded in this order.
    #Put the files it depends on before it. Throws if a name is missing or found more than once
    $functionName = 'Import-KokoroEffect'
    $dependencies = & (Join-Path -Path $projectRoot -ChildPath 'scripts' -AdditionalChildPath 'Get-MFTestDependency.ps1') -SourcePath $sourcePath -Name @(
        'Get-KokoroFolder.ps1'
        'Import-KokoroLibrary.ps1'
        "$functionName.ps1"
    )
    $dependencies.ForEach{ . $_ }

    $previousPath = $env:PSKOKORO_PATH
    & (Join-Path -Path $projectRoot -ChildPath 'tests' -AdditionalChildPath 'Initialize-KokoroFake.ps1') -Path $TestDrive
}

AfterAll{
    $env:PSKOKORO_PATH = $previousPath
}

Describe 'Check Clean Environment' {
    It 'Should have loaded the function from its file, not from an installed module' {
        (Get-Command $functionName).Source | Should -BeNullOrEmpty
    }
}

Describe 'Import-KokoroEffect' {
    BeforeEach {
        Mock Import-KokoroLibrary {}
        [System.AppDomain]::CurrentDomain.SetData('pskokoro.effects', $null)
    }

    AfterAll {
        [System.AppDomain]::CurrentDomain.SetData('pskokoro.effects', $null)
    }

    It 'Should compile the effects once' {
        $compiled = [System.Collections.Generic.List[string]]::new()
        Mock Add-Type { $LiteralPath | ForEach-Object { $compiled.Add((Split-Path -Path $_ -Leaf)) } }
        Import-KokoroEffect
        Import-KokoroEffect
        $compiled | Should -Be @('KokoroEffect.cs', 'KokoroEffectPlayer.cs')
    }

    It 'Should ask for a new session when a different version is loaded' {
        Mock Add-Type { throw "Cannot add type. The type name 'Pskokoro.KokoroEffectPlayer' already exists." }
        { Import-KokoroEffect } | Should -Throw '*Start a new PowerShell session*'
    }
}

Describe 'The effects' {
    BeforeAll {
        #Half a second of a 200 Hz tone, at half volume
        $tone = [byte[]](0..11999 | ForEach-Object { [BitConverter]::GetBytes([int16](16000 * [Math]::Sin(2 * [Math]::PI * 200 * $_ / 24000))) })
        function Get-Loudness([byte[]]$Audio)
        {
            #The first half second only, as the echoes after it are quieter
            $sum = 0.0
            for($i = 0; $i -lt 24000; $i += 2){ $sum += [Math]::Pow([BitConverter]::ToInt16($Audio, $i), 2) }
            [Math]::Sqrt($sum / 12000)
        }
    }

    It 'Should change the sound for <_>, keep about its loudness, and add an echo' -ForEach 'Program', 'Ring', 'Grid', 'Mcp' {
        $result = [Pskokoro.KokoroEffect]::Apply($tone, $_)
        $result.Count | Should -BeGreaterThan $tone.Count
        [Convert]::ToHexString($result, 0, 24000) | Should -Not -Be ([Convert]::ToHexString($tone))
        $ratio = (Get-Loudness $result) / (Get-Loudness $tone)
        $ratio | Should -BeGreaterThan 0.6
        $ratio | Should -BeLessThan 1.6
    }

    It 'Should leave silence alone, so pauses keep their length' {
        [Pskokoro.KokoroEffect]::Apply([byte[]]::new(4800), 'Mcp').Count | Should -Be 4800
    }

    It 'Should throw for an effect there is not' {
        { [Pskokoro.KokoroEffect]::Apply($tone, 'Nope') } | Should -Throw '*no effect called Nope*'
    }
}
