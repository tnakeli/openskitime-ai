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

# Keep the verified path available to the skills in future sessions without changing PATH.
$pathFile = Join-Path $skillRoot 'openskitime-setup\cli-path.txt'
$hasPath = Test-Path -LiteralPath $pathFile
if ($hasPath -and [IO.File]::ReadAllText($pathFile) -ne $Executable) {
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
$null = [IO.Directory]::CreateDirectory($skillRoot)
foreach ($item in $pending) {
    $null = New-Item -ItemType Directory -Path $item.Target
    [IO.File]::Copy($item.Source, (Join-Path $item.Target 'SKILL.md'), $false)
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
Write-Output "OpenSkiTime $($confirmed.version) confirmed $($confirmed.access) access. $Client can use the CLI and seven skills."
if ($EnableMcp) {
    Write-Output 'MCP registration confirmed. Check the status tool in a new conversation.'
}
