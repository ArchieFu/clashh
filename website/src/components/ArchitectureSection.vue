<script setup>
import { ref, computed } from 'vue';
import AppIcon from './AppIcon.vue';
import { DOCS } from '../data/content.js';

const stations = [
  {
    id: 'ui',
    layer: '界面层',
    title: 'ArkUI 原生界面',
    icon: 'monitor',
    desc: '你看到的三页：连接、配置、工具。跟着系统切换深浅色，也按屏幕宽度调整布局。',
    points: [
      '三页覆盖日常操作，常用功能不用翻菜单。',
      '窄屏用底部胶囊，宽屏换成侧栏，内容区限宽居中。',
      '支持的设备上使用系统沉浸光感材质，不支持时自动回退。',
    ],
    tags: ['ArkTS · ArkUI', 'entry / HAP', 'Navigation / Tabs'],
    factLabel: '一处细节',
    fact: '界面不直接碰内核：连接、测速和诊断请求，都先交给下一层。',
  },
  {
    id: 'rpc',
    layer: '进程通信',
    title: '应用内传话',
    icon: 'link',
    desc: '界面和 VPN 服务各管一摊，通过本机通道传话，不经过外部网络。',
    points: [
      '界面负责呈现，VPN 服务负责启停与状态核对。',
      '状态以系统 VPN 网卡为准，界面不会凭空显示「已连接」。',
      '日志与事件由服务端主动推送，页面不用反复追问。',
    ],
    tags: ['LocalSocket', 'NDJSON', 'RpcProtocol.ets'],
    factLabel: '为什么分开',
    fact: '把界面生命周期和 VPN 服务拆开：切页面、退后台都不会直接打断隧道。',
  },
  {
    id: 'kernel',
    layer: '内核层',
    title: 'mihomo 内核',
    icon: 'bolt',
    desc: '负责规则分流、节点和流量统计。锁定的 mihomo 源码由你本机编译，以动态库形式跑在应用进程里。',
    points: [
      '锁定 mihomo Alpha @ f295ba6，只加了 1 个请求通知补丁。',
      '内核源码与构建脚本都在仓库里，构建元数据可查。',
      '通过系统交来的虚拟网卡收发数据，路由交给系统 VPN 管理。',
    ],
    tags: ['mihomo Alpha', 'NAPI', 'go-ohos', 'with_gvisor'],
    factLabel: '本地编译',
    fact: 'libflclash.so 由公开源码在本机构建，构建脚本与元数据都在仓库里；历史测试包与公开源码构建不是同一产物。',
  },
  {
    id: 'vpn',
    layer: '系统层',
    title: '系统 VPN 接管',
    icon: 'shield',
    desc: '通过鸿蒙的 VpnExtensionAbility 建立系统级 VPN，设备流量由系统交给 ClashH，再进入 mihomo。',
    points: [
      '系统创建虚拟网卡，交给内核接管数据包。',
      '出站连接逐条保护，保护失败或超时就停止拨号。',
      '首页按钮和桌面卡片看的是同一份系统 VPN 状态。',
    ],
    tags: ['VpnExtensionAbility', 'TUN fd', 'API 23+'],
    factLabel: '范围说明',
    fact: 'IPv6 不在当前功能范围内；VPN / TUN 需要在 ARM64 HarmonyOS 真机上验证，模拟器无法验证 VPN 行为。',
  },
];

const active = ref(0);
const activeStation = computed(() => stations[active.value]);
const progressStyle = computed(() => ({
  '--progress': `${(active.value / (stations.length - 1)) * 100}%`,
}));

function onRailKeydown(event, index) {
  const keys = ['ArrowRight', 'ArrowLeft', 'ArrowDown', 'ArrowUp', 'Home', 'End'];
  if (!keys.includes(event.key)) return;
  event.preventDefault();

  let next = index;
  if (event.key === 'ArrowRight' || event.key === 'ArrowDown') next = (index + 1) % stations.length;
  if (event.key === 'ArrowLeft' || event.key === 'ArrowUp') next = (index - 1 + stations.length) % stations.length;
  if (event.key === 'Home') next = 0;
  if (event.key === 'End') next = stations.length - 1;

  active.value = next;
  event.currentTarget.parentElement?.querySelectorAll('[role="tab"]')[next]?.focus();
}
</script>

