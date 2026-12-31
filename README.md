# BloodTests

I wanted to see how Blood and Java handled the same job on my Windows laptop.
Both programs read the **same gzip file** and write a new file. Blood uses
`std.compress.gzip.Decoder` and Java 21 uses `GZIPInputStream`. Both stream with
256 KiB buffers, cap the expanded output at 8 GiB and refuse to overwrite files.

## How I got the file

I downloaded the company dataset in CSV format from
[People Data Labs](https://www.peopledatalabs.com/data-lab/dataset/company-dataset).
The file I got was named `free_company_dataset.csv.zip`. The first two bytes were
`1F 8B`, the gzip signature. That explains why a ZIP reader found no files.

Keep the compressed file in Downloads. Follow the provider's download instructions
and terms. This repository does not redistribute the data. A newer release might
have a different hash. Use a trusted single-member gzip file.

## Run

On Windows x64, use PowerShell 5.1 or 7 with JDK 21 and a working Blood 0.0.26
toolchain on PATH (including Clang, LLD and Windows SDK libraries). Allow 12 GB of
temporary space for the two extracted copies of the original dataset. From the
repository root run

```powershell
.\Compare.ps1
```

The script builds missing or outdated Blood programs, compiles Java, runs both
extractors, and checks the SHA-256 of each output against an independent .NET
gzip stream. It removes both temporary outputs. No separate extraction step is needed.

## Optional settings

Edit [Compare.Paths.ps1](Compare.Paths.ps1) or pass individual overrides.

- `-SourceFile D:\data\input.gz` selects another gzip file.
- `-Reference D:\data\input.csv` verifies against an existing reference instead of decoding again.
- `-TempRoot D:\scratch` uses an existing directory for temporary outputs.
- `-CheckPaths` inspects paths without building or running. Missing default Blood executables are built on the first run.
- `-First Java` reverses the default Blood-first order.

For an offline smoke test, `.\tests\Test.ps1` generates a small fixture and tests
both orders, hash verification, corrupt data, truncation and overwrite protection.
The negative tests deliberately print errors.

## Original dataset

| Original input | Size in bytes |
| --- | ---: |
| Compressed download | 2,384,022,174 |
| Extracted CSV | 5,806,676,445 |

SHA-256 of my **extracted CSV** was
`3dcb2bdc34c6e068c04317ee7b27f509a533e8d898ae60f957b5f7d520db189c`.

## What the numbers mean

The [Blood runner](runner/compare.blood) launches a fresh process for each program.
Windows GetProcessTimes provides elapsed time from process creation to exit and
the sum of kernel and user CPU time. K32GetProcessMemoryInfo supplies the peak
working set in KiB. This includes runtime and shared pages, so it is not a heap
measurement. Divide by 1,024 for MiB.

Startup, JVM initialization, decompression and disk I/O count toward elapsed time.
Compilation, reference preparation and SHA-256 verification happen outside those
timings. Only use results when all three hashes match. Repeat in both orders to
check for caching and background activity. Compare medians on the same machine
and record runtime versions. Earlier ZIP64 versus gzip measurements used a
different Java implementation and do not describe this test.
