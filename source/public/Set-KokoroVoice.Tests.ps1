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
    $functionName = 'Set-KokoroVoice'
    $dependencies = & (Join-Path -Path $projectRoot -ChildPath 'scripts' -AdditionalChildPath 'Get-MFTestDependency.ps1') -SourcePath $sourcePath -Name @(
        'Get-KokoroFolder.ps1'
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

Describe 'Set-KokoroVoice' {
    BeforeEach {
        Set-KokoroVoice af_aoede
    }

    It 'Should change the default voice, by its name or its speaker' -ForEach 'bm_george', 'george' {
        Set-KokoroVoice $_
        (Get-KokoroVoice | Where-Object IsDefault).Name | Should -Be 'bm_george'
    }

    It 'Should take a voice from Get-KokoroVoice' {
        Get-KokoroVoice emma | Set-KokoroVoice
        (Get-KokoroVoice | Where-Object IsDefault).Name | Should -Be 'bf_emma'
    }

    It 'Should change nothing with -WhatIf' {
        Set-KokoroVoice emma -WhatIf
        (Get-KokoroVoice | Where-Object IsDefault).Name | Should -Be 'af_aoede'
    }

    It 'Should keep the default when there is no such voice' {
        { Set-KokoroVoice nobody } | Should -Throw '*no Kokoro voice called*'
        (Get-KokoroVoice | Where-Object IsDefault).Name | Should -Be 'af_aoede'
    }

    It 'Should complete voice names' {
        $line = 'Set-KokoroVoice b'
        (TabExpansion2 -inputScript $line -cursorColumn $line.Length).CompletionMatches.CompletionText | Should -Be @('bf_emma', 'bm_george')
    }
}
