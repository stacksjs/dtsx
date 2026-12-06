import { sourceSyntaxTokens } from './module-references'

/** Count every top-level `function <name>` declaration in a single token pass. */
export function functionCounts(source: string): Map<string, number> {
  const counts = new Map<string, number>()
  if (!source.includes('function')) return counts
  const tokens = sourceSyntaxTokens(source)
  let depth = 0
  for (let index = 0; index < tokens.length; index++) {
    const token = tokens[index]
    const start = token.start
    const len = token.end - start
    if (depth === 0 && len === 8 && token.kind === 'word' && source.slice(start, token.end) === 'function') {
      let nextIndex = index + 1
      const maybeStar = tokens[nextIndex]
      if (maybeStar?.kind === 'punctuation' && maybeStar.end - maybeStar.start === 1 && source.charCodeAt(maybeStar.start) === 42 /* * */) {
        nextIndex++
      }
      const next = tokens[nextIndex]
      if (next?.kind === 'word') {
        const name = source.slice(next.start, next.end)
        counts.set(name, (counts.get(name) ?? 0) + 1)
      }
      continue
    }
    if (len === 1 && token.kind === 'punctuation') {
      const c = source.charCodeAt(start)
      if (c === 123 /* { */ || c === 40 /* ( */ || c === 91 /* [ */) depth++
      else if (c === 125 /* } */ || c === 41 /* ) */ || c === 93 /* ] */) depth--
    }
  }
  return counts
}

export function functionCount(source: string, name: string): number {
  return functionCounts(source).get(name) ?? 0
}
