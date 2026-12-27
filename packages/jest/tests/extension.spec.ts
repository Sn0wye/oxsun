import { describe, expect, it } from '@jest/globals'
import {
  EXT_JS,
  EXT_JSX,
  EXT_TS,
  EXT_TSX,
  JS_PARSER,
  TS_PARSER,
  classifyExtension,
  withParser,
} from '../src/extension.js'

describe('extension', () => {
  it('classifies TypeScript and TSX files', () => {
    expect(classifyExtension('file.ts')).toBe(EXT_TS)
    expect(classifyExtension('file.cts')).toBe(EXT_TS)
    expect(classifyExtension('Component.tsx')).toBe(EXT_TSX)
  })

  it('classifies JavaScript and JSX files', () => {
    expect(classifyExtension('file.js')).toBe(EXT_JS)
    expect(classifyExtension('file.mjs')).toBe(EXT_JS)
    expect(classifyExtension('file.cjs')).toBe(EXT_JS)
    expect(classifyExtension('Component.jsx')).toBe(EXT_JSX)
  })

  it('falls back to TypeScript for unknown or empty paths', () => {
    expect(classifyExtension('')).toBe(EXT_TS)
    expect(classifyExtension('file.unknown')).toBe(EXT_TS)
  })

  it('merges parser without mutating base options', () => {
    const base = { sourcemap: false, jsc: { target: 'es2022' as const } }
    const withTs = withParser(base, TS_PARSER)
    const withJs = withParser(base, JS_PARSER)

    expect(withTs.jsc?.parser).toEqual(TS_PARSER)
    expect(withJs.jsc?.parser).toEqual(JS_PARSER)
    expect(base.jsc).toEqual({ target: 'es2022' })
  })
})