<template>
  <section id="architecture" class="section architecture on-dark" aria-labelledby="architecture-title">
    <div class="container">
      <div class="architecture__head" v-reveal>
        <div>
          <p class="kicker kicker--light">幕后</p>
          <h2 id="architecture-title" class="section-title">顺手的背后，是四层接力。</h2>
          <p class="section-lead">
            从你点下「连接」的那一刻起，界面、服务、内核和系统 VPN 各做一件事，把流量稳稳接过去。
          </p>
        </div>
        <p class="architecture__meta">四层接力 · 内核同进程运行</p>
      </div>

      <div class="pipeline" v-reveal="80">
        <div class="pipeline__rail" role="tablist" aria-label="流量经过的四层">
          <div class="pipeline__line" aria-hidden="true" :style="progressStyle">
            <span class="pipeline__progress"></span>
            <span class="pipeline__packet"></span>
          </div>

          <button
            v-for="(station, index) in stations"
            :id="`arch-tab-${station.id}`"
            :key="station.id"
            class="station"
            :class="{ 'is-active': active === index, 'is-passed': index < active }"
            type="button"
            role="tab"
            :aria-selected="active === index"
            aria-controls="arch-panel"
            :tabindex="active === index ? 0 : -1"
            @click="active = index"
            @keydown="onRailKeydown($event, index)"
          >
            <span class="station__node">
              <AppIcon :name="station.icon" :size="22" />
            </span>
            <span class="station__text">
              <span class="station__layer">
                <span class="latin station__index">0{{ index + 1 }}</span>
                {{ station.layer }}
              </span>
              <span class="station__title">{{ station.title }}</span>
            </span>
          </button>
        </div>

        <div id="arch-panel" class="arch-detail" role="tabpanel" :aria-labelledby="`arch-tab-${activeStation.id}`">
          <Transition name="arch" mode="out-in">
            <div :key="activeStation.id" class="arch-detail__grid">
              <div>
                <div class="arch-detail__head">
                  <span class="arch-detail__badge">{{ activeStation.layer }}</span>
                  <span class="arch-detail__step latin">0{{ active + 1 }} / 0{{ stations.length }}</span>
                </div>
                <h3>{{ activeStation.title }}</h3>
                <p class="arch-detail__desc">{{ activeStation.desc }}</p>
                <ul class="arch-points">
                  <li v-for="point in activeStation.points" :key="point">{{ point }}</li>
                </ul>
              </div>

              <aside class="arch-spec">
                <p class="arch-spec__label">实现标签</p>
                <ul class="arch-spec__tags">
                  <li v-for="tag in activeStation.tags" :key="tag">{{ tag }}</li>
                </ul>
                <div class="arch-spec__fact">
                  <span>{{ activeStation.factLabel }}</span>
                  <p>{{ activeStation.fact }}</p>
                </div>
              </aside>
            </div>
          </Transition>
        </div>
      </div>

      <div class="architecture__foot" v-reveal>
        <p>内核版本锁定为 <span class="latin">mihomo Alpha @ f295ba6</span>，补丁与构建元数据都在仓库里。</p>
        <a class="arch-link" :href="DOCS.architecture" target="_blank" rel="noopener noreferrer">
          想钻细节？读架构文档
          <AppIcon name="arrow-up-right" :size="15" />
        </a>
      </div>
    </div>
  </section>
</template>

