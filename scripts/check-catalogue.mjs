import assert from 'node:assert/strict'
import { execFileSync, spawn } from 'node:child_process'
import { once } from 'node:events'
import { mkdtempSync, readdirSync, readFileSync, rmSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join, resolve } from 'node:path'
import { createInterface } from 'node:readline'
import { fileURLToPath, pathToFileURL } from 'node:url'

const root = fileURLToPath(new URL('../', import.meta.url))

// All command and tool references in instructions use inline code. The other
// identifiers here are fields, outcomes and installation arguments.
const fields = new Set(['basis', 'request_id', 'approval_required', 'outcome_unknown', 'incomplete', 'mcp', 'openskitime.exe'])

export function checkInstructions(source, names, file) {
  let used = 0
  for (const [, name] of source.matchAll(/`([a-z][a-z0-9._-]*)`/g)) {
    if (fields.has(name)) continue
    assert.ok(names.has(name), file + ' refers to an unknown command or tool ' + name)
    used++
  }
  return used
}

export function checkCliActions(source, help, file) {
  // Only the usage line lists standalone actions. Summaries can contain the same words.
  const usage = help.split(/\r?\n/).find(line => line.startsWith('openskitime help '))
  assert.ok(usage, 'Missing CLI action synopsis')
  const actions = new Set(usage.slice('openskitime '.length).split('|').map(part => part.trim().split(/\s+/)[0]))
  for (const [, verb] of source.matchAll(/`openskitime ([^\s`]+)/g)) {
    assert.ok(actions.has(verb), file + ' refers to an unknown CLI action ' + verb)
  }
}

export async function listTools(executable, args, env) {
  const child = spawn(executable, args, { env, windowsHide: true, stdio: ['pipe', 'pipe', 'inherit'] })
  const exit = once(child, 'close')
  const timer = setTimeout(() => child.kill(), 20000)
  const reader = createInterface({ input: child.stdout })[Symbol.asyncIterator]()
  const send = message => child.stdin.write(JSON.stringify({ jsonrpc: '2.0', ...message }) + '\n')
  async function rpc(id, method, params) {
    send({ id, method, params })
    const line = await reader.next()
    assert.ok(!line.done, 'MCP server closed before ' + method)
    const reply = JSON.parse(line.value)
    assert.equal(reply.id, id)
    assert.ok(reply.result, 'MCP error in ' + method)
    return reply.result
  }
  try {
    await rpc(1, 'initialize', { protocolVersion: '2025-11-25', capabilities: {}, clientInfo: { name: 'catalogue-check', version: '1' } })
    send({ method: 'notifications/initialized' })
    const reply = await rpc(2, 'tools/list', {})
    assert.ok(!reply.nextCursor && reply.tools.length > 0 && reply.tools.length <= 20)
    return reply.tools.map(tool => tool.name)
  } finally {
    child.stdin.end()
    try { assert.equal((await exit)[0], 0) } finally { clearTimeout(timer) }
  }
}

async function check(cli) {
  assert.ok(cli, 'Supply the path to the installed executable or built openskitime.dll')
  const executable = cli.endsWith('.dll') ? 'dotnet' : resolve(cli)
  const prefix = cli.endsWith('.dll') ? [resolve(cli)] : []
  const directory = mkdtempSync(join(tmpdir(), 'openskitime-ai-'))
  const env = { ...process.env, OPENSKITIME_LOCAL_DATA: directory }
  try {
    const run = (...args) => execFileSync(executable, [...prefix, ...args], { env, encoding: 'utf8', windowsHide: true, timeout: 20000 })
    const commands = JSON.parse(run('describe', '--json')).map(command => command.name)
    const tools = await listTools(executable, [...prefix, 'mcp'], env)
    const names = new Set([...commands, ...tools])
    const help = run('help')
    const skills = readdirSync(join(root, 'skills'), { withFileTypes: true }).filter(item => item.isDirectory())
    assert.ok(skills.length > 0)
    const files = ['AGENTS.md', ...skills.map(skill => join('skills', skill.name, 'SKILL.md'))]
    let references = 0
    for (const file of files) {
      const source = readFileSync(join(root, file), 'utf8')
      references += checkInstructions(source, names, file)
      checkCliActions(source, help, file)
    }
    console.log(`Checked ${references} references in ${skills.length} skills and AGENTS.md against ${commands.length} commands and ${tools.length} MCP tools.`)
  } finally {
    rmSync(directory, { recursive: true, force: true })
  }
}

if (process.argv[1] && pathToFileURL(process.argv[1]).href === import.meta.url) await check(process.argv[2])
