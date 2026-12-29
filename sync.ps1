#Requires -Version 5.1
# Fetch instructions only. Inspect the returned checkout before running setup.ps1.
[CmdletBinding()]
param([string] $Archive)

$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $false
$official = 'https://github.com/tnakeli/openskitime-ai.git'
$root = Join-Path $env:LOCALAPPDATA 'OpenSkiTime\AI'
$checkout = Join-Path $root 'openskitime-ai'
$null = [IO.Directory]::CreateDirectory($root)

if ($Archive) {
    # GitHub's main.zip has one top-level directory. Extract to a fresh folder
    # every time so even an edited copy from a previous download stays intact.
    $zip = (Get-Item -LiteralPath $Archive).FullName
    $folder = Join-Path $root ('zip-' + [Guid]::NewGuid().ToString('N'))
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    [IO.Compression.ZipFile]::ExtractToDirectory($zip, $folder)
    $checkout = Join-Path $folder 'openskitime-ai-main'
} else {
    $git = (Get-Command git.exe -CommandType Application -ErrorAction SilentlyContinue).Source
    if (!$git) { throw 'Download main.zip from tnakeli/openskitime-ai and run sync.ps1 -Archive with its path.' }
    if (!(Test-Path -LiteralPath $checkout)) {
        & $git clone --quiet --branch main -- $official $checkout
        if ($LASTEXITCODE) { throw 'Cannot clone OpenSkiTime AI. Check the connection or use the official ZIP.' }
    } else {
        $metadata = Join-Path $checkout '.git'
        if (!(Test-Path -LiteralPath $metadata -PathType Container) -or
            ((Get-Item -LiteralPath $checkout -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) -or
            ((Get-Item -LiteralPath $metadata -Force).Attributes -band [IO.FileAttributes]::ReparsePoint)) {
            throw 'The local folder is not a regular Git checkout. Keep it and review the folder before updating.'
        }
        $origin = & $git -C $checkout config --get-all remote.origin.url
        if ($LASTEXITCODE -or $origin -isnot [string] -or $origin -cne $official) { throw 'The OpenSkiTime AI origin differs. No update was made.' }
        $branch = & $git -C $checkout branch --show-current
        if ($LASTEXITCODE -or $branch -cne 'main') { throw 'The local branch is not main. No update was made.' }
        $edits = & $git -C $checkout status --porcelain --untracked-files=all --ignored
        if ($LASTEXITCODE -or $edits) { throw 'Local changes in OpenSkiTime AI. Keep them and review the checkout before updating.' }
        & $git -C $checkout fetch --quiet --no-tags origin refs/heads/main
        if ($LASTEXITCODE) { throw 'Update unavailable. You can keep using the installed skills offline.' }
        & $git -C $checkout merge-base --is-ancestor HEAD FETCH_HEAD
        if ($LASTEXITCODE) { throw 'Local commits differ from the official main branch. No update was made.' }
        & $git -C $checkout merge --quiet --ff-only FETCH_HEAD | Out-Null
        if ($LASTEXITCODE) { throw 'Fast-forward update failed. Inspect the local checkout.' }
    }
}

foreach ($file in 'setup.ps1','compatibility.json','AGENTS.md','skills\openskitime-setup\SKILL.md') {
    if (!(Test-Path -LiteralPath (Join-Path $checkout $file) -PathType Leaf)) { throw 'Incomplete OpenSkiTime AI checkout.' }
}
Write-Output $checkout
