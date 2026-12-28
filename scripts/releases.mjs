import { execFileSync } from 'node:child_process'
import { readFileSync } from 'node:fs'
import { pathToFileURL } from 'node:url'

const stable = /^v(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)$/
function compare(a, b) {
  const x = a.slice(1).split('.').map(Number)
  const y = b.slice(1).split('.').map(Number)
  return x[0] - y[0] || x[1] - y[1] || x[2] - y[2]
}

// During the first release cycle only the application branch has the local server.
export function targets(tags, minimum) {
  const first = 'v' + minimum
  if (!stable.test(first)) throw new Error('Invalid minimum version')
  const versions = tags.filter(tag => stable.test(tag) && compare(tag, first) >= 0).sort(compare)
  if (versions.length === 0) return ['master']
  if (versions[0] !== first) throw new Error('Missing minimum supported application tag ' + first)
  return [...new Set([first, versions.at(-1), 'master'])]
}

if (process.argv[1] && pathToFileURL(process.argv[1]).href === import.meta.url) {
  const { minimum } = JSON.parse(readFileSync(new URL('../compatibility.json', import.meta.url)))
  const remote = execFileSync('git', ['ls-remote', '--tags', '--refs', 'https://github.com/tnakeli/OpenSkiTime.git', 'v*'], { encoding: 'utf8' })
  const tags = remote.trim().split(/\r?\n/).map(line => line.split('refs/tags/')[1]).filter(Boolean)
  if (!tags.some(tag => stable.test(tag))) throw new Error('Could not establish the application release range')
  console.log(JSON.stringify(targets(tags, minimum)))
}
