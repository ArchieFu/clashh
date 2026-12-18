// UI 进程共享配置操作租约。非等待获取避免 profileQueue -> lease 与 lease -> profileQueue 的死锁。
let holder: number = 0;
let nextToken: number = 0;

export function tryAcquireProfileLease(): number {
  if (holder !== 0) return 0;
  nextToken = nextToken >= Number.MAX_SAFE_INTEGER ? 1 : nextToken + 1;
  holder = nextToken;
  return holder;
}

export function ownsProfileLease(token: number): boolean {
  return token !== 0 && holder === token;
}

export function releaseProfileLease(token: number): void {
  // 只允许持有者释放，过期/重复释放不能打断新操作。
  if (ownsProfileLease(token)) holder = 0;
}


// 仅供代理列表预览读取：不在仓库队列或持有租约的路径里调用。
// 冷启动预热、后台释放与配置更新是合法的短暂占用，不应立即展示加载失败。
export async function waitForPreviewReadLease(isCurrent: () => boolean,
  pause: (ms: number) => Promise<void> = (ms: number): Promise<void> =>
    new Promise<void>((resolve: () => void) => setTimeout(resolve, ms)),
  maxAttempts: number = 100): Promise<number> {
  for (let i = 0; i < maxAttempts && isCurrent(); i++) {
    const token = tryAcquireProfileLease();
    if (token !== 0) return token;
    if (i + 1 < maxAttempts) await pause(150);
  }
  return 0;
}
