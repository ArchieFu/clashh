// CardStateStore：桌面卡片的数据装配与回刷
//
// 卡片 UI 运行在系统 FRS 渲染进程，与 FormExtensionAbility / UIAbility 内存隔离，
// 唯一的数据通道是 FormBindingData。FormExtensionAbility 10 秒无操作即被回收，
// 因此这里不持有任何实例状态，每次都从 filesDir 与系统 VPN 网卡重新取。
//
// 宽条卡片仅需当前配置及节点名称与连接状态。

import { common } from '@kit.AbilityKit';
import { fileIo } from '@kit.CoreFileKit';
import { formBindingData, formProvider } from '@kit.FormKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { ClashClient, ClashClientState, RpcMethod } from 'proxy_core';
import { ProfileRepository, ProfileStoreData } from './ProfileRepository';
import { isOwnVpnActive } from './VpnNetworkStatus';
import { CardInverseColorStore } from './CardInverseColorStore';
import { VpnSessionStore } from './VpnSessionStore';
import { resolveCardVpnFlags } from './VpnPresence';
import { NodeView, parseConfigNodeView, parseNodeView } from './CardNodeView';

const TAG = 'CardStateStore';

// 全量卡片刷新在进程内串行执行；慢 RPC 不会让较早配置覆盖后发配置。
// 不持有配置操作租约，也不参与 VPN 启停队列。
let cardRefreshTail: Promise<void> = Promise.resolve();

function enqueueCardRefresh(operation: () => Promise<void>): Promise<void> {
  const result = cardRefreshTail.then(operation);
  cardRefreshTail = result.then((): void => {}, (): void => {});
  return result;
}


const CARD_NODE_LIMIT = 1;
/** 离线解析配置节点的大小上限：卡片提供方只有 10 秒生命周期，超大配置宁可退回上次选择。 */
const MAX_OFFLINE_CONFIG_BYTES = 2 * 1024 * 1024;

/** 官方 supportDimensions 取值。用户口径的「2*1 宽条」实际对应 '1*2'（1 行 2 列）。 */
export const CARD_DIMENSION_1_2 = '1*2';

export interface CardSnapshot {
  formId: string;
  dimension: string;
  connected: boolean;
  /** 网络证据未知（系统查询失败）：卡片显示「状态核对中」，不冒充已连接/已断开。 */
  checking: boolean;
  /** 用户意图是连接，但系统 VPN 网卡已不在（被系统停止，需要恢复） */
  dropped: boolean;
  /** 正在自动恢复 VPN，卡片显示「恢复中…」而不是直接翻成断开 */
  reconnecting: boolean;
  /** VPN 切换中（火箭按钮防连点） */
  busy: boolean;
  /** 是否存在当前配置；false 时卡片显示「未选择配置」空状态 */
  hasProfile: boolean;
  /** 大字：当前订阅名称 */
  profileName: string;
  /** 小字：当前连接节点 */
  nodeName: string;
  /** 系统按壁纸下发的反色字体颜色（透明卡片文字可读性靠它） */
  textColor: string;
  updatedAt: string;
}

export function dimensionFromValue(value: number | undefined): string {
  // 旧规格实例如仍被系统缓存，统一使用宽条内容；新增卡片仅支持宽条。
  return CARD_DIMENSION_1_2;
}

/** onAddForm 必须同步返回，先给一版占位数据，真实状态由异步推送补齐。 */
export function initialSnapshot(formId: string, dimension: string, textColor: string): CardSnapshot {
  return {
    formId,
    dimension: CARD_DIMENSION_1_2,
    connected: false,
    // 首帧还没有任何证据：显示「状态核对中」，不假装「切换中」或「已断开」。
    checking: true,
    dropped: false,
    reconnecting: false,
    busy: false,
    // 首帧尚未核对配置，先按「有配置」显示占位名，避免闪一下「未选择配置」。
    hasProfile: true,
    profileName: '--',
    nodeName: '--',
    textColor: textColor,
    updatedAt: '--:--'
  };
}

