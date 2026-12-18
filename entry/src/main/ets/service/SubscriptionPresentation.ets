// 订阅卡片渲染身份与自动检查入口共用同一份规范化策略。
import { Profile, ProfileType } from 'proxy_core';
import { inspectSubscriptionUrl } from './ProfileInput';

export function canAutomaticallyCheck(profile: Profile): boolean {
  const info = inspectSubscriptionUrl(profile.url ?? '');
  return profile.type === ProfileType.Remote && info.valid && info.secure;
}

export function subscriptionRowKey(profile: Profile, hasRescue: boolean = false, cleanupPending: boolean = false): string {
  const quota = profile.extra;
  return JSON.stringify([profile.uid, profile.name, profile.desc ?? '', profile.url ?? '',
    profile.updated ?? 0, profile.pinnedAt ?? 0, profile.autoUpdate === true, profile.lastCheckAt ?? 0,
    profile.lastCheckResult ?? 'never', quota?.upload ?? null, quota?.download ?? null,
    quota?.total ?? null, quota?.expire ?? null, hasRescue, cleanupPending]);
}

/** 置顶优先；未置顶的当前配置仍靠前，其余保持索引原顺序，不改写配置选择。 */
export function sortProfilesForPresentation(profiles: Profile[], currentUid: string): Profile[] {
  const result = profiles.slice();
  result.sort((a: Profile, b: Profile): number => {
    if (a.uid === b.uid) return 0;
    const ap = a.pinnedAt ?? 0;
    const bp = b.pinnedAt ?? 0;
    if (ap > 0 || bp > 0) return bp - ap;
    if (a.uid === currentUid) return -1;
    if (b.uid === currentUid) return 1;
    return 0;
  });
  return result;
}
