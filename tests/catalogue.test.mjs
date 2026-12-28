import assert from 'node:assert/strict'
import test from 'node:test'
import { checkCliActions, checkInstructions } from '../scripts/check-catalogue.mjs'

test('CLI actions must occur in the synopsis, even when command summaries use those words', () => {
  const help = 'openskitime AREA VERB\r\nopenskitime help [AREA VERB] | describe --json | instances | doctor [--instance ID] | mcp\r\n  app.status  Check the status of the list and the doctor'
  checkCliActions('Use `openskitime doctor --json`, `openskitime instances` or `openskitime describe`', help, 'setup')
  assert.throws(() => checkCliActions('`openskitime status`', help, 'setup'), /unknown CLI action status/)
  assert.throws(() => checkCliActions('`openskitime doctor`', help.replace('doctor [--instance ID] | ', ''), 'setup'), /unknown CLI action doctor/)
})

test('checks named commands and tools, including removed tools and hyphenated verbs', () => {
  const names = new Set(['timing.retry-storage', 'status', 'wait_for_approval'])
  const instructions = 'Use `status`, then `timing.retry-storage` with `basis`. Check with `wait_for_approval`.'
  assert.equal(checkInstructions(instructions, names, 'sample'), 3)
  for (const name of names) {
    const missing = new Set(names)
    missing.delete(name)
    assert.throws(() => checkInstructions(instructions, missing, 'sample'), error => error.message.includes(name))
  }
})
