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

# The minimum supported shell treats stderr differently when output is captured.
$env:OST_TEST_INSTALLER = $installer
$env:OST_TEST_CLI = $cli
function Test-WindowsPowerShellSetup([string] $expectedError) {
 $env:OST_TEST_ERROR = $expectedError
 powershell.exe -NoProfile -NonInteractive -ExecutionPolicy RemoteSigned -Command @'
$ErrorActionPreference = 'Stop'
try {
 $result = & $env:OST_TEST_INSTALLER -Client Codex -Executable $env:OST_TEST_CLI 2>&1
 if ($env:OST_TEST_ERROR -or !($result -match 'confirmed read access')) { throw 'Unexpected installation outcome' }
 $pathFile = Join-Path $env:CODEX_HOME 'skills/openskitime-setup/cli-path.txt'
 $cli = Get-Content -LiteralPath $pathFile -Raw -Encoding UTF8
 if ($cli -cne $env:OST_TEST_CLI -or !((& $cli doctor --json | ConvertFrom-Json).access -eq 'read')) { throw 'Windows PowerShell lost the saved CLI path' }
} catch {
 if (!$env:OST_TEST_ERROR -or $_.Exception.Message -notlike $env:OST_TEST_ERROR) { throw }
}
exit 0
'@
 if ($LASTEXITCODE) {throw "Windows PowerShell setup check failed (expected error pattern '$expectedError')"}
}
Test-WindowsPowerShellSetup 'Check the desktop version*'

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
function Test-OfflineSkills {
    # Assemble an archive from the working files. The client sees no Git,
    # client binaries, GitHub or desktop source checkout during installation.
    $archive = Join-Path $clientHome 'main.zip'
    $zip = [IO.Compression.ZipFile]::Open($archive, [IO.Compression.ZipArchiveMode]::Create)
    try {
        $sources = @(git ls-files)
        if ($LASTEXITCODE -ne 0 -or !$sources) { throw 'Cannot prepare companion ZIP fixture.' }
        foreach ($file in $sources) {
            $null = [IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, (Get-Item -LiteralPath $file).FullName, "openskitime-ai-main/$file")
        }
    } finally { $zip.Dispose() }

    $oldPath = $env:PATH
    $codex = $env:CODEX_HOME
    $claude = $env:CLAUDE_CONFIG_DIR
    $sync = Join-Path $PSScriptRoot '..\sync.ps1'
    Push-Location -LiteralPath $clientHome
    try {
        $env:PATH = "$env:SystemRoot\System32"
        if (Get-Command git.exe -ErrorAction SilentlyContinue) { throw 'Git still available in the offline test.' }
        function Invoke-WebRequest { throw 'Offline setup must not download anything.' }
        function Invoke-RestMethod { throw 'Offline setup must not call a web service.' }
        $copy = & $sync -Archive $archive
        $install = Join-Path $copy 'setup.ps1'
        $skills = @(Get-ChildItem -LiteralPath (Join-Path $copy 'skills') -Directory)
        if ($skills.Count -ne 7) { throw 'Incomplete companion archive.' }
        foreach ($client in 'Codex','ClaudeCode') {
            foreach ($legacy in $false,$true) {
                $homeDir = Join-Path $clientHome "offline-$client-$legacy"
                if ($client -eq 'Codex') { $env:CODEX_HOME = $homeDir } else { $env:CLAUDE_CONFIG_DIR = $homeDir }
                $skillDir = Join-Path $homeDir 'skills'
                $pathFile = Join-Path $skillDir 'openskitime-setup\cli-path.txt'
                $expected = @{}
                foreach ($skill in $skills) {
                    $file = Join-Path $skillDir "$($skill.Name)\SKILL.md"
                    $source = Join-Path $skill.FullName 'SKILL.md'
                    if ($legacy) {
                        $null = [IO.Directory]::CreateDirectory((Split-Path -Parent $file))
                        [IO.File]::WriteAllText($file, "Local $($skill.Name). Do not run setup.ps1.")
                        $source = $file
                    }
                    $expected[$file] = (Get-FileHash -LiteralPath $source).Hash
                }
                $saved = if ($legacy) { $cli + [Environment]::NewLine } else { $cli }
                if ($legacy) { [IO.File]::WriteAllText($pathFile, $saved) }
                foreach ($attempt in 1,2) {
                    $output = & $install -Client $client -Executable $cli -Instance $dispatch.Instance
                    if ($legacy -and !($output -match 'Preserved local skills: openskitime-setup')) { throw 'Missing legacy notice.' }
                    if (!$legacy -and !($output -match 'All seven skills are current')) { throw 'Missing current skills.' }
                    foreach ($file in $expected.Keys) {
                        if ((Get-FileHash -LiteralPath $file).Hash -ne $expected[$file]) { throw 'Incorrect skill contents.' }
                    }
                    if ([IO.File]::ReadAllText($pathFile) -cne $saved) { throw 'CLI path changed.' }
                    $offlineCli = (Get-Content -LiteralPath $pathFile -Raw -Encoding UTF8).TrimEnd()
                    $reply = & $offlineCli app status --json --instance $dispatch.Instance | ConvertFrom-Json
                    if ($reply.result.instance -ne $dispatch.Instance) { throw 'Offline CLI failed.' }
                }
            }
            Write-Output "$client offline ZIP setup, repeat and seven customised legacy skills passed."
        }
    } finally {
        Pop-Location
        $env:PATH = $oldPath
        $env:CODEX_HOME = $codex
        $env:CLAUDE_CONFIG_DIR = $claude
    }
}

