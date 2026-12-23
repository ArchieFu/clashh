/** 模式切换已由内核确认后递增；首页据此立即重读真实出口，而不是等待下一次轮询。 */
export const PROXY_MODE_EPOCH_KEY: string = 'ClashH.proxyModeEpoch';

export function notifyProxyModeChanged(): void {
  const revision = AppStorage.get<number>(PROXY_MODE_EPOCH_KEY) ?? 0;
  AppStorage.setOrCreate<number>(PROXY_MODE_EPOCH_KEY, revision + 1);
}
