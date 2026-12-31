# No network or downloaded dataset needed.
$ErrorActionPreference = 'Stop'
$script = Join-Path $PSScriptRoot '..\Compare.ps1'
$baseline = & $script -CheckPaths
$override = & $script -CheckPaths -SourceFile $PSCommandPath -Reference $PSScriptRoot -TempRoot $PSCommandPath
$byName = @{}
foreach ($row in $override) { $byName[$row.Name] = $row }
if (!$byName.SourceFile.Valid -or $byName.SourceFile.Path -ne $PSCommandPath) { throw 'Source override failed' }
if ($byName.Reference.Valid -or $byName.TempRoot.Valid) { throw 'File and directory checks failed' }
foreach ($row in $baseline) {
    if ($row.Name -in 'SourceFile','Reference','TempRoot') { continue }
    if ($byName[$row.Name].Path -ne $row.Path) { throw "Unexpected change to $($row.Name)" }
}
Write-Output 'Independent path checks passed.'
$paths = & "$PSScriptRoot\..\Compare.Paths.ps1"
$root = Join-Path $paths.TempRoot ("BloodTests fixture " + [Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $root -ErrorAction Stop | Out-Null
try {
    $data = New-Object byte[] 786449
    [Random]::new(42).NextBytes($data)
    $reference = Join-Path $root 'original.bin'
    $source = Join-Path $root 'sample.gz'
    [IO.File]::WriteAllBytes($reference, $data)
    $stream = [IO.Compression.GZipStream]::new([IO.File]::Create($source), [IO.Compression.CompressionMode]::Compress)
    try { $stream.Write($data, 0, $data.Length) } finally { $stream.Dispose() }
    & "$PSScriptRoot\..\Compare.ps1" -SourceFile $source -TempRoot $root
    foreach ($first in 'Blood', 'Java') {
        & "$PSScriptRoot\..\Compare.ps1" -SourceFile $source -Reference $reference -First $first -TempRoot $root
    }
    & $paths.JavacExe -d $root $paths.JavaSource
    if ($LASTEXITCODE) { throw 'Compilation failed' }
    $bytes = [IO.File]::ReadAllBytes($source)
    $bad = Join-Path $root 'corrupt.gz'
    $short = Join-Path $root 'truncated.gz'
    [IO.File]::WriteAllBytes($short, [byte[]]$bytes[0..($bytes.Length-10)])
    $bytes[-8] = $bytes[-8] -bxor 1
    [IO.File]::WriteAllBytes($bad, $bytes)
    $target = Join-Path $root 'output'
    foreach ($program in 'Blood','Java') {
        foreach ($file in $bad,$short,$source) {
            if ($file -eq $source) { [IO.File]::WriteAllText($target, 'keep') }
            if ($program -eq 'Blood') {
                & $paths.UnzipExe $file $target
            } else {
                & $paths.JavaExe -cp $root Gunzip $file $target
            }
            if ($LASTEXITCODE -ne 1) { throw "$program did not reject $file as expected" }
            if ($file -eq $source) {
                if ([IO.File]::ReadAllText($target) -ne 'keep') { throw "$program changed existing output" }
                Remove-Item -LiteralPath $target
            } elseif (Test-Path -LiteralPath $target) {
                throw "$program left partial output"
            }
        }
    }
    Write-Output 'Both run orders, SHA-256, CRC failure, truncation and overwrite checks passed.'
} finally {
    if ([IO.Path]::GetDirectoryName($root).TrimEnd('\') -eq $paths.TempRoot.TrimEnd('\') -and
        [IO.Path]::GetFileName($root).StartsWith('BloodTests fixture ')) {
        Remove-Item -LiteralPath $root -Recurse -Force
    }
}
