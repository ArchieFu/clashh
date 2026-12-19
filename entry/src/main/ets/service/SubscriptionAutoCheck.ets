// 只在应用前台检查到期订阅；不承诺后台准点任务，不申请任何保活权限。
import { common } from '@kit.AbilityKit';
import { VpnSessionStore } from './VpnSessionStore';
import { isOwnVpnActive } from './VpnNetworkStatus';
import { ProfileRepository } from './ProfileRepository';
import { canAutomaticallyCheck } from './SubscriptionPresentation';
import { shouldCheckSubscription } from './SubscriptionPolicy';
import { isProfileRestoreInProgress } from './BackupRestoreGate';

class SubscriptionAutoCheck {
  private timer: number = -1;
  private running: boolean = false;
  private epoch: number = 0;

  resume(context: common.UIAbilityContext): void {
    if (this.timer !== -1) return;
    const epoch = ++this.epoch;
    void this.check(context, epoch, true);
    this.timer = setInterval(() => { void this.check(context, epoch); }, 60000);
  }

  pause(): void {
    ++this.epoch;
    if (this.timer !== -1) clearInterval(this.timer);
    this.timer = -1;
  }

  private async check(context: common.UIAbilityContext, epoch: number, foregroundEntry: boolean = false): Promise<void> {
    if (this.running || isProfileRestoreInProgress()) return;
    this.running = true;
    try {
      // 上次要求连接但网卡丢失时，先让恢复流程使用本地配置，自动检查留到下一次定时检查。
      if (foregroundEntry) {
        const intent = await new VpnSessionStore(context).read();
        if (intent.desired && await isOwnVpnActive() !== true) return;
        if (epoch !== this.epoch || isProfileRestoreInProgress()) return;
      }
      const repository = new ProfileRepository(context);
      const store = await repository.list();
      for (const item of store.profiles) {
        if (epoch !== this.epoch || isProfileRestoreInProgress()) break;
        if (item.autoUpdate !== true || !canAutomaticallyCheck(item) ||
          !shouldCheckSubscription(item.lastCheckAt, Date.now())) continue;
        try { await repository.update(item, false, true); } catch (_) { /* 仓库记录真实失败，静默检查不弹通知。 */ }
        finally {
          // 即使更新失败也发布新水位；活动配置页从仓库重读真实结果。
          const revision = AppStorage.get<number>('ClashH.profileChangeEpoch') ?? 0;
          AppStorage.setOrCreate<number>('ClashH.profileChangeEpoch', revision + 1);
        }
      }
    } catch (_) { /* 无法读库时不伪造检查结果。 */ }
    finally { this.running = false; }
  }
}

export const subscriptionAutoCheck = new SubscriptionAutoCheck();
