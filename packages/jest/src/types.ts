import type { TransformOptions } from '@oxsun/transform'

export type { TransformOptions }

export interface JestTransformOptions {
  instrument?: boolean
  supportsStaticESM?: boolean
  supportsDynamicImport?: boolean
  supportsExportNamespaceFrom?: boolean
  supportsTopLevelAwait?: boolean
  configString?: string
  cacheFS?: Map<string, string>
}

export interface TransformedSource {
  code: string
  map?: string | null
}

export interface OxsunJestTransformer {
  readonly canInstrument: boolean
  process(sourceText: string, sourcePath: string, transformOptions?: JestTransformOptions): TransformedSource
  getCacheKey(sourceText: string, sourcePath: string, transformOptions?: JestTransformOptions): string
  createTransformer: (options?: TransformOptions) => OxsunJestTransformer
}
