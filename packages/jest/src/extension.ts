import type { TransformOptions } from './types.js'

export const TS_PARSER = { syntax: 'typescript' as const, tsx: false }
export const TSX_PARSER = { syntax: 'typescript' as const, tsx: true }
export const JS_PARSER = { syntax: 'ecmascript' as const, jsx: false }
export const JSX_PARSER = { syntax: 'ecmascript' as const, jsx: true }

export const EXT_TS = 0
export const EXT_TSX = 1
export const EXT_JS = 2
export const EXT_JSX = 3

export function classifyExtension(sourcePath: string): number {
  const len = sourcePath.length
  if (len === 0) return EXT_TS

  const last = sourcePath.charCodeAt(len - 1)
  if (last === 120) {
    if (len >= 4) {
      const c2 = sourcePath.charCodeAt(len - 2)
      const c3 = sourcePath.charCodeAt(len - 3)
      const c4 = sourcePath.charCodeAt(len - 4)
      if (c4 === 46 && c2 === 115) {
        if (c3 === 116) return EXT_TSX
        if (c3 === 106) return EXT_JSX
      }
    }
    return EXT_TS
  }

  if (last === 115 && len >= 3) {
    const c2 = sourcePath.charCodeAt(len - 2)
    const c3 = sourcePath.charCodeAt(len - 3)
    if (c3 === 46) {
      if (c2 === 116) return EXT_TS
      if (c2 === 106) return EXT_JS
    } else if (len >= 4 && sourcePath.charCodeAt(len - 4) === 46) {
      if (c2 === 116) return EXT_TS
      if (c2 === 106) return EXT_JS
    }
  }

  return EXT_TS
}

export function withParser(
  base: TransformOptions,
  parser: NonNullable<NonNullable<TransformOptions['jsc']>['parser']>,
): TransformOptions {
  return {
    ...base,
    jsc: {
      ...base.jsc,
      parser,
    },
  }
}
