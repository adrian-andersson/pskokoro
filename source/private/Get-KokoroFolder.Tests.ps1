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
    $functionName = 'Get-KokoroFolder'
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

Describe 'Get-KokoroFolder' {
    It 'Should use PSKOKORO_PATH when it is set' {
        Get-KokoroFolder | Should -Be (Join-Path $TestDrive 'kokoro')
    }

    It 'Should find a kokoro folder above the module when PSKOKORO_PATH is not set' {
        $env:PSKOKORO_PATH = $null
        $mockPsScriptRoot = Join-Path $TestDrive 'build' -AdditionalChildPath 'pskokoro'
        Get-KokoroFolder | Should -Be (Join-Path $TestDrive 'kokoro')
    }

    It 'Should say how to install Kokoro when there is none' {
        $env:PSKOKORO_PATH = Join-Path $TestDrive 'nowhere'
        { Get-KokoroFolder } | Should -Throw '*Install-Kokoro.ps1*'
    }

    AfterEach {
        $env:PSKOKORO_PATH = Join-Path $TestDrive 'kokoro'
    }
}
