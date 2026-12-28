import assert from 'node:assert/strict'
import { cpSync, mkdirSync, mkdtempSync, readFileSync, rmSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { basename, dirname, join, resolve, sep } from 'node:path'
import { fileURLToPath } from 'node:url'
import { getMcpConfigForManifest, packExtension, unpackExtension } from '@anthropic-ai/mcpb'
import { listTools } from './check-catalogue.mjs'

// Exercise the actual archive and MCPB path expansion without modifying a Claude profile.
assert.equal(process.platform, 'win32', 'Run this check on Windows')
assert.ok(process.argv[2], 'Supply the path to the built openskitime.exe')
const cli = resolve(process.argv[2])
assert.equal(basename(cli), 'openskitime.exe')
const root = fileURLToPath(new URL('../', import.meta.url))
const home = mkdtempSync(join(tmpdir(), 'OpenSkiTime test user '))
try {
  const local = join(home, 'AppData', 'Local')
  const target = join(local, 'Programs', 'OpenSkiTime', 'Cli')
  mkdirSync(target, { recursive: true })
  cpSync(dirname(cli), target, { recursive: true })
  const archive = process.argv[3] ? resolve(process.argv[3]) : join(home, 'openskitime.mcpb')
  if (!process.argv[3]) {
    assert.ok(await packExtension({ extensionPath: join(root, 'claude-desktop'), outputPath: archive, silent: true }))
  }
  const extensionPath = join(home, 'extension')
  assert.ok(await unpackExtension({ mcpbPath: archive, outputDir: extensionPath, silent: true }))
  const manifest = JSON.parse(readFileSync(join(extensionPath, 'manifest.json'), 'utf8'))
  assert.deepEqual(manifest, JSON.parse(readFileSync(join(root, 'claude-desktop/manifest.json'), 'utf8')))
  const config = await getMcpConfigForManifest({
    manifest, extensionPath, systemDirs: { HOME: home }, userConfig: {}, pathSeparator: sep
  })
  assert.equal(resolve(config.command), join(target, 'openskitime.exe'))
  assert.deepEqual(config.args, ['mcp'])
  assert.equal(config.env, undefined)
  const env = { ...process.env, HOME: home, USERPROFILE: home, LOCALAPPDATA: local, OPENSKITIME_LOCAL_DATA: join(home, 'data') }
  const tools = await listTools(config.command, config.args, env)
  for (const required of ['status', 'find_command', 'run_read', 'wait_for_approval']) assert.ok(tools.includes(required), required)
  console.log('The unpacked extension launched the bundled CLI and returned ' + tools.length + ' MCP tools.')
} finally {
  rmSync(home, { recursive: true, force: true, maxRetries: 3 })
}
