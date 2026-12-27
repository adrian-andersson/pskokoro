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
    $functionName = 'Start-KokoroAudioDevice'
    $dependencies = & (Join-Path -Path $projectRoot -ChildPath 'scripts' -AdditionalChildPath 'Get-MFTestDependency.ps1') -SourcePath $sourcePath -Name @(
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

Describe 'Start-KokoroAudioDevice' {
    BeforeEach {
        [KokoroSharp.KokoroPlayback]::Queued.Clear()
        $script:kokoroAwakeUntil = $null
    }

    It 'Should play two minutes of silence, and say when the device is ready' {
        $before = Get-Date
        $readyAt = Start-KokoroAudioDevice -Seconds 2
        ($readyAt - $before).TotalSeconds | Should -BeGreaterOrEqual 2
        ([KokoroSharp.KokoroPlayback]::Queued | Measure-Object -Sum).Sum / 24000 | Should -Be 120
    }

    It 'Should be ready now, and only top up the silence, when the device is awake' {
        $script:kokoroAwakeUntil = (Get-Date).AddSeconds(95)
        $readyAt = Start-KokoroAudioDevice -Seconds 2
        $readyAt | Should -BeLessOrEqual (Get-Date)
        ([KokoroSharp.KokoroPlayback]::Queued | Measure-Object -Sum).Sum / 24000 | Should -Be 30
    }

    It 'Should play nothing when no lead-in is asked for' {
        $readyAt = Start-KokoroAudioDevice -Seconds 0
        $readyAt | Should -BeLessOrEqual (Get-Date)
        [KokoroSharp.KokoroPlayback]::Queued.Count | Should -Be 0
    }
}
