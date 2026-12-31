# Local defaults. Override individual values with the matching Compare.ps1 parameter.
[ordered]@{
    SourceFile = "$HOME\Downloads\free_company_dataset.csv.zip"
    Reference  = $null  # Optional path to a separately extracted file.
    JavaSource = "$PSScriptRoot\java\Gunzip.java"
    UnzipExe   = "$PSScriptRoot\blood\unzip.exe"
    CompareExe = "$PSScriptRoot\runner\compare.exe"
    JavaExe    = (Get-Command java.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1).Source
    JavacExe   = (Get-Command javac.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1).Source
    TempRoot   = [IO.Path]::GetTempPath()
}
