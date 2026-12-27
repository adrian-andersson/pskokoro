<#
    .SYNOPSIS
        Install KokoroSharp's libraries, the English voices and the Kokoro model into the project's kokoro folder.

    .DESCRIPTION
        pskokoro needs about 430 MB of files that are too large to keep in git. This downloads them from NuGet and
        from KokoroSharp's GitHub releases, at pinned versions, and checks each download's SHA256 hash before using
        it. The folder is ignored by git, and holds:
          - lib     KokoroSharp and the assemblies it needs, with the native libraries for this platform
          - voices  the American and British English voices
          - models  the Kokoro model, about 326 MB

        What's already installed is skipped, so it's safe to run again. The native libraries are for the platform
        it runs on, so run it on each machine rather than copying the folder between platforms.

        Close any session that has used pskokoro before running it with -Force, as Windows locks loaded libraries.

    .EXAMPLE
        ./scripts/Install-Kokoro.ps1

        Installs whatever is missing into ./kokoro.

    .EXAMPLE
        ./scripts/Install-Kokoro.ps1 -Force

        Downloads and installs everything again.
#>
[CmdletBinding()]
param(
    #Where to install. Defaults to kokoro, in the project root. Set $env:PSKOKORO_PATH to it if it's anywhere else
    [string]$Path = (Join-Path -Path (Split-Path -Path $PSScriptRoot -Parent) -ChildPath 'kokoro'),
    #Download and install again, even when the files are there
    [switch]$Force
)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue' #The progress bar slows large downloads down

$os = if($IsWindows){ 'win' }elseif($IsMacOS){ 'osx' }else{ 'linux' }
$rid = "$os-$([System.Runtime.InteropServices.RuntimeInformation]::ProcessArchitecture.ToString().ToLower())"
if($rid -notin 'win-x64', 'win-arm64', 'linux-x64', 'linux-arm64', 'osx-x64', 'osx-arm64')
{
    throw "Kokoro has no native libraries for $rid"
}

#Files is a pattern for the files to take from the package. Folder is where they go
$nuget = 'https://api.nuget.org/v3-flatcontainer'
$native = "^runtimes/$rid/native/.*\.(dll|so|dylib)$"
$downloads = @(
    @{ Name = 'KokoroSharp'; Version = '0.8.5'; Hash = '332F2B68759CCDB21F05BAA8240E3AE31C8A7279BE6147334F2A90B725419257'; Files = '^lib/net8\.0/.*\.dll$' }
    @{ Name = 'MisakiSharp'; Version = '2.2.0'; Hash = 'C590870B16782306E3E7F5446DCA29A12CAA0CD067C6F9A34B8736534615CB50'; Files = '^lib/netstandard2\.0/.*\.dll$' }
    @{ Name = 'Microsoft.ML.OnnxRuntime.Managed'; Version = '1.22.0'; Hash = '6F33C39CEC9B2E068726E44A4579D52F5B9019E5BD695760913CD52BF2FE61FF'; Files = '^lib/net8\.0/.*\.dll$' }
    @{ Name = 'Microsoft.ML.OnnxRuntime'; Version = '1.22.0'; Hash = 'D571E63A2329BAACB713F441E65AD75284DE354DB6E1AC435FE4BEBBB417986A'; Files = $native }
    @{ Name = 'NAudio.Core'; Version = '2.2.1'; Hash = '794645DBFD30E4880663D52D9D9224D55C301FA54228FF623C95D572C7887347'; Files = '^lib/netstandard2\.0/.*\.dll$' }
    @{ Name = 'NAudio.WinMM'; Version = '2.2.1'; Hash = '48DA978D715F219489C050EE8C32C64F80FF73718EBA237EBCBC636BA5902BE3'; Files = '^lib/netstandard2\.0/.*\.dll$' }
    @{ Name = 'NumSharp'; Version = '0.30.0'; Hash = 'ED3CF989A9FB915A68F2E4F5AFF2EF5DB4053DC37C0EDD67B7C53E8411892264'; Files = '^lib/netstandard2\.0/.*\.dll$' }
    @{ Name = 'Silk.NET.OpenAL.Soft.Native'; Version = '1.23.1'; Hash = 'FCBA1D070364F3D6D756DC80E94D52C2F42754109AA75681333747AB581463EA'; Files = $native }
    @{ Name = 'System.Numerics.Tensors'; Version = '9.0.5'; Hash = '4537D26D5BE05B41F41E3B4F76494100D668F531F4354BED7A50098D088B7B30'; Files = '^lib/net8\.0/.*\.dll$' }
    @{ Name = 'kokoro.onnx'; Version = '2.0.0'; Hash = '0CFD5E79AAB70A3D8C1A57DC639835110DDB32C9F5FF4FDD1F4DB202EA43BB05'; Uri = 'https://github.com/Lyrcaxis/KokoroSharpBinaries/releases/download/v2.0.0/kokoro.onnx' }
)

