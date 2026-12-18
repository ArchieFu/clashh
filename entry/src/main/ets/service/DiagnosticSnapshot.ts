// 诊断导出严格白名单：从不包含原始日志、错误文本、节点或配置标识。
export interface DiagnosticSnapshotInput {
  appVersion: string;
  vpnActive: boolean | null;
  coreConnected: boolean;
  connectionCount: number;
  uploadBytes: number;
  downloadBytes: number;
  stale: boolean;
}
function safeCount(value: number): number {
  return Number.isFinite(value) && value >= 0 ? Math.min(Math.floor(value), Number.MAX_SAFE_INTEGER) : 0;
}
export function diagnosticSnapshot(input: DiagnosticSnapshotInput): string {
  // 版本仅接受系统包数字版本，不接纳服务端任意字符串。
  const version = /^v?[0-9]+(?:\.[0-9]+){1,3}(?: \([0-9]+\))?$/.test(input.appVersion)
    ? input.appVersion : 'unknown';
  return JSON.stringify({
    format: 'ClashH-diagnostic-v1',
    appVersion: version,
    vpn: input.vpnActive === true ? 'active' : input.vpnActive === false ? 'inactive' : 'unknown',
    coreConnected: input.coreConnected === true,
    connections: safeCount(input.connectionCount),
    uploadBytes: safeCount(input.uploadBytes),
    downloadBytes: safeCount(input.downloadBytes),
    stale: input.stale === true
  }, null, 2);
}
