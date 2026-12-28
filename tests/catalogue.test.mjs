import assert from 'node:assert/strict'
import test from 'node:test'
import { checkInstructions } from '../scripts/check-catalogue.mjs'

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
