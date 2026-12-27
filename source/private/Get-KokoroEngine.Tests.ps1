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
    $functionName = 'Get-KokoroEngine'
    $dependencies = & (Join-Path -Path $projectRoot -ChildPath 'scripts' -AdditionalChildPath 'Get-MFTestDependency.ps1') -SourcePath $sourcePath -Name @(
        'Get-KokoroFolder.ps1'
        'Import-KokoroLibrary.ps1'
        'Import-KokoroEffect.ps1'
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

Describe 'Get-KokoroEngine' {
    BeforeAll {
        Mock Import-KokoroLibrary {}
        Mock Import-KokoroEffect {}
    }

    It 'Should say how to get the model when it is missing' {
        $model = Join-Path $TestDrive 'kokoro' -AdditionalChildPath 'models', 'kokoro.onnx'
        Rename-Item -Path $model -NewName 'moved.onnx'
        try { { Get-KokoroEngine -Type Speech } | Should -Throw '*Install-Kokoro.ps1*' }
        finally { Rename-Item -Path (Join-Path (Split-Path $model) 'moved.onnx') -NewName 'kokoro.onnx' }
    }

    It 'Should give only the speech engine the effect player' {
        (Get-KokoroEngine -Type Speech).Player.GetType().Name | Should -Be 'KokoroEffectPlayer'
        [KokoroSharp.Utilities.CrossPlatformHelper]::CustomAudioPlayer | Should -BeNullOrEmpty
    }

    It 'Should give <Type> its own engine, and load the model once' -ForEach @(
        @{ Type = 'Speech'; Expected = 'KokoroTTS' }
        @{ Type = 'Wave'; Expected = 'KokoroWavSynthesizer' }
    ) {
        $first = Get-KokoroEngine -Type $Type
        $first.GetType().Name | Should -Be $Expected
        [object]::ReferenceEquals($first, (Get-KokoroEngine -Type $Type)) | Should -BeTrue
    }
}
