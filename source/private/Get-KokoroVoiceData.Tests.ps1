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
    $functionName = 'Get-KokoroVoiceData'
    $dependencies = & (Join-Path -Path $projectRoot -ChildPath 'scripts' -AdditionalChildPath 'Get-MFTestDependency.ps1') -SourcePath $sourcePath -Name @(
        'Get-KokoroFolder.ps1'
        'Import-KokoroLibrary.ps1'
        'Get-KokoroVoice.ps1'
        'Resolve-KokoroVoice.ps1'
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

Describe 'Get-KokoroVoiceData' {
    BeforeAll {
        Mock Import-KokoroLibrary {}
    }

    It 'Should load <Expected> for "<Name>"' -ForEach @(
        @{ Name = 'bf_emma'; Expected = 'bf_emma' }
        @{ Name = 'George'; Expected = 'bm_george' }
        @{ Name = ''; Expected = 'af_aoede' }
    ) {
        (Get-KokoroVoiceData -Name $Name).Name | Should -Be $Expected
    }

    It 'Should read each voice once' {
        $first = Get-KokoroVoiceData -Name adam
        [object]::ReferenceEquals($first, (Get-KokoroVoiceData -Name am_adam)) | Should -BeTrue
    }

    It 'Should throw for "<_>", which is not one voice' -ForEach 'nobody', 'b*' {
        { Get-KokoroVoiceData -Name $_ } | Should -Throw "*no Kokoro voice called*"
    }
}
