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
    $functionName = 'Invoke-KokoroSpeech'
    $dependencies = & (Join-Path -Path $projectRoot -ChildPath 'scripts' -AdditionalChildPath 'Get-MFTestDependency.ps1') -SourcePath $sourcePath -Name @(
        'Get-KokoroFolder.ps1'
        'Import-KokoroLibrary.ps1'
        'Import-KokoroEffect.ps1'
        'Get-KokoroVoice.ps1'
        'Resolve-KokoroVoice.ps1'
        'Get-KokoroVoiceData.ps1'
        'Get-KokoroEngine.ps1'
        'Wait-KokoroSpeech.ps1'
        'Start-KokoroAudioDevice.ps1'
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

Describe 'Invoke-KokoroSpeech' {
    BeforeAll {
        Mock Import-KokoroLibrary {}
        Mock Import-KokoroEffect {}
        Mock Wait-KokoroSpeech {}
        Mock Start-KokoroAudioDevice { Get-Date }
        $engine = Get-KokoroEngine -Type Speech
    }

    BeforeEach {
        $engine.Calls.Clear()
        $engine.Stops = 0
    }

    It 'Should speak with the default voice at normal speed' {
        Invoke-KokoroSpeech 'Hello'
        $engine.Calls[0].Text, $engine.Calls[0].Voice, $engine.Calls[0].Speed | Should -Be @('Hello', 'af_aoede', 1)
    }

    It 'Should give the device the lead-in it asks for before speaking' {
        Mock Start-KokoroAudioDevice { (Get-Date).AddSeconds($Seconds) }
        $before = Get-Date
        Invoke-KokoroSpeech 'Hello' -LeadInSeconds 3
        ($engine.Player.ReadyAt - $before).TotalSeconds | Should -BeGreaterOrEqual 3
    }

    It 'Should use the voice and speed it is given' {
        Invoke-KokoroSpeech 'Hello' -Voice emma -Speed 1.5
        $engine.Calls[0].Voice, $engine.Calls[0].Speed | Should -Be @('bf_emma', 1.5)
    }

    It 'Should use an effect only for the call that asks for it' {
        Invoke-KokoroSpeech 'Hello' -Effect Mcp
        $engine.Player.Effect | Should -Be 'Mcp'
        Invoke-KokoroSpeech 'Hello'
        $engine.Player.Effect | Should -Be 'None'
    }

    It 'Should speak each line from the pipeline in turn, waiting for each, and skip blank ones' {
        'One', '', 'Two' | Invoke-KokoroSpeech
        $engine.Calls.Text | Should -Be @('One', 'Two')
        Should -Invoke Wait-KokoroSpeech -Exactly 2 -Scope It
    }

    It 'Should leave out emoji, which KokoroSharp throws on' {
        "Done $([char]::ConvertFromUtf32(0x1F642))" | Invoke-KokoroSpeech
        $engine.Calls[0].Text.Trim() | Should -Be 'Done'
    }

    It 'Should stop the audio when waiting is interrupted' {
        Mock Wait-KokoroSpeech { throw 'interrupted' }
        { Invoke-KokoroSpeech 'Hello' } | Should -Throw 'interrupted'
        $engine.Stops | Should -Be 1
    }

    It 'Should throw, before speaking, when Windows has no audio device' -Skip:(!$IsWindows) {
        [NAudio.Wave.WaveInterop]::Devices = 0
        try { { Invoke-KokoroSpeech 'Hello' } | Should -Throw '*no audio device*' }
        finally { [NAudio.Wave.WaveInterop]::Devices = 1 }
        $engine.Calls.Count | Should -Be 0
    }
}
