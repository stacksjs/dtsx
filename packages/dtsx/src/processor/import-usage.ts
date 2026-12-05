import type { Declaration } from '../types'
import { isIdentChar, isIdentStart } from '../lexical'
import { processVariableDeclaration } from './declarations'
import { extractAllImportedItems } from './imports'

/** The same declaration reference analysis serves import pruning and graph planning. */
export function analyzeDeclarationImportUsage(declarations: readonly Declaration[]): {
  usedItems: Set<string>
  referenceText: string
} {
  const names = new Set<string>()
  const parts: string[] = []
  for (const declaration of declarations) {
    if (declaration.kind === 'import') {
      for (const item of extractAllImportedItems(declaration.text)) names.add(item)
    }
    else if (declaration.kind !== 'unknown') {
      parts.push(declaration.text)
      if (declaration.kind === 'variable') {
        if (declaration.typeAnnotation && !declaration.text) parts.push(declaration.typeAnnotation)
        else if (!declaration.typeAnnotation && declaration.value) parts.push(processVariableDeclaration(declaration, false))
      }
    }
  }
  const referenceText = parts.join('\n')
  const usedItems = new Set<string>()
  if (names.size > 0) {
    const firstAscii = new Uint8Array(128)
    let hasNonAscii = false
    let minLen = Number.POSITIVE_INFINITY
    let maxLen = 0
    for (const name of names) {
      if (name.length === 0) continue
      const c = name.charCodeAt(0)
      if (c < 128) firstAscii[c] = 1
      else hasNonAscii = true
      if (name.length < minLen) minLen = name.length
      if (name.length > maxLen) maxLen = name.length
    }
    let inTemplate = false
    let braceDepth = 0
    const templateDepths: number[] = []
    for (let index = 0; index < referenceText.length; ) {
      const ch = referenceText.charCodeAt(index)
      if (inTemplate) {
        if (ch === 92) { index += 2; continue } // '\\'
        if (ch === 96) { inTemplate = false; index++; continue } // '`'
        if (ch === 36 && referenceText.charCodeAt(index + 1) === 123) { // '${'
          templateDepths.push(braceDepth)
          braceDepth++
          inTemplate = false
          index += 2
          continue
        }
        index++
        continue
      }
      if (ch === 47) { // '/'
        const next = referenceText.charCodeAt(index + 1)
        if (next === 47) {
          const nl = referenceText.indexOf('\n', index + 2)
          index = nl === -1 ? referenceText.length : nl + 1
          continue
        }
        if (next === 42) {
          const end = referenceText.indexOf('*/', index + 2)
          index = end === -1 ? referenceText.length : end + 2
          continue
        }
      }
      if (ch === 39 || ch === 34) { // '\'' or '"'
        index++
        while (index < referenceText.length) {
          const sc = referenceText.charCodeAt(index)
          if (sc === 92) { index += 2; continue }
          index++
          if (sc === ch || sc === 10) break
        }
        continue
      }
      if (ch === 96) { inTemplate = true; index++; continue }
      if (ch === 123) { braceDepth++; index++; continue }
      if (ch === 125) {
        braceDepth--
        if (templateDepths.length > 0 && braceDepth === templateDepths[templateDepths.length - 1]) {
          templateDepths.pop()
          inTemplate = true
        }
        index++
        continue
      }
      if (!isIdentStart(ch)) { index++; continue }
      const start = index++
      while (index < referenceText.length && isIdentChar(referenceText.charCodeAt(index))) index++
      const len = index - start
      if (len >= minLen && len <= maxLen && (ch < 128 ? firstAscii[ch] === 1 : hasNonAscii)) {
        const word = referenceText.slice(start, index)
        if (names.has(word)) {
          usedItems.add(word)
          if (usedItems.size >= names.size) break
        }
      }
    }
  }
  return { usedItems, referenceText }
}
