#Requires -Version 5.1
[CmdletBinding()]
param(
    [string] $Executable = (Join-Path $env:LOCALAPPDATA 'Programs\OpenSkiTime\Cli\openskitime.exe'),
    [string] $Destination = (Join-Path $PSScriptRoot '..\dist\codex')
)

$ErrorActionPreference = 'Stop'
if ($Executable -notmatch '^[A-Za-z]:[\\/]' -or [IO.Path]::GetFileName($Executable) -ne 'openskitime.exe' -or
    !(Test-Path -LiteralPath $Executable -PathType Leaf)) {
    throw 'Give the full local path of the installed Cli\openskitime.exe.'
}
$root = Split-Path -Parent $PSScriptRoot
$folder = (New-Item -ItemType Directory -Path $Destination).FullName
$marketplace = (New-Item -ItemType Directory -Path (Join-Path $folder '.agents\plugins')).FullName
Copy-Item -LiteralPath (Join-Path $root '.agents\plugins\marketplace.json') -Destination $marketplace
Copy-Item -LiteralPath (Join-Path $root 'plugin.json') -Destination $folder
Copy-Item -LiteralPath (Join-Path $root 'skills') -Destination $folder -Recurse
$config = [ordered]@{
    '$schema' = 'https://agent-plugins.org/schemas/1.0.0/mcp.schema.json'
    mcpServers = @{
        openskitime = @{ type = 'stdio'; command = (Get-Item -LiteralPath $Executable).FullName; args = @('mcp') }
    }
}
[IO.File]::WriteAllText((Join-Path $folder 'mcp.json'), ($config | ConvertTo-Json -Depth 6), [Text.UTF8Encoding]::new($false))
Write-Output $folder
