#Requires -Version 5.1
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('Codex','ClaudeCode')]
    [string] $Client,
    [string] $Executable = (Join-Path $env:LOCALAPPDATA 'Programs\OpenSkiTime\Cli\openskitime.exe'),
    [Guid] $Instance = [Guid]::Empty,
    [switch] $EnableMcp
)

$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $false
$protocol = (Get-Content -LiteralPath (Join-Path $PSScriptRoot 'compatibility.json') -Raw | ConvertFrom-Json).protocol
if ($protocol -isnot [int] -and $protocol -isnot [long] -or $protocol -lt 1) { throw 'Invalid protocol in compatibility.json.' }
if ($env:OS -ne 'Windows_NT') { throw 'This installer is for the Windows desktop application.' }
if ($Executable -notmatch '^[A-Za-z]:[\\/]' -or [IO.Path]::GetFileName($Executable) -ne 'openskitime.exe' -or
    !(Test-Path -LiteralPath $Executable -PathType Leaf)) {
    throw 'Install OpenSkiTime or give the full path of its Cli\openskitime.exe with -Executable.'
}
$Executable = (Get-Item -LiteralPath $Executable).FullName
$useCodex = $Client -eq 'Codex'
$clientCommand = if ($useCodex) { 'codex' } else { 'claude' }
if ($EnableMcp) { $null = Get-Command $clientCommand -ErrorAction Stop }
$profileRoot = if ($useCodex) {
    if ($env:CODEX_HOME) { $env:CODEX_HOME } else { Join-Path $env:USERPROFILE '.codex' }
} else {
    if ($env:CLAUDE_CONFIG_DIR) { $env:CLAUDE_CONFIG_DIR } else { Join-Path $env:USERPROFILE '.claude' }
}
if ($profileRoot -notmatch '^[A-Za-z]:[\\/]') { throw 'Use an absolute local path for the client configuration directory.' }

function Test-OpenSkiTimeAccess {
    $options = @('doctor', '--json')
    if ($Instance -ne [Guid]::Empty) { $options += @('--instance', $Instance.ToString()) }
    # Windows PowerShell 5.1 turns redirected native stderr into error records,
    # even for warnings. Use the exit code and keep the setup log private.
    $ErrorActionPreference = 'Continue'
    $answer = & $Executable @options 2>$null
    $code = $LASTEXITCODE
    $ErrorActionPreference = 'Stop'
    if ($code -ne 0) {
        throw 'Check the desktop version, Settings > AI control > Allow read access, and the window ID. For multiple windows use openskitime instances and pass -Instance.'
    }
    $status = $answer | ConvertFrom-Json
    if ($status.protocol -ne $protocol -or $status.access -notin @('read', 'change') -or !$status.instance) {
        throw 'The desktop did not confirm compatible control access.'
    }
    return $status
}

function Test-OpenSkiTimeRegistration {
    # Never print the client's server configuration. Avoid replacing a custom entry with the same name.
    $arguments = @('mcp', 'get', 'openskitime')
    if ($useCodex) { $arguments += '--json' }
    $ErrorActionPreference = 'Continue'
    $result = & $clientCommand @arguments 2>&1
    $code = $LASTEXITCODE
    $ErrorActionPreference = 'Stop'
    $text = ($result | ForEach-Object { $_.ToString() }) -join [Environment]::NewLine
    if ($code -ne 0) {
        if ($text -match 'No MCP server named [''"]openskitime[''"]') { return $false }
        throw 'The client could not check its MCP registration. No server was replaced.'
    }
    if ($useCodex) {
        try { $config = ($result | Where-Object { $_ -is [string] }) -join [Environment]::NewLine | ConvertFrom-Json }
        catch { throw 'The client returned an unreadable MCP registration. No server was replaced.' }
        $transport = $config.transport
        $matchesApp = $config.enabled -and $transport.type -eq 'stdio' -and $transport.command -eq $Executable -and
            $transport.args -is [array] -and $transport.args.Count -eq 1 -and $transport.args[0] -ceq 'mcp' -and
            $null -eq $transport.env -and !$transport.env_vars -and !$transport.cwd -and
            $null -eq $config.enabled_tools -and $null -eq $config.disabled_tools
    } else {
        $matchesApp = $text -match ('(?m)^\s*Command:\s*' + [regex]::Escape($Executable) + '\s*$') -and
            $text -cmatch '(?m)^\s*Args:\s*mcp\s*$' -and $text -match '(?m)^\s*Scope:\s*User config' -and
            $text -match '(?m)^\s*Type:\s*stdio\s*$' -and $text -notmatch '(?m)^\s*Environment:' -and
            $text -match '(?m)^\s*Status:[^a-z\r\n]*(Connected\s*$|Not checked \(folder not trusted)'
    }
    if (!$matchesApp) { throw 'A different openskitime server is configured. Review it in your client before continuing.' }
    return $true
}