export function buildBindingData(snapshot: CardSnapshot): formBindingData.FormBindingData {
  return formBindingData.createFormBindingData({
    'formId': snapshot.formId,
    'dimension': CARD_DIMENSION_1_2,
    'connected': snapshot.connected,
    'checking': snapshot.checking,
    'dropped': snapshot.dropped,
    'reconnecting': snapshot.reconnecting,
    'busy': snapshot.busy,
    'hasProfile': snapshot.hasProfile,
    'profileName': snapshot.profileName,
    'nodeName': snapshot.nodeName,
    'textColor': snapshot.textColor,
    'updatedAt': snapshot.updatedAt
  });
}

interface CardBaseState {
  profileUid: string;
  connected: boolean;
  /** 系统查询失败：卡片显示「状态核对中」，而不是猜一个确定态。 */
  checking: boolean;
  dropped: boolean;
  hasProfile: boolean;
  profileName: string;
  nodeName: string;
  textColor: string;
  updatedAt: string;
}

/** 读取配置 YAML 原文；不存在、空文件或超过大小上限时返回空串。 */
async function readProfileContent(context: common.Context, uid: string): Promise<string> {
  try {
    const path = `${context.filesDir}/profiles/${uid}.yaml`;
    const stat = await fileIo.stat(path);
    if (stat.size <= 0 || stat.size > MAX_OFFLINE_CONFIG_BYTES) {
      return '';
    }
    return await fileIo.readText(path);
  } catch (error) {
    // 上层负责提示/回滚，保留原始异常，不能将失败当成成功。
    throw error as Error;
  }
}

/**
 * 查询节点视图。VPN 连接中优先走内核 /proxies（带实时延迟）；
 * 未连接（或内核未响应）时直接解析当前配置 YAML，这样刚导入配置、还没点过「连接」
 * 或没手动切过节点时，卡片也能显示节点列表与当前节点，而不是空着一片。
 * 两条路都失败时才降级到配置里保存的上次节点选择。
 */
async function queryNodeView(
  context: common.Context, connected: boolean, store: ProfileStoreData
): Promise<NodeView> {
  if (connected) {
    try {
      const client = ClashClient.getInstance();
      if (client.getState() !== ClashClientState.Connected) {
        await client.connect(context);
      }
      const raw = await client.request(RpcMethod.QueryProxyGroup, [], 2000);
      const view = parseNodeView(raw, CARD_NODE_LIMIT);
      if (view.nodes.length > 0 || view.current !== '--') {
        return view;
      }
    } catch (error) {
      hilog.warn(0x0000, TAG, '查询节点列表失败: %{public}s', (error as Error).message);
    }
  }
  const profile = store.profiles.find(item => item.uid === store.current);
  const selected = profile?.proxySelected ?? {};
  if (profile !== undefined) {
    try {
      const content = await readProfileContent(context, profile.uid);
      if (content.length > 0) {
        const view = parseConfigNodeView(content, selected, CARD_NODE_LIMIT);
        if (view.nodes.length > 0 || view.current !== '--') {
          return view;
        }
      }
    } catch (error) {
      hilog.warn(0x0000, TAG, '离线解析配置节点失败: %{public}s', (error as Error).message);
    }
  }
  // 单凭保存的组选择无法区分节点与嵌套代理组；不把未核实的名称填入节点列表。
  return { current: '--', nodes: [], total: 0 };
}

