param(
    [string]$OutputRoot
)

$ErrorActionPreference = "Stop"

$projectRoot = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot ".."))
$tocPath = Join-Path $projectRoot "SxUpgrades.toc"
if (-not (Test-Path -LiteralPath $tocPath)) {
    throw "SxUpgrades.toc was not found."
}

if ([string]::IsNullOrWhiteSpace($OutputRoot)) {
    $OutputRoot = Join-Path $projectRoot "dist"
}
$OutputRoot = [System.IO.Path]::GetFullPath($OutputRoot)

function Assert-ChildPath {
    param(
        [string]$Path,
        [string]$Root,
        [string]$Label
    )

    $fullPath = [System.IO.Path]::GetFullPath($Path)
    $fullRoot = [System.IO.Path]::GetFullPath($Root)
    $prefix = $fullRoot.TrimEnd([System.IO.Path]::DirectorySeparatorChar) +
        [System.IO.Path]::DirectorySeparatorChar
    if (-not $fullPath.StartsWith($prefix, [System.StringComparison]::OrdinalIgnoreCase)) {
        throw "$Label escaped its expected root: $fullPath"
    }
    return $fullPath
}

$versionLine = Get-Content -LiteralPath $tocPath |
    Where-Object { $_ -match '^## Version:\s*(.+?)\s*$' } |
    Select-Object -First 1
if (-not $versionLine -or $versionLine -notmatch '^## Version:\s*(.+?)\s*$') {
    throw "The addon version is missing from SxUpgrades.toc."
}
$version = $Matches[1]

$stagingRoot = Assert-ChildPath `
    -Path (Join-Path $OutputRoot ".staging-SxUpgrades-$version") `
    -Root $OutputRoot `
    -Label "Staging directory"
$stagingAddonRoot = Assert-ChildPath `
    -Path (Join-Path $stagingRoot "SxUpgrades") `
    -Root $stagingRoot `
    -Label "Staged addon directory"
$archivePath = Assert-ChildPath `
    -Path (Join-Path $OutputRoot "SxUpgrades-$version.zip") `
    -Root $OutputRoot `
    -Label "Release archive"

if (-not (Test-Path -LiteralPath $OutputRoot)) {
    New-Item -ItemType Directory -Path $OutputRoot | Out-Null
}
if (Test-Path -LiteralPath $stagingRoot) {
    Remove-Item -LiteralPath $stagingRoot -Recurse -Force
}
if (Test-Path -LiteralPath $archivePath) {
    Remove-Item -LiteralPath $archivePath -Force
}
New-Item -ItemType Directory -Path $stagingAddonRoot | Out-Null

$runtimeFiles = @("SxUpgrades.toc")
foreach ($line in Get-Content -LiteralPath $tocPath) {
    $entry = $line.Trim()
    if ($entry -and -not $entry.StartsWith("##")) {
        $runtimeFiles += $entry
    }
}

$noticeFiles = @(
    "README.md",
    "CHANGELOG.md",
    "LICENSE",
    "LICENSES.md",
    "Media\MinimapIcon.tga",
    "Media\StatusMissing.tga",
    "Media\StatusOwned.tga",
    "Media\StatusUnknown.tga",
    "Data\TBC\README.md",
    "Data\TBC\COPYING-AtlasLoot-GPL-2.0.txt"
)

$releaseFiles = @($runtimeFiles + $noticeFiles | Sort-Object -Unique)
foreach ($relativePath in $releaseFiles) {
    $sourcePath = Assert-ChildPath `
        -Path (Join-Path $projectRoot $relativePath) `
        -Root $projectRoot `
        -Label "Release source"
    if (-not (Test-Path -LiteralPath $sourcePath -PathType Leaf)) {
        throw "Release file is missing: $relativePath"
    }

    $targetPath = Assert-ChildPath `
        -Path (Join-Path $stagingAddonRoot $relativePath) `
        -Root $stagingAddonRoot `
        -Label "Release target"
    $targetDirectory = Split-Path -Parent $targetPath
    if (-not (Test-Path -LiteralPath $targetDirectory)) {
        New-Item -ItemType Directory -Path $targetDirectory | Out-Null
    }

    Copy-Item -LiteralPath $sourcePath -Destination $targetPath
    $sourceHash = (Get-FileHash -Algorithm SHA256 -LiteralPath $sourcePath).Hash
    $targetHash = (Get-FileHash -Algorithm SHA256 -LiteralPath $targetPath).Hash
    if ($sourceHash -ne $targetHash) {
        throw "Staged file hash mismatch: $relativePath"
    }
}

Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

$archiveStream = [System.IO.File]::Open(
    $archivePath,
    [System.IO.FileMode]::CreateNew,
    [System.IO.FileAccess]::ReadWrite,
    [System.IO.FileShare]::None
)
try {
    $archive = New-Object System.IO.Compression.ZipArchive(
        $archiveStream,
        [System.IO.Compression.ZipArchiveMode]::Create,
        $false
    )
    try {
        foreach ($relativePath in $releaseFiles) {
            $stagedPath = Assert-ChildPath `
                -Path (Join-Path $stagingAddonRoot $relativePath) `
                -Root $stagingAddonRoot `
                -Label "Staged release file"
            $entryName = "SxUpgrades/" + ($relativePath -replace '\\', '/')
            $entry = $archive.CreateEntry(
                $entryName,
                [System.IO.Compression.CompressionLevel]::Optimal
            )

            $sourceStream = [System.IO.File]::OpenRead($stagedPath)
            try {
                $entryStream = $entry.Open()
                try {
                    $sourceStream.CopyTo($entryStream)
                }
                finally {
                    $entryStream.Dispose()
                }
            }
            finally {
                $sourceStream.Dispose()
            }
        }
    }
    finally {
        $archive.Dispose()
    }
}
finally {
    $archiveStream.Dispose()
}

$archiveHash = (Get-FileHash -Algorithm SHA256 -LiteralPath $archivePath).Hash
$fileCount = $releaseFiles.Count

Remove-Item -LiteralPath $stagingRoot -Recurse -Force

Write-Output "Built SxUpgrades ${version}: $fileCount files"
Write-Output "Archive: $archivePath"
Write-Output "SHA256: $archiveHash"