$status = Test-OpenSkiTimeAccess
$skillRoot = Join-Path $profileRoot 'skills'
# Save a copy of each version we install outside the client's skill directory.
# A matching copy lets a later checkout update that version without guessing
# whether a differing SKILL.md belongs to the operator.
$history = Join-Path $profileRoot 'openskitime-ai\versions'
$known = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'previous-skills.json') -Raw | ConvertFrom-Json
$pending = @()
$preserved = @()
foreach ($suffix in 'setup','prepare-race','start-lists','race-day','results-and-fis','reports-and-live','troubleshoot') {
    $name = 'openskitime-' + $suffix
    $source = Join-Path $PSScriptRoot "skills\$name\SKILL.md"
    $target = Join-Path $skillRoot $name
    $installed = Join-Path $target 'SKILL.md'
    $hash = (Get-FileHash -LiteralPath $source -Algorithm SHA256).Hash
    $versions = Join-Path $history $name
    $before = $null
    if (Test-Path -LiteralPath $target) {
        if (((Get-Item -LiteralPath $target -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) -or
            !(Test-Path -LiteralPath $installed -PathType Leaf) -or
            ((Get-Item -LiteralPath $installed -Force).Attributes -band [IO.FileAttributes]::ReparsePoint)) {
            throw "Check the existing folder for $name. Setup will not follow links or replace an incomplete skill."
        }
        $before = (Get-FileHash -LiteralPath $installed -Algorithm SHA256).Hash
        if ($before -ne $hash -and $before -notin $known.$name) {
            $saved = Join-Path $versions "$before.md"
            if (!(Test-Path -LiteralPath $saved -PathType Leaf) -or (Get-FileHash -LiteralPath $saved -Algorithm SHA256).Hash -ne $before) {
                $preserved += $name
                continue
            }
        }
    }
    $pending += [pscustomobject]@{ Source = $source; Target = $target; Installed = $installed; Versions = $versions; Hash = $hash; Before = $before }
}

# Keep the verified path available to the skills in future sessions without changing PATH.
$pathFile = Join-Path $skillRoot 'openskitime-setup\cli-path.txt'
$hasPath = Test-Path -LiteralPath $pathFile
if ($hasPath -and [IO.File]::ReadAllText($pathFile).TrimEnd() -ne $Executable) {
    throw 'The saved OpenSkiTime CLI path differs. Review cli-path.txt in the openskitime-setup skill before changing installations.'
}

if ($EnableMcp) {
    # Claude Code discovers project-level servers from its working directory. Check
    # the user's registration outside this checkout, which also ships a plugin.
    Push-Location -LiteralPath (Split-Path -Parent $Executable)
    try {
        if (!(Test-OpenSkiTimeRegistration)) {
            $add = if ($useCodex) { @('mcp', 'add', 'openskitime', '--', $Executable, 'mcp') }
                   else { @('mcp', 'add', '--scope', 'user', '--transport', 'stdio', 'openskitime', '--', $Executable, 'mcp') }
            $ErrorActionPreference = 'Continue'
            $null = & $clientCommand @add 2>$null
            $code = $LASTEXITCODE
            $ErrorActionPreference = 'Stop'
            if ($code -ne 0 -or !(Test-OpenSkiTimeRegistration)) { throw 'MCP registration was not confirmed.' }
        }
    }
    finally { Pop-Location }
}
function Save-SkillVersion([string] $file, [string] $hash, [string] $folder) {
    $copy = Join-Path $folder "$hash.md"
    if (!(Test-Path -LiteralPath $copy)) { [IO.File]::Copy($file, $copy, $false) }
    if ((Get-FileHash -LiteralPath $copy -Algorithm SHA256).Hash -ne $hash) { throw 'A saved skill version differs. Review the local backup.' }
}

$null = [IO.Directory]::CreateDirectory($skillRoot)
foreach ($item in $pending) {
    $null = [IO.Directory]::CreateDirectory($item.Versions)
    Save-SkillVersion $item.Source $item.Hash $item.Versions
    if (!$item.Before) {
        $null = New-Item -ItemType Directory -Path $item.Target
        [IO.File]::Copy($item.Source, $item.Installed, $false)
    } elseif ($item.Before -ne $item.Hash) {
        Save-SkillVersion $item.Installed $item.Before $item.Versions
        $temp = Join-Path $item.Target ([IO.Path]::GetRandomFileName())
        $backup = Join-Path $item.Versions ([IO.Path]::GetRandomFileName())
        [IO.File]::Copy($item.Source, $temp, $false)
        try {
            if ((Get-FileHash -LiteralPath $item.Installed -Algorithm SHA256).Hash -ne $item.Before) {
                throw 'A skill changed during setup. Run setup again to preserve the edit.'
            }
            [IO.File]::Replace($temp, $item.Installed, $backup)
            if ((Get-FileHash -LiteralPath $backup -Algorithm SHA256).Hash -ne $item.Before) {
                throw "A concurrent edit was saved at $backup. Review it before continuing."
            }
            [IO.File]::Delete($backup)
        } finally { [IO.File]::Delete($temp) }
    }
}

if (!$hasPath) {
    $stream = [IO.File]::Open($pathFile, [IO.FileMode]::CreateNew, [IO.FileAccess]::Write)
    try {
        $bytes = [Text.Encoding]::UTF8.GetBytes($Executable)
        $stream.Write($bytes, 0, $bytes.Length)
    } finally { $stream.Dispose() }
}

$Instance = [Guid]$status.instance
$confirmed = Test-OpenSkiTimeAccess
Write-Output "OpenSkiTime $($confirmed.version) confirmed $($confirmed.access) access. $Client can use the CLI."
if ($preserved) {
    Write-Output "Preserved local skills: $($preserved -join ', '). Compare them with the current checkout before using them."
} else { Write-Output 'All seven skills are current.' }
if ($EnableMcp) {
    Write-Output 'MCP registration confirmed. Check the status tool in a new conversation.'
}
