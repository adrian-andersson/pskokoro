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
    $functionName = 'Wait-KokoroSpeech'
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

Describe 'Wait-KokoroSpeech' {
    BeforeAll {
        function Get-TestHandle($State)
        {
            [PSCustomObject]@{
                Job = [PSCustomObject]@{ isDone = $true }
                ReadyPlaybackHandles = @([PSCustomObject]@{ Samples = [float[]]::new(2400); State = $State })
            }
        }
    }

    It 'Should wait for the audio to be made, then played' {
        $handle = Get-TestHandle 'Queued'
        $handle.Job.isDone = $false
        $script:sleeps = 0
        Mock Start-Sleep {
            $script:sleeps++
            if($script:sleeps -eq 2){ $handle.Job.isDone = $true }
            if($script:sleeps -eq 4){ $handle.ReadyPlaybackHandles[0].State = 'Completed' }
        }
        Wait-KokoroSpeech -Handle $handle -WarningVariable warnings
        $script:sleeps | Should -Be 4
        $warnings | Should -BeNullOrEmpty
    }

    It 'Should warn, not hang, when the audio never finishes' {
        Wait-KokoroSpeech -Handle (Get-TestHandle 'Queued') -MarginSeconds 0 -WarningVariable warnings -WarningAction SilentlyContinue
        "$warnings" | Should -BeLike '*audio device*'
    }
}