<style scoped>
.architecture {
  overflow: clip;
  color: #fff;
  background:
    radial-gradient(48% 44% at 88% 6%, rgba(47, 91, 255, 0.36), transparent 68%),
    radial-gradient(38% 38% at 2% 96%, rgba(32, 188, 166, 0.14), transparent 70%),
    linear-gradient(180deg, #07142f 0%, #081a3d 52%, #061128 100%);
}

.architecture::before {
  content: '';
  position: absolute;
  inset: 0;
  background-image:
    linear-gradient(rgba(169, 203, 255, 0.06) 1px, transparent 1px),
    linear-gradient(90deg, rgba(169, 203, 255, 0.06) 1px, transparent 1px);
  background-size: 72px 72px;
  -webkit-mask-image: radial-gradient(82% 72% at 50% 42%, #000 0%, transparent 78%);
  mask-image: radial-gradient(82% 72% at 50% 42%, #000 0%, transparent 78%);
  pointer-events: none;
}

.architecture .container {
  position: relative;
  z-index: 1;
}

.architecture__head {
  display: flex;
  align-items: flex-end;
  justify-content: space-between;
  gap: 32px;
  margin-bottom: 48px;
}

.architecture .section-lead {
  color: #a8b9d9;
}

.architecture__meta {
  display: inline-flex;
  align-items: center;
  gap: 10px;
  flex-shrink: 0;
  padding: 9px 15px;
  border: 1px solid rgba(255, 255, 255, 0.14);
  border-radius: 999px;
  background: rgba(255, 255, 255, 0.05);
  color: #bccdea;
  font-size: 12px;
  font-weight: 500;
  line-height: 1.5;
}

.architecture__meta::before {
  content: '';
  width: 6px;
  height: 6px;
  border-radius: 50%;
  background: var(--sky);
  box-shadow: 0 0 0 4px rgba(127, 166, 255, 0.16);
}

.pipeline__rail {
  position: relative;
  display: grid;
  grid-template-columns: repeat(4, minmax(0, 1fr));
  gap: 0;
}

.pipeline__line {
  position: absolute;
  top: 27px;
  right: 12.5%;
  left: 12.5%;
  height: 2px;
  border-radius: 2px;
  background: rgba(255, 255, 255, 0.13);
  pointer-events: none;
}

.pipeline__progress {
  position: absolute;
  top: 0;
  left: 0;
  width: var(--progress);
  height: 100%;
  border-radius: 2px;
  background: linear-gradient(90deg, #7aa6ff, #2f5bff);
  transition: width 0.55s var(--ease-out);
}

.pipeline__packet {
  position: absolute;
  top: 50%;
  left: var(--progress);
  width: 10px;
  height: 10px;
  border-radius: 50%;
  background: #fff;
  box-shadow:
    0 0 0 4px rgba(127, 166, 255, 0.35),
    0 0 22px 5px rgba(111, 160, 255, 0.9);
  transform: translate(-50%, -50%);
  transition: left 0.55s var(--ease-out);
}

.station {
  position: relative;
  z-index: 1;
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 12px;
  padding: 0 10px 8px;
  border-radius: 20px;
  color: rgba(226, 236, 255, 0.6);
  text-align: center;
  transition: color 0.3s ease;
}

.station__node {
  display: grid;
  place-items: center;
  width: 56px;
  height: 56px;
  border: 1px solid rgba(255, 255, 255, 0.16);
  border-radius: 50%;
  background: #0b1c41;
  color: var(--sky);
  transition:
    transform 0.35s var(--ease-out),
    background-color 0.3s ease,
    border-color 0.3s ease,
    box-shadow 0.3s ease,
    color 0.3s ease;
}

.station:hover {
  color: #fff;
}

.station:hover .station__node {
  border-color: rgba(169, 203, 255, 0.65);
  transform: translateY(-2px);
}

.station.is-passed .station__node {
  border-color: rgba(127, 166, 255, 0.55);
  background: rgba(47, 91, 255, 0.24);
  color: #fff;
}

.station.is-active {
  color: #fff;
}

.station.is-active .station__node {
  border-color: var(--sky);
  background: var(--blue);
  color: #fff;
  transform: scale(1.1);
  box-shadow:
    0 0 0 6px rgba(47, 91, 255, 0.2),
    0 0 34px 4px rgba(87, 140, 255, 0.55);
}

.station__text {
  display: flex;
  flex-direction: column;
  gap: 3px;
}

.station__layer {
  display: flex;
  align-items: center;
  justify-content: center;
  gap: 6px;
  font-size: 11.5px;
  font-weight: 600;
  line-height: 1.4;
  opacity: 0.86;
}

.station__index {
  color: #7fa8ff;
  font-size: 10.5px;
  font-weight: 800;
  letter-spacing: 0.04em;
}

.station__title {
  font-size: 14.5px;
  font-weight: 700;
  line-height: 1.4;
  letter-spacing: -0.01em;
}

.arch-detail {
  position: relative;
  margin-top: 34px;
  padding: clamp(22px, 3vw, 38px);
  overflow: hidden;
  border: 1px solid rgba(255, 255, 255, 0.12);
  border-radius: 28px;
  background: linear-gradient(135deg, rgba(255, 255, 255, 0.085), rgba(255, 255, 255, 0.03));
  box-shadow:
    0 34px 70px -40px rgba(0, 0, 0, 0.6),
    inset 0 1px 0 rgba(255, 255, 255, 0.08);
}

.arch-detail::before {
  content: '';
  position: absolute;
  top: -150px;
  right: -110px;
  width: 380px;
  height: 380px;
  border-radius: 50%;
  background: radial-gradient(circle, rgba(47, 91, 255, 0.34), transparent 68%);
  pointer-events: none;
}

.arch-detail__grid {
  position: relative;
  display: grid;
  grid-template-columns: minmax(0, 1.25fr) minmax(0, 0.75fr);
  gap: clamp(24px, 4vw, 56px);
  min-height: 252px;
}

.arch-detail__head {
  display: flex;
  align-items: center;
  gap: 10px;
  margin-bottom: 14px;
}

.arch-detail__badge {
  display: inline-flex;
  padding: 4px 11px;
  border: 1px solid rgba(127, 166, 255, 0.28);
  border-radius: 999px;
  background: rgba(127, 166, 255, 0.16);
  color: #bfd6ff;
  font-size: 11.5px;
  font-weight: 700;
  line-height: 1.5;
}

.arch-detail__step {
  color: #8198c8;
  font-size: 12px;
  font-weight: 600;
  letter-spacing: 0.03em;
}

.arch-detail h3 {
  color: #fff;
  font-size: clamp(1.6rem, 2.8vw, 2.35rem);
  font-weight: 800;
  line-height: 1.25;
  letter-spacing: -0.03em;
}

.arch-detail__desc {
  max-width: 36em;
  margin-top: 12px;
  color: #b9c8e6;
  font-size: 15px;
  line-height: 1.9;
}

.arch-points {
  display: grid;
  gap: 11px;
  margin-top: 22px;
}

.arch-points li {
  position: relative;
  padding-left: 22px;
  color: #e2eafb;
  font-size: 14px;
  line-height: 1.75;
}

.arch-points li::before {
  content: '';
  position: absolute;
  top: 0.68em;
  left: 2px;
  width: 8px;
  height: 8px;
  border: 2px solid #7fa8ff;
  border-radius: 50%;
  background: rgba(47, 91, 255, 0.3);
}

.arch-spec {
  display: flex;
  flex-direction: column;
  align-self: stretch;
  padding: 22px;
  border: 1px solid rgba(255, 255, 255, 0.11);
  border-radius: 22px;
  background: rgba(4, 14, 38, 0.44);
}

.arch-spec__label {
  margin-bottom: 13px;
  color: #8fa6d5;
  font-size: 11.5px;
  font-weight: 600;
  letter-spacing: 0.03em;
}

.arch-spec__tags {
  display: flex;
  flex-wrap: wrap;
  gap: 8px;
}

.arch-spec__tags li {
  padding: 5px 11px;
  border: 1px solid rgba(127, 166, 255, 0.22);
  border-radius: 9px;
  background: rgba(47, 91, 255, 0.13);
  color: #dce8ff;
  font-family: var(--font-latin);
  font-size: 12px;
  font-weight: 600;
  line-height: 1.5;
}

.arch-spec__fact {
  margin-top: auto;
  padding-top: 20px;
  border-top: 1px solid rgba(255, 255, 255, 0.1);
}

.arch-spec__tags + .arch-spec__fact {
  margin-top: 22px;
}

.arch-spec__fact span {
  display: block;
  margin-bottom: 5px;
  color: #8fa6d5;
  font-size: 11px;
  font-weight: 600;
}

.arch-spec__fact p {
  color: #eef3ff;
  font-size: 13px;
  line-height: 1.8;
}

.arch-enter-active,
.arch-leave-active {
  transition:
    opacity 0.24s ease,
    transform 0.3s var(--ease-out);
}

.arch-enter-from {
  opacity: 0;
  transform: translateY(12px);
}

.arch-leave-to {
  opacity: 0;
  transform: translateY(-8px);
}

.architecture__foot {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  justify-content: space-between;
  gap: 14px 24px;
  margin-top: 28px;
}

.architecture__foot p {
  color: #93a8d0;
  font-size: 12.5px;
  line-height: 1.7;
}

.arch-link {
  display: inline-flex;
  align-items: center;
  gap: 5px;
  padding-bottom: 2px;
  border-bottom: 1px solid rgba(255, 255, 255, 0.3);
  color: #fff;
  font-size: 14px;
  font-weight: 700;
  line-height: 1.5;
  transition:
    color 0.25s ease,
    border-color 0.25s ease;
}

.arch-link:hover {
  border-color: var(--sky);
  color: var(--sky);
}

@media (min-width: 821px) {
  .arch-spec__fact {
    margin-top: auto;
  }
}

@media (max-width: 900px) {
  .architecture__head {
    align-items: flex-start;
    flex-direction: column;
    gap: 20px;
    margin-bottom: 38px;
  }

  .arch-detail__grid {
    grid-template-columns: 1fr;
    min-height: 0;
  }
}

@media (max-width: 820px) {
  .pipeline__rail {
    grid-template-columns: 1fr;
    gap: 10px;
    max-width: 420px;
  }

  .pipeline__line {
    top: 28px;
    right: auto;
    bottom: 28px;
    left: 27px;
    width: 2px;
    height: auto;
  }

  .pipeline__progress {
    top: 0;
    left: 0;
    width: 100%;
    height: var(--progress);
    transition: height 0.55s var(--ease-out);
  }

  .pipeline__packet {
    top: var(--progress);
    left: 50%;
    transition: top 0.55s var(--ease-out);
  }

  .station {
    flex-direction: row;
    align-items: center;
    gap: 14px;
    height: 56px;
    padding: 6px 10px 6px 0;
    text-align: left;
  }

  .station__node {
    flex-shrink: 0;
  }

  .station__text {
    gap: 1px;
  }

  .station__layer {
    justify-content: flex-start;
  }

  .arch-detail {
    margin-top: 22px;
  }
}

@media (max-width: 720px) {
  .arch-spec {
    padding: 18px;
    border-radius: 18px;
  }

  .arch-detail {
    padding: 20px 18px;
    border-radius: 22px;
  }

  .arch-detail__desc {
    font-size: 14.5px;
  }

  .arch-points li {
    font-size: 13.5px;
  }
}
</style>
