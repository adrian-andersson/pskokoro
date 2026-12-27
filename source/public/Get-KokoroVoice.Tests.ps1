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
    $functionName = 'Get-KokoroVoice'
    $dependencies = & (Join-Path -Path $projectRoot -ChildPath 'scripts' -AdditionalChildPath 'Get-MFTestDependency.ps1') -SourcePath $sourcePath -Name @(
        'Get-KokoroFolder.ps1'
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

Describe 'Get-KokoroVoice' {
    It 'Should list the English voices, and leave out the others' {
        (Get-KokoroVoice).Name | Should -Be @('af_aoede', 'am_adam', 'bf_emma', 'bm_george')
    }

    It 'Should describe a voice from its name' {
        $voice = Get-KokoroVoice bf_emma
        $voice.Speaker, $voice.Accent, $voice.Gender, $voice.IsDefault | Should -Be @('emma', 'British', 'Female', $false)
    }

    It 'Should mark af_aoede as the default to start with' {
        (Get-KokoroVoice | Where-Object IsDefault).Name | Should -Be 'af_aoede'
    }

    It 'Should find <Expected> with <Filter>' -ForEach @(
        @{ Filter = @{ Accent = 'British' }; Expected = 'bf_emma', 'bm_george' }
        @{ Filter = @{ Gender = 'Male' }; Expected = 'am_adam', 'bm_george' }
        @{ Filter = @{ Accent = 'American'; Gender = 'Female' }; Expected = @('af_aoede') }
        @{ Filter = @{ Name = 'geo*' }; Expected = @('bm_george') }
    ) {
        (Get-KokoroVoice @Filter).Name | Should -Be $Expected
    }
}
