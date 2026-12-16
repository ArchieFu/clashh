import { parseAllDocuments } from 'yaml';

/**
 * 将第三方 yaml 包返回的动态 JavaScript 值收口成 ArkTS 可使用的明确类型。
 * 保持这个兼容边界在 .ts 文件中，业务侧 .ets 不传播 any。
 *
 * 与 mihomo 的 go-yaml 语义对齐：展开 `<<` merge key，多文档取第一个。
 */
export function parseYaml(source: string): Record<string, Object | undefined> {
  const documents = parseAllDocuments(source, { merge: true });
  if (documents.length === 0) {
    throw new Error('YAML document is empty');
  }
  const first = documents[0];
  if (first.errors.length > 0) {
    throw first.errors[0];
  }
  const value: Object | null = first.toJS();
  if (value === null || typeof value !== 'object' || Array.isArray(value)) {
    throw new Error('YAML root must be an object');
  }
  return value as Record<string, Object | undefined>;
}