$folders = @{}
foreach($name in 'lib', 'voices', 'models', 'installed', 'download')
{
    $folders[$name] = (New-Item -ItemType Directory -Path (Join-Path -Path $Path -ChildPath $name) -Force).FullName
}

#A marker is written once a download is in place, so an interrupted run carries on where it stopped
$needed = @($downloads | ForEach-Object {
    $_.Marker = Join-Path -Path $folders.installed -ChildPath "$($_.Name)-$($_.Version)-$rid"
    if($Force -or -not (Test-Path -Path $_.Marker)){ $_ }
})
#Cleared first, so a download that fails with -Force isn't taken as installed
$needed | Where-Object { Test-Path -Path $_.Marker } | ForEach-Object { Remove-Item -Path $_.Marker }
Write-Output "$($downloads.Count - $needed.Count) of $($downloads.Count) downloads already installed in $Path"

$needed | ForEach-Object -ThrottleLimit 4 -Parallel {
    $ErrorActionPreference = 'Stop'
    $ProgressPreference = 'SilentlyContinue'
    $item = $_
    $folders = $using:folders
    $id = $item.Name.ToLower()
    $uri = $item.Uri ?? "$using:nuget/$id/$($item.Version)/$id.$($item.Version).nupkg"
    $file = Join-Path -Path $folders.download -ChildPath $id

    Invoke-WebRequest -Uri $uri -OutFile $file
    $hash = (Get-FileHash -Path $file -Algorithm SHA256).Hash
    if($hash -ne $item.Hash)
    {
        Remove-Item -Path $file
        throw "$($item.Name) $($item.Version) from $uri has the hash $hash, not the $($item.Hash) expected, so it wasn't installed"
    }

    if($item.Uri)
    {
        Move-Item -Path $file -Destination (Join-Path -Path $folders.models -ChildPath $item.Name) -Force
    }
    else
    {
        $package = [System.IO.Compression.ZipFile]::OpenRead($file)
        try
        {
            foreach($entry in $package.Entries)
            {
                #The voices come in KokoroSharp's package, named by accent and gender: a or b, then f or m
                $folder = if($entry.FullName -match $item.Files){ $folders.lib }
                    elseif($entry.FullName -match '^content/voices/[ab][fm]_\w+\.npy$'){ $folders.voices }
                if($folder)
                {
                    [System.IO.Compression.ZipFileExtensions]::ExtractToFile($entry, (Join-Path -Path $folder -ChildPath $entry.Name), $true)
                }
            }
        }
        finally
        {
            $package.Dispose()
        }
        Remove-Item -Path $file
    }
    $null = New-Item -ItemType File -Path $item.Marker -Force
    Write-Output "Installed $($item.Name) $($item.Version)"
}

#An error in a parallel block doesn't stop the script by itself, so check everything arrived
$missing = @($downloads | Where-Object { -not (Test-Path -Path $_.Marker) })
if($missing)
{
    throw "Not installed: $($missing.Name -join ', '). See the errors above, then run this again to carry on"
}
Remove-Item -Path $folders.download -Recurse
$voiceCount = @(Get-ChildItem -Path $folders.voices -Filter '*.npy').Count
Write-Output "Kokoro is ready in $Path, with $voiceCount English voices"
