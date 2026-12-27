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
    $functionName = 'Export-KokoroSpeech'
    $dependencies = & (Join-Path -Path $projectRoot -ChildPath 'scripts' -AdditionalChildPath 'Get-MFTestDependency.ps1') -SourcePath $sourcePath -Name @(
        'Get-KokoroFolder.ps1'
        'Import-KokoroLibrary.ps1'
        'Import-KokoroEffect.ps1'
        'Get-KokoroVoice.ps1'
        'Resolve-KokoroVoice.ps1'
        'Get-KokoroVoiceData.ps1'
        'Get-KokoroEngine.ps1'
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

Describe 'Export-KokoroSpeech' {
    BeforeAll {
        Mock Import-KokoroLibrary {}
        Mock Import-KokoroEffect {}
        $engine = Get-KokoroEngine -Type Wave
    }

    BeforeEach {
        $engine.Calls.Clear()
        $file = Join-Path $TestDrive "$([guid]::NewGuid()).wav"
    }

    It 'Should save the speech and return the file' {
        $result = Export-KokoroSpeech 'Hello' -Path $file -Voice george -Speed 0.8
        $result.FullName | Should -Be $file
        $result.Length | Should -Be 3
        $engine.Calls[0].Voice | Should -Be 'bm_george'
        $engine.Calls[0].Speed | Should -BeGreaterThan 0.79
        $engine.Calls[0].Speed | Should -BeLessThan 0.81
    }

    It 'Should apply the effect it is given' {
        Mock Import-KokoroEffect {}
        $plain = [byte[]](0, 64, 0, 192) * 2400
        $engine | Add-Member -MemberType ScriptMethod -Name Synthesize -Value { , $plain } -Force
        try { (Export-KokoroSpeech 'Hello' -Path $file -Effect Program).Length | Should -BeGreaterThan $plain.Count }
        finally { $engine.PSObject.Members.Remove('Synthesize') }
        Should -Invoke Import-KokoroEffect -Exactly 1 -Scope It
    }

    It 'Should join text from the pipeline into one file' {
        $null = 'One', 'Two' | Export-KokoroSpeech -Path $file
        $engine.Calls.Text | Should -Be "One`nTwo"
    }

    It 'Should save a relative path in the current folder' {
        Push-Location $TestDrive
        try { (Export-KokoroSpeech 'Hello' -Path 'relative.wav').FullName | Should -Be (Join-Path $TestDrive 'relative.wav') }
        finally { Pop-Location }
    }

    It 'Should replace a file only with -Force' {
        'keep' | Set-Content $file
        { Export-KokoroSpeech 'Hello' -Path $file } | Should -Throw '*already exists*'
        Get-Content $file | Should -Be 'keep'
        (Export-KokoroSpeech 'Hello' -Path $file -Force).Length | Should -Be 3
    }

    It 'Should write nothing with -WhatIf' {
        Export-KokoroSpeech 'Hello' -Path $file -WhatIf
        Test-Path $file | Should -BeFalse
    }

    It 'Should throw when there is no text' {
        { '', ' ' | Export-KokoroSpeech -Path $file } | Should -Throw '*no text*'
    }
}