async function collectBase(context: common.Context): Promise<CardBaseState> {
  // 三态归并统一走 resolveCardVpnFlags：null（系统查询失败）是「核对中」，
  // 既不能当作已连接，也不能误报为断开后的确定态。
  const active: boolean | null = await isOwnVpnActive();
  // 「意图连接 + 网卡确实不在」才是被系统中断；active===null 是查询失败，不能误报。
  let desired = false;
  try {
    desired = (await new VpnSessionStore(context).read()).desired;
  } catch (error) {
    hilog.warn(0x0000, TAG, '读取连接意图失败: %{public}s', (error as Error).message);
  }
  const flags = resolveCardVpnFlags(active, desired);
  const connected = flags.connected;
  const dropped = flags.dropped;
  const checking = flags.checking;
  let hasProfile = false;
  let profileName = '--';
  let store: ProfileStoreData = { profiles: [], current: '' };
  try {
    store = await new ProfileRepository(context).list();
    const profile = store.profiles.find(item => item.uid === store.current);
    hasProfile = profile !== undefined;
    profileName = profile?.name ?? '--';
  } catch (error) {
    hilog.warn(0x0000, TAG, '读取当前配置失败: %{public}s', (error as Error).message);
    throw error as Error;
  }
  const view: NodeView = hasProfile
    ? await queryNodeView(context, connected, store)
    : { current: '--', nodes: [], total: 0 };
  const textColor = await new CardInverseColorStore(context).read();
  const now = new Date();
  const updatedAt = `${now.getHours().toString().padStart(2, '0')}:${now.getMinutes().toString().padStart(2, '0')}`;
  return {
    profileUid: store.current,
    connected,
    checking,
    dropped,
    hasProfile,
    profileName,
    nodeName: view.current,
    textColor,
    updatedAt
  };
}

/** 同步生成快照（不含 IO），供遍历多张卡片时复用一次查询结果。 */
function snapshotOf(
  base: CardBaseState, formId: string, dimension: string, busy: boolean,
  reconnecting: boolean
): CardSnapshot {
  return {
    formId,
    dimension: CARD_DIMENSION_1_2,
    connected: base.connected,
    checking: base.checking,
    dropped: base.dropped,
    reconnecting,
    busy,
    hasProfile: base.hasProfile,
    profileName: base.profileName,
    nodeName: base.nodeName,
    textColor: base.textColor,
    updatedAt: base.updatedAt
  };
}

/** 跨进程读索引：避免从旧配置开始的慢查询在切换完成后仍推送旧名称。
 * 选择快速变动时重新收集；持续变化就不发布过期数据，等待下一次刷新。
 */
async function currentCardBase(context: common.Context): Promise<CardBaseState> {
  const repository = new ProfileRepository(context);
  for (let attempt = 0; attempt < 3; attempt++) {
    const base = await collectBase(context);
    const latest = await repository.list();
    const profile = latest.profiles.find(item => item.uid === latest.current);
    if (latest.current === base.profileUid && (profile?.name ?? '--') === base.profileName &&
      (profile !== undefined) === base.hasProfile) {
      return base;
    }
  }
  throw new Error('card_profile_changed_during_refresh');
}

/** 刷新单张卡片。FormExtensionAbility 的 onAddForm / onSizeChanged 走这里。 */
export async function pushToForm(
  context: common.Context, formId: string, dimension: string, busy: boolean
): Promise<void> {
  return enqueueCardRefresh(async (): Promise<void> => {
    const base = await currentCardBase(context);
    if (base.checking) {
      hilog.warn(0x0000, TAG, '系统 VPN 查询失败，卡片显示「状态核对中」');
    }
    await formProvider.updateForm(formId,
      buildBindingData(snapshotOf(base, formId, dimension, busy, false)));
  });
}

/** 遍历本应用所有已添加卡片并逐个回刷，保持各自尺寸。 */
export async function refreshAllForms(
  context: common.Context, busy: boolean = false,
  reconnecting: boolean = false
): Promise<void> {
  return enqueueCardRefresh(async (): Promise<void> => {
    const forms = await formProvider.getPublishedRunningFormInfos();
    if (forms.length === 0) return;
    const base = await currentCardBase(context);
    if (base.checking) {
      hilog.warn(0x0000, TAG, '系统 VPN 查询失败，卡片显示「状态核对中」');
    }
    for (const info of forms) {
      const dimension = dimensionFromValue(info.dimension);
      try {
        await formProvider.updateForm(info.formId,
          buildBindingData(snapshotOf(base, info.formId, dimension, busy, reconnecting)));
      } catch (error) {
        hilog.warn(0x0000, TAG, '刷新卡片 %{public}s 失败: %{public}s',
          info.formId, (error as Error).message);
      }
    }
  });
}

