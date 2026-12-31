param(
    [string]$SourceFile,
    [string]$Reference,
    [string]$JavaSource,
    [string]$UnzipExe,
    [string]$CompareExe,
    [string]$JavaExe,
    [string]$JavacExe,
    [string]$TempRoot,
    [ValidateSet('Blood', 'Java')] [string]$First = 'Blood',
    [switch]$CheckPaths
)
$ErrorActionPreference = "Stop"
$paths = & "$PSScriptRoot\Compare.Paths.ps1"

function Build-BloodProgram([string]$Package, [string]$OutputFile) {
    $folder = Join-Path $PSScriptRoot $Package
    $binary = Get-Item -LiteralPath $OutputFile -ErrorAction SilentlyContinue
    $sources = Get-ChildItem -LiteralPath $folder -File -Filter '*.blood'
    if ($binary -and !($sources | Where-Object { $_.LastWriteTimeUtc -gt $binary.LastWriteTimeUtc })) {
        return
    }
    if (!(Get-Command blood.exe -ErrorAction SilentlyContinue)) {
        throw "Open a Blood toolchain shell to build $OutputFile."
    }
    Push-Location $folder
    try {
        blood.exe build -o $OutputFile
        if ($LASTEXITCODE) { throw "Build failed in $Package" }
    } finally {
        Pop-Location
    }
}

# Verify independently after both measured processes exit, without a third output file.
function Get-GzipHash([string]$Path) {
    $file = [IO.File]::OpenRead($Path)
    try {
        $gzip = [IO.Compression.GZipStream]::new($file, [IO.Compression.CompressionMode]::Decompress)
        try {
            return (Get-FileHash -InputStream $gzip -Algorithm SHA256).Hash
        } finally { $gzip.Dispose() }
    } finally { $file.Dispose() }
}

$checks = foreach ($name in @($paths.Keys)) {
    if ($PSBoundParameters.ContainsKey($name)) {
        $paths[$name] = $PSBoundParameters[$name]
    }
    if ($name -eq 'Reference' -and !$paths.Reference -and !$PSBoundParameters.ContainsKey('Reference')) {
        [pscustomobject]@{ Name = $name; Valid = $true; Path = '(verify from gzip stream)' }
        continue
    }
    $item = $null
    if (![string]::IsNullOrWhiteSpace($paths[$name])) {
        $item = Get-Item -LiteralPath $paths[$name] -Force -ErrorAction SilentlyContinue
    }
    $valid = $null -ne $item -and $item.PSProvider.Name -eq 'FileSystem' -and
             $item.PSIsContainer -eq ($name -eq 'TempRoot')
    if ($valid) { $paths[$name] = $item.FullName }
    [pscustomobject]@{ Name = $name; Valid = $valid; Path = $paths[$name] }
}
if ($CheckPaths) {
    $checks
    return
}
$builds = @{ UnzipExe = 'blood'; CompareExe = 'runner' }
$invalid = @($checks | Where-Object {
    !$_.Valid -and (!$builds.ContainsKey($_.Name) -or $PSBoundParameters.ContainsKey($_.Name))
})
if ($invalid.Count) {
    throw "Invalid paths: $($invalid.Name -join ', '). Run .\Compare.ps1 -CheckPaths to inspect them."
}

foreach ($name in $builds.Keys) {
    if (!$PSBoundParameters.ContainsKey($name)) {
        Build-BloodProgram $builds[$name] $paths[$name]
    }
}
$work = Join-Path $paths.TempRoot ("ea-compare-" + [Guid]::NewGuid().ToString('N'))
$bloodOutput = Join-Path $work 'blood.csv'
$javaOutput = Join-Path $work 'java.csv'
New-Item -ItemType Directory -Path $work -ErrorAction Stop | Out-Null
try {
    & $paths.JavacExe -d $work $paths.JavaSource
    if ($LASTEXITCODE) { throw 'Java compilation failed' }
    $order = if ($First -eq 'Java') { 'Java' } else { 'Blood' }
    & $paths.CompareExe $paths.UnzipExe $paths.SourceFile $bloodOutput $paths.JavaExe $work $javaOutput $order
    if ($LASTEXITCODE) { throw 'Comparison failed' }
    $expected = if ($paths.Reference) {
        (Get-FileHash -LiteralPath $paths.Reference -Algorithm SHA256).Hash
    } else {
        Get-GzipHash $paths.SourceFile
    }
    foreach ($file in @($bloodOutput, $javaOutput)) {
        if ((Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash -ne $expected) {
            throw "SHA-256 mismatch for $file"
        }
    }
    Write-Output "All three hashes match. $((Get-Item -LiteralPath $bloodOutput).Length) bytes. SHA-256 $expected"
} finally {
    if ([IO.Path]::GetDirectoryName($work).TrimEnd('\') -eq $paths.TempRoot.TrimEnd('\') -and
        [IO.Path]::GetFileName($work).StartsWith('ea-compare-')) {
        Remove-Item -LiteralPath $work -Recurse -Force
    }
}
