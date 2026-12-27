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
    $functionName = 'Import-KokoroLibrary'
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

Describe 'Import-KokoroLibrary' {
    It 'Should load the managed assemblies once, and never the native ones' {
        $loaded = [System.Collections.Generic.List[string]]::new()
        Mock Add-Type { $loaded.Add((Split-Path -Path "$LiteralPath" -Leaf)) }
        Mock Start-ThreadJob {}
        Import-KokoroLibrary
        Import-KokoroLibrary
        $loaded | Sort-Object | Should -Be @('KokoroSharp.dll', 'NumSharp.dll')
    }
}
