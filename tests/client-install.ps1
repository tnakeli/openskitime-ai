#Requires -Version 7.6
# Launch a new PowerShell process for the disposable client profiles.
param([Parameter(Mandatory = $true)][string] $Application, [switch] $Child)
$ErrorActionPreference = 'Stop'
if (!$IsWindows) { throw 'This smoke test needs Windows.' }
$root = (Get-Item -LiteralPath $Application).FullName
if (!$Child) {
    & (Join-Path $PSHOME 'pwsh.exe') -NoProfile -File $PSCommandPath -Application $root -Child
    if ($LASTEXITCODE -ne 0) { throw 'Client smoke test failed.' }
    return
}
$installer = Join-Path $PSScriptRoot '../setup.ps1'
$cli = Join-Path $root 'src/OpenSkiTime.Cli/bin/Release/net10.0/openskitime.exe'
Set-Location -LiteralPath (Split-Path -Parent $PSScriptRoot)

$clientHome = (New-Item -ItemType Directory -Path (Join-Path $env:TEMP ('openskitime-client-test-' + [Guid]::NewGuid().ToString('N')))).FullName
$env:CLAUDE_CONFIG_DIR = Join-Path $clientHome '.claude'
$env:CODEX_HOME = Join-Path $clientHome '.codex'
$env:OPENSKITIME_LOCAL_DATA = Join-Path $clientHome 'ost'
$env:CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC='1'
$env:DISABLE_AUTOUPDATER='1'
$env:DISABLE_TELEMETRY='1'
$env:USERPROFILE=$clientHome
$env:HOME=$clientHome
$env:APPDATA=Join-Path $clientHome 'Roaming'
$env:LOCALAPPDATA=Join-Path $clientHome 'Local'
foreach ($folder in @($env:CLAUDE_CONFIG_DIR,$env:CODEX_HOME,$env:OPENSKITIME_LOCAL_DATA,$env:APPDATA,$env:LOCALAPPDATA)){New-Item -ItemType Directory -Path $folder | Out-Null}

# The real OpenSkiTime pipe and CLI exchange only a synthetic app.status.
$tests=Join-Path $root 'tests/OpenSkiTime.Tests/bin/Release/net10.0'
$contracts=Join-Path $tests 'OpenSkiTime.Control.Contracts.dll'
$control=Join-Path $tests 'OpenSkiTime.Control.dll'
Add-Type -Path $contracts
Add-Type -Path $control
$refs = @((Get-ChildItem (Join-Path $PSHOME 'ref/*.dll')).FullName) + @($contracts,$control)
Add-Type -ReferencedAssemblies $refs -CompilerOptions '/nowarn:1701' -TypeDefinition @'
using OpenSkiTime.AiControl;
using System;
using System.Text.Json;
using System.Threading;
using System.Threading.Tasks;
public class SetupSmokeDispatcher : IControlDispatcher {
 public string SeriesName => null;
 public Guid Instance { get; set; }
 public Task<ControlReply> ExecuteAsync(ControlHello client, ControlRequest request, CancellationToken ct) {
 if (request.Command != "app.status") throw new Exception("Unexpected action");
 return Task.FromResult(new ControlReply(request.Id,JsonSerializer.SerializeToElement(new { instance=Instance, access="read", series="must not appear" })));
 }
}
'@
$dispatch=[SetupSmokeDispatcher]::new()
$server=[OpenSkiTime.AiControl.ControlHost]::new($env:OPENSKITIME_LOCAL_DATA,$dispatch)
try {
 $dispatch.Instance=$server.Record.Instance
 foreach ($c in @('Codex','ClaudeCode')) {
  foreach ($n in 1,2) {
   $output = & $installer -Client $c -Executable $cli
   if ($output -match 'must not appear' -or !($output -match 'confirmed read access')) { throw 'Unexpected setup log' }
  }
  $config=if ($c -eq 'Codex') {$env:CODEX_HOME} else {$env:CLAUDE_CONFIG_DIR}
  if ((Get-ChildItem -LiteralPath (Join-Path $config 'skills') -Directory).Count -ne 7){throw "Skills missing for $c"}
  $custom=Join-Path $config 'skills/openskitime-setup/SKILL.md'
  Set-Content -LiteralPath $custom -Value 'preserve this edit'
  try { & $installer -Client $c -Executable $cli; throw 'expected a refusal' } catch { if ($_.Exception.Message -notlike 'Existing skill * differs.*'){throw} }
  if ((Get-Content -LiteralPath $custom) -ne 'preserve this edit') {throw 'custom skill overwritten'}
  Write-Host "$c installation, repeat and collision tests passed."
 }
} finally { $null = $server.DisposeAsync().AsTask().GetAwaiter().GetResult() }