/**
 * 只推「切换中」标记：不读文件、不发 RPC，用于点击卡片后的第一帧反馈。
 *
 * 完整回刷要走 collectBase（系统 VPN 查询 + 配置索引 + 节点 RPC），在「还没连上」时
 * 那次 RPC 本身就要等几百毫秒，用户会觉得点了没反应。这里只发一个 busy 字段，
 * 其余字段沿用卡片上一次的数据（updateForm 是按键合并）。
 */
export async function pushBusyToForms(context: common.Context): Promise<void> {
  try {
    const forms = await formProvider.getPublishedRunningFormInfos();
    for (const info of forms) {
      try {
        await formProvider.updateForm(info.formId,
          formBindingData.createFormBindingData({ 'busy': true, 'checking': false }));
      } catch (error) {
        hilog.warn(0x0000, TAG, '推送卡片忙碌态失败 %{public}s: %{public}s',
          info.formId, (error as Error).message);
      }
    }
  } catch (error) {
    hilog.warn(0x0000, TAG, '枚举卡片失败（忙碌态）: %{public}s', (error as Error).message);
  }
}

/**
 * 无条件清掉忙碌/恢复中标记。用于自动恢复收尾：
 * 即使此刻系统 VPN 查询失败、全量回刷被跳过，卡片也不能永远卡在「恢复中…」。
 */
export async function clearTransientFormFlags(context: common.Context): Promise<void> {
  try {
    const forms = await formProvider.getPublishedRunningFormInfos();
    for (const info of forms) {
      try {
        await formProvider.updateForm(info.formId,
          formBindingData.createFormBindingData({ 'busy': false, 'reconnecting': false }));
      } catch (error) {
        hilog.warn(0x0000, TAG, '清理卡片临时态失败 %{public}s: %{public}s',
          info.formId, (error as Error).message);
      }
    }
  } catch (error) {
    hilog.warn(0x0000, TAG, '枚举卡片失败（清理临时态）: %{public}s', (error as Error).message);
  }
}

/**
 * 推「恢复中」：不读文件、不发 RPC，几十毫秒内把卡片切到第三态，
 * 避免自动恢复期间卡片还停在旧的「已连接」，也避免直接翻成断开吓人一跳。
 */
export async function pushReconnectingToForms(context: common.Context): Promise<void> {
  try {
    const forms = await formProvider.getPublishedRunningFormInfos();
    for (const info of forms) {
      try {
        await formProvider.updateForm(info.formId,
          formBindingData.createFormBindingData({
            'busy': true, 'reconnecting': true, 'checking': false, 'connected': false, 'dropped': true
          }));
      } catch (error) {
        hilog.warn(0x0000, TAG, '推送恢复中失败 %{public}s: %{public}s',
          info.formId, (error as Error).message);
      }
    }
  } catch (error) {
    hilog.warn(0x0000, TAG, '枚举卡片失败（恢复中）: %{public}s', (error as Error).message);
  }
}

/**
 * 从 UIAbility 侧触发的全量回刷。
 * 若 FMS 查询失败，退回 API 22 的 reloadAllForms，令 FormExtensionAbility 的
 * onUpdateForm 重建数据；这是 UIAbility 才允许调用的批量重载接口。
 */
export async function refreshAllCards(
  context: common.UIAbilityContext, busy: boolean = false,
  reconnecting: boolean = false
): Promise<void> {
  try {
    await refreshAllForms(context, busy, reconnecting);
  } catch (error) {
    hilog.warn(0x0000, TAG, '枚举卡片失败，改用批量重载: %{public}s', (error as Error).message);
    try {
      await formProvider.reloadAllForms(context);
    } catch (reloadError) {
      hilog.warn(0x0000, TAG, '批量重载卡片失败: %{public}s', (reloadError as Error).message);
    }
  }
}
