#Requires -Version 5.1
# Run in a fresh process. Git only talks to a local fixture.
$ErrorActionPreference = 'Stop'
$root = Join-Path $env:TEMP ('openskitime-sync-' + [Guid]::NewGuid().ToString('N'))
$env:LOCALAPPDATA = $root
$remote = Join-Path $root 'remote'
$null = [IO.Directory]::CreateDirectory($remote)
$sync = Join-Path $PSScriptRoot '..\sync.ps1'
$official = 'https://github.com/tnakeli/openskitime-ai.git'
$env:GIT_CONFIG_COUNT = '1'
$env:GIT_CONFIG_KEY_0 = "url.$remote.insteadOf"
$env:GIT_CONFIG_VALUE_0 = $official
$env:GIT_ALLOW_PROTOCOL = 'file'
$env:GIT_AUTHOR_NAME = $env:GIT_COMMITTER_NAME = 'Test'
$env:GIT_AUTHOR_EMAIL = $env:GIT_COMMITTER_EMAIL = 'fixture@example.invalid'
git init -q -b main $remote
$null = [IO.Directory]::CreateDirectory((Join-Path $remote 'skills\openskitime-setup'))
$files = @('setup.ps1','compatibility.json','AGENTS.md','skills/openskitime-setup/SKILL.md')
foreach ($file in $files) {
    [IO.File]::WriteAllText((Join-Path $remote $file), 'first')
}
git -C $remote add --force -- @files
if ($LASTEXITCODE) { throw 'Cannot stage the test files' }
git -C $remote commit -q -m first
if ($LASTEXITCODE -or @(git -C $remote ls-files).Count -ne $files.Count) { throw 'Incomplete Git fixture' }
# Windows runners can have several git.exe locations. Only the first should run.
[IO.File]::WriteAllText((Join-Path $root 'git.exe'), '')
$env:PATH += ";$root"
if (@(Get-Command git.exe -CommandType Application).Count -lt 2) { throw 'Expected two Git paths' }
Write-Output "Testing first clone"
$copy = & $sync 2>&1
if ($copy -ne (Join-Path $root 'OpenSkiTime\AI\openskitime-ai')) { throw 'Unexpected clone path' }
[IO.File]::WriteAllText((Join-Path $remote 'AGENTS.md'), 'second')
git -C $remote commit -q -am second
Write-Output 'Testing update'
$null = & $sync
$readme = Join-Path $copy 'AGENTS.md'
if ([IO.File]::ReadAllText($readme) -ne 'second') { throw 'Missing update' }
$env:GIT_CONFIG_KEY_0 = "url.$root/missing.insteadOf"
try { $null = & $sync 2>&1; throw 'Expected an offline error' } catch {
    if ($_.Exception.Message -notlike 'Update unavailable*offline.*') { throw }
}
if ([IO.File]::ReadAllText($readme) -ne 'second') { throw 'Lost offline copy' }
$env:GIT_CONFIG_KEY_0 = "url.$remote.insteadOf"
[IO.File]::WriteAllText($readme, 'keep')
try { & $sync; throw 'Expected a dirty checkout refusal' } catch {
    if ($_.Exception.Message -notlike 'Local changes*') { throw }
}
if ([IO.File]::ReadAllText($readme) -ne 'keep') { throw 'Lost edits' }
git -C $copy remote set-url origin https://example.invalid/another
try { & $sync; throw 'Expected an origin refusal' } catch {
    if ($_.Exception.Message -notlike 'The OpenSkiTime AI origin differs*') { throw }
}
$zip = Join-Path $root 'main.zip'
# Build the ZIP independently of Git, using the entry paths of a GitHub archive.
Write-Output 'Testing ZIP extraction'
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
$archive = [IO.Compression.ZipFile]::Open($zip, [IO.Compression.ZipArchiveMode]::Create)
try {
    foreach ($file in $files) {
        $null = [IO.Compression.ZipFileExtensions]::CreateEntryFromFile($archive, (Join-Path $remote $file), "openskitime-ai-main/$file")
    }
} finally { $archive.Dispose() }
$env:PATH = "$env:SystemRoot\System32"
$one = & $sync -Archive $zip
[IO.File]::WriteAllText((Join-Path $one 'AGENTS.md'), 'custom')
$two = & $sync -Archive $zip
if ($one -eq $two -or [IO.File]::ReadAllText((Join-Path $one 'AGENTS.md')) -ne 'custom' -or
    [IO.File]::ReadAllText((Join-Path $two 'AGENTS.md')) -ne 'second') { throw 'ZIP update changed the existing copy' }
Write-Output 'Local clone, update, edited checkout, origin and ZIP checks passed.'
