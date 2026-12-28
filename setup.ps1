#Requires -Version 5.1
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('Codex','ClaudeCode')]
    [string] $Client,
    [string] $Executable = (Join-Path $env:LOCALAPPDATA 'Programs\OpenSkiTime\Cli\openskitime.exe'),
    [Guid] $Instance = [Guid]::Empty
)

$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $false
if ($env:OS -ne 'Windows_NT') { throw 'This installer is for the Windows desktop application.' }
if ($Executable -notmatch '^[A-Za-z]:[\\/]' -or [IO.Path]::GetFileName($Executable) -ne 'openskitime.exe' -or
    !(Test-Path -LiteralPath $Executable -PathType Leaf)) {
    throw 'Install OpenSkiTime or give the full path of its Cli\openskitime.exe with -Executable.'
}
$Executable = (Get-Item -LiteralPath $Executable).FullName
$useCodex = $Client -eq 'Codex'
$clientCommand = if ($useCodex) { 'codex' } else { 'claude' }
$null = Get-Command $clientCommand -ErrorAction Stop
$profileRoot = if ($useCodex) {
    if ($env:CODEX_HOME) { $env:CODEX_HOME } else { Join-Path $env:USERPROFILE '.codex' }
} else {
    if ($env:CLAUDE_CONFIG_DIR) { $env:CLAUDE_CONFIG_DIR } else { Join-Path $env:USERPROFILE '.claude' }
}
if ($profileRoot -notmatch '^[A-Za-z]:[\\/]') { throw 'Use an absolute local path for the client configuration directory.' }

function Test-OpenSkiTimeAccess {
    $options = @('doctor', '--json')
    if ($Instance -ne [Guid]::Empty) { $options += @('--instance', $Instance.ToString()) }
    $answer = & $Executable @options
    if ($LASTEXITCODE -ne 0) {
        throw 'Check the desktop version, Settings > AI control > Allow read access, and the window ID. For multiple windows use openskitime instances and pass -Instance.'
    }
    $status = $answer | ConvertFrom-Json
    if ($status.protocol -ne 1 -or $status.access -notin @('read', 'change') -or !$status.instance) {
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
        $config = ($result | Where-Object { $_ -is [string] }) -join [Environment]::NewLine | ConvertFrom-Json
        $matchesApp = $config.enabled -and $config.transport.type -eq 'stdio' -and
            $config.transport.command -eq $Executable -and @($config.transport.args).Count -eq 1 -and $config.transport.args[0] -eq 'mcp'
    } else {
        $matchesApp = $text -match ('(?m)^\s*Command:\s*' + [regex]::Escape($Executable) + '\s*$') -and
            $text -match '(?m)^\s*Args:\s*mcp\s*$' -and $text -match '(?m)^\s*Scope:\s*User config'
    }
    if (!$matchesApp) { throw 'A different openskitime server is configured. Review it in your client before continuing.' }
    return $true
}

$status = Test-OpenSkiTimeAccess
$skillRoot = Join-Path $profileRoot 'skills'
$pending = @()
foreach ($suffix in 'setup','prepare-race','start-lists','race-day','results-and-fis','reports-and-live','troubleshoot') {
    $name = 'openskitime-' + $suffix
    $source = Join-Path $PSScriptRoot "skills\$name\SKILL.md"
    $target = Join-Path $skillRoot $name
    $hash = (Get-FileHash -LiteralPath $source -Algorithm SHA256).Hash
    if (Test-Path -LiteralPath $target) {
        $installed = Join-Path $target 'SKILL.md'
        if (!(Test-Path -LiteralPath $installed -PathType Leaf) -or
            (Get-FileHash -LiteralPath $installed -Algorithm SHA256).Hash -ne $hash) {
            throw "Existing skill $name differs. Review your copy before installing. It was left unchanged."
        }
    } else {
        $pending += [pscustomobject]@{ Source = $source; Target = $target }
    }
}

# Claude Code discovers project-level servers from its working directory. Check
# the user's registration outside this checkout, which also ships a plugin.
Push-Location -LiteralPath (Split-Path -Parent $Executable)
try {
    if (!(Test-OpenSkiTimeRegistration)) {
        $add = if ($useCodex) { @('mcp', 'add', 'openskitime', '--', $Executable, 'mcp') }
               else { @('mcp', 'add', '--scope', 'user', '--transport', 'stdio', 'openskitime', '--', $Executable, 'mcp') }
        $null = & $clientCommand @add
        if ($LASTEXITCODE -ne 0 -or !(Test-OpenSkiTimeRegistration)) { throw 'MCP registration was not confirmed.' }
    }
}
finally { Pop-Location }
$null = [IO.Directory]::CreateDirectory($skillRoot)
foreach ($item in $pending) {
    $null = New-Item -ItemType Directory -Path $item.Target
    [IO.File]::Copy($item.Source, (Join-Path $item.Target 'SKILL.md'), $false)
}

$Instance = [Guid]$status.instance
$confirmed = Test-OpenSkiTimeAccess
Write-Output "OpenSkiTime $($confirmed.version) confirmed $($confirmed.access) access. $Client has the local MCP registration and seven skills. Start a new conversation and check the status tool."
