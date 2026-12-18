// 恢复与连接、配置变更共享同一操作租约；仍需核验系统网卡和持久连接意图。
import { tryAcquireProfileLease, releaseProfileLease, ownsProfileLease } from './ProfileOperationLease';
let restoreToken: number = 0;

export function isProfileRestoreInProgress(): boolean {
  return restoreToken !== 0 && ownsProfileLease(restoreToken);
}

export function beginProfileRestore(): boolean {
  if (restoreToken !== 0) return false;
  restoreToken = tryAcquireProfileLease();
  return restoreToken !== 0;
}

export function endProfileRestore(): void {
  releaseProfileLease(restoreToken);
  restoreToken = 0;
}