$dispatch=[SetupSmokeDispatcher]::new()
$server=[OpenSkiTime.AiControl.ControlHost]::new($env:OPENSKITIME_LOCAL_DATA,$dispatch)
try {
 $dispatch.Instance=$server.Record.Instance
 Test-OfflineSkills
 $mismatch = New-Item -ItemType Directory -Path (Join-Path $clientHome 'mismatch')
 Copy-Item -LiteralPath $installer -Destination $mismatch.FullName
 Set-Content -LiteralPath (Join-Path $mismatch 'compatibility.json') -Value '{"protocol":9999}'
 $env:OST_TEST_INSTALLER = Join-Path $mismatch 'setup.ps1'
 Test-WindowsPowerShellSetup 'The desktop did not confirm compatible control access*'
 $env:OST_TEST_INSTALLER = $installer
 $env:CODEX_HOME=(New-Item -ItemType Directory -Path (Join-Path $clientHome 'codex-ps51')).FullName
 # Include a space and a non-ASCII character in the custom installation path.
 $customCli = Join-Path $clientHome 'Mäen ajanotto'
 Copy-Item -LiteralPath (Split-Path -Parent $cli) -Destination $customCli -Recurse
 $env:OST_TEST_CLI = Join-Path $customCli 'openskitime.exe'
 Test-WindowsPowerShellSetup ''
 $env:OST_TEST_CLI = $cli
 $env:CODEX_HOME=Join-Path $clientHome '.codex'
 foreach ($c in @('Codex','ClaudeCode')) {
  $config=if ($c -eq 'Codex') {$env:CODEX_HOME} else {$env:CLAUDE_CONFIG_DIR}
  $savedPath=Join-Path $config 'skills/openskitime-setup/cli-path.txt'
  # No client binary is needed to install skills or use a custom OpenSkiTime CLI.
  $oldPath=$env:PATH
  try {
   $env:PATH=$env:SystemRoot + '\System32'
   foreach ($n in 1,2) {
    $output = & $installer -Client $c -Executable $cli
    if ($output -match 'must not appear|MCP' -or !($output -match 'confirmed read access')) { throw 'Unexpected CLI setup log' }
   }
  } finally { $env:PATH=$oldPath }
  if ((Get-ChildItem -LiteralPath (Join-Path $config 'skills') -Directory).Count -ne 7){throw "Skills missing for $c"}
  if ([IO.File]::ReadAllText($savedPath) -ne $cli) {throw "Wrong CLI path for $c"}
  if ((& ([IO.File]::ReadAllText($savedPath)) app status --json | ConvertFrom-Json).result.instance -ne $dispatch.Instance) {throw 'CLI could not read the intended window'}
  [IO.File]::WriteAllText($savedPath,'preserve this path')
  try { & $installer -Client $c -Executable $cli; throw 'expected a path conflict' } catch {
   if ($_.Exception.Message -notlike 'The saved OpenSkiTime CLI path differs*') { throw }
  }
  if ([IO.File]::ReadAllText($savedPath) -ne 'preserve this path') { throw 'custom path overwritten' }
  [IO.File]::WriteAllText($savedPath,$cli)
  foreach ($n in 1,2) {
   $output = & $installer -Client $c -Executable $cli -EnableMcp
   if ($output -match 'must not appear' -or !($output -match 'MCP registration confirmed')) { throw 'MCP opt-in failed' }
  }
  $custom=Join-Path $config 'skills/openskitime-setup/SKILL.md'
  Set-Content -LiteralPath $custom -Value 'preserve this edit'
  # Simulate the next official version while the operator has edited one other skill.
  $update = Join-Path $clientHome "update-$c"
  $null = [IO.Directory]::CreateDirectory($update)
  foreach ($file in 'setup.ps1','compatibility.json','previous-skills.json','skills') {
   Copy-Item -LiteralPath $file -Destination $update -Recurse
  }
  $race = 'skills/openskitime-race-day/SKILL.md'
  $previous = (Get-FileHash -LiteralPath (Join-Path $config $race)).Hash
  [IO.File]::AppendAllText((Join-Path $update $race), 'New workflow')
  # The old version predates a future release. Force the local history path.
  [IO.File]::WriteAllText((Join-Path $update 'previous-skills.json'), '{}')
  $output = & (Join-Path $update 'setup.ps1') -Client $c -Executable $cli
  if (!($output -match 'Preserved local skills: openskitime-setup')) {throw 'Expected an edit notice'}
  $backup = Join-Path $config "openskitime-ai/versions/openskitime-race-day/$previous.md"
  if ((Get-FileHash -LiteralPath $backup).Hash -ne $previous -or
      (Get-FileHash -LiteralPath (Join-Path $config $race)).Hash -ne (Get-FileHash -LiteralPath (Join-Path $update $race)).Hash) {throw 'Skill update or backup failed'}
  if ((Get-Content -LiteralPath $custom) -ne 'preserve this edit') {throw 'custom skill overwritten'}

  # A separate, fresh profile has a custom server with the same name.
  # Test outside the plugin checkout so project settings cannot mask it.
  foreach ($kind in 'arguments','environment') {
   $collision = (New-Item -ItemType Directory -Path (Join-Path $clientHome "conflict-$c-$kind")).FullName
   if ($c -eq 'Codex') {
    $env:CODEX_HOME=$collision
    $exe='codex'
    $add=@('mcp','add','openskitime')
   } else {
    $env:CLAUDE_CONFIG_DIR=$collision
    $exe='claude'
    $add=@('mcp','add','--scope','user','--transport','stdio','openskitime')
   }
   if ($kind -eq 'environment') {
    $add+=@('--env',"OPENSKITIME_LOCAL_DATA=$collision",'--',$cli,'mcp')
   } else {
    $add+=@('--',$cli,'help')
   }
   Push-Location -LiteralPath $clientHome
   try {
    $null=& $exe @add
    if ($LASTEXITCODE) {throw 'Could not set up server collision'}
    try { & $installer -Client $c -Executable $cli -EnableMcp; throw 'expected a refusal' } catch {
     if ($_.Exception.Message -notlike 'A different openskitime server is configured*') {throw}
    }
    $collisionSkill=Join-Path $collision 'skills/openskitime-setup/SKILL.md'
    if (Test-Path -LiteralPath $collisionSkill) {throw 'unexpected skill on MCP conflict'}
    $null=& $installer -Client $c -Executable $cli
    if (!(Test-Path -LiteralPath $collisionSkill)) {throw 'CLI setup blocked by existing MCP server'}
    $readback=& $exe mcp get openskitime
    $expected=if ($kind -eq 'environment') {'OPENSKITIME_LOCAL_DATA'} else {'args:\s*help'}
    if ($LASTEXITCODE -or (($readback -join ' ') -notmatch $expected)) {throw 'custom server overwritten'}
   } finally { Pop-Location }
  }
  Write-Host "$c CLI installation, repeat, custom path and skill, optional MCP and server collision tests passed."
 }
} finally { $null = $server.DisposeAsync().AsTask().GetAwaiter().GetResult() }
