import assert from 'node:assert/strict'
import test from 'node:test'
import { targets } from '../scripts/releases.mjs'

test('checks the oldest supported and latest stable desktop and watches for changes on master', () => {
  assert.deepEqual(targets(['v0.7.2', 'v0.8.0-rc.1'], '0.8.0'), ['master'])
  assert.deepEqual(targets(['v0.8.0'], '0.8.0'), ['v0.8.0', 'master'])
  assert.deepEqual(targets(['v0.10.0', 'v0.8.0', 'v0.9.9', 'live-v1.2.0', 'v2.0.0-beta'], '0.8.0'),
    ['v0.8.0', 'v0.10.0', 'master'])
  assert.throws(() => targets(['v0.9.0'], '0.8.0'), /Missing minimum/)
})
