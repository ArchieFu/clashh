<script setup>
import { ref, reactive, computed, onBeforeUnmount } from 'vue';
import AppIcon from './AppIcon.vue';

const KB = 1024;
const MB = 1024 * 1024;
const now = new Date();
const monthLabel = `${now.getFullYear()}-${String(now.getMonth() + 1).padStart(2, '0')}`;

const modes = [
  { id: 'rule', label: '规则', hint: '规则模式：以下为各分组的选中节点，非全局出口' },
  { id: 'global', label: '全局', hint: '全局模式：以 GLOBAL 组的选中节点作为出口' },
  { id: 'direct', label: '直连', hint: '直连模式：不走代理节点，也不会断开系统 VPN' },
];

const mode = ref('rule');
const status = ref('idle');
const selectedNodeId = ref('hk');
const testing = ref(false);
const toast = ref('');

const nodes = reactive([
  { id: 'hk', name: '香港 01', delay: 32 },
  { id: 'sg', name: '新加坡 01', delay: 58 },
  { id: 'jp', name: '日本 01', delay: 76 },
]);

const monthlyBytes = ref(128 * MB);
const sessionBytes = ref(0);
const rates = reactive({ up: 0, down: 0 });

let simTimer = null;
let connectTimer = null;
let toastTimer = null;
const delayTimers = new Set();

const isConnected = computed(() => status.value === 'connected');
const selectedNode = computed(() => nodes.find((node) => node.id === selectedNodeId.value) || nodes[0]);
const currentGroup = computed(() => (mode.value === 'global' ? 'GLOBAL' : '节点选择'));
const modeHint = computed(() => modes.find((item) => item.id === mode.value).hint);

const statusText = computed(() => {
  if (status.value === 'connecting') return '连接中…';
  if (status.value === 'connected') return '已连接';
  return '未连接';
});

const buttonText = computed(() => {
  if (status.value === 'connecting') return '连接中';
  return isConnected.value ? '断开' : '连接';
});

function formatBytes(bytes) {
  if (bytes >= 1024 * MB) return `${(bytes / (1024 * MB)).toFixed(2)} GB`;
  if (bytes >= MB) return `${(bytes / MB).toFixed(1)} MB`;
  if (bytes >= KB) return `${(bytes / KB).toFixed(1)} KB`;
  return `${Math.round(bytes)} B`;
}

function formatRate(bytesPerSecond) {
  if (bytesPerSecond <= 0) return '0 B/s';
  if (bytesPerSecond >= MB) return `${(bytesPerSecond / MB).toFixed(2)} MB/s`;
  if (bytesPerSecond >= KB) return `${Math.round(bytesPerSecond / KB)} KB/s`;
  return `${Math.round(bytesPerSecond)} B/s`;
}

const sessionText = computed(() => formatBytes(sessionBytes.value));
const monthlyText = computed(() => formatBytes(monthlyBytes.value));
const upRateText = computed(() => formatRate(rates.up));
const downRateText = computed(() => formatRate(rates.down));

function simulateTick() {
  const down = MB * (0.55 + Math.random() * 2.1);
  const up = KB * (80 + Math.random() * 240);
  const elapsed = 0.9;
  rates.down = down;
  rates.up = up;
  const delta = (down + up) * elapsed;
  sessionBytes.value += delta;
  monthlyBytes.value += delta;
}

function stopSimulation() {
  if (simTimer) {
    clearInterval(simTimer);
    simTimer = null;
  }
}

function disconnect() {
  stopSimulation();
  status.value = 'idle';
  rates.up = 0;
  rates.down = 0;
  sessionBytes.value = 0;
}

function toggleConnection() {
  if (status.value === 'connecting') return;
  if (status.value === 'connected') {
    disconnect();
    return;
  }

  status.value = 'connecting';
  clearTimeout(connectTimer);
  connectTimer = setTimeout(() => {
    status.value = 'connected';
    simulateTick();
    stopSimulation();
    simTimer = setInterval(simulateTick, 900);
  }, 820);
}

function setMode(nextMode) {
  mode.value = nextMode;
}

function testNodes() {
  if (testing.value || mode.value === 'direct') return;
  testing.value = true;
  nodes.forEach((node) => {
    node.delay = null;
  });

  nodes.forEach((node, index) => {
    const timer = setTimeout(() => {
      node.delay = 24 + Math.round(Math.random() * 64);
      delayTimers.delete(timer);
      if (index === nodes.length - 1) testing.value = false;
    }, 420 + index * 280);
    delayTimers.add(timer);
  });
}

function selectNode(node) {
  if (mode.value === 'direct' || node.delay === null) return;
  selectedNodeId.value = node.id;
}

function onNavClick(label) {
  toast.value = `演示台聚焦首页；${label}页的实机界面在下方「界面实景」`;
  clearTimeout(toastTimer);
  toastTimer = setTimeout(() => {
    toast.value = '';
  }, 2800);
}

onBeforeUnmount(() => {
  stopSimulation();
  clearTimeout(connectTimer);
  clearTimeout(toastTimer);
  delayTimers.forEach((timer) => clearTimeout(timer));
  delayTimers.clear();
});
</script>

<template>
  <div class="demo">
    <div class="phone" :class="`is-${status}`">
      <span class="phone__btn phone__btn--mute" aria-hidden="true"></span>
      <span class="phone__btn phone__btn--vol" aria-hidden="true"></span>
      <span class="phone__btn phone__btn--power" aria-hidden="true"></span>

      <div class="phone__screen">
        <div class="phone__status" aria-hidden="true">
          <span class="phone__time latin">09:41</span>
          <span class="phone__cam"></span>
          <span class="phone__indicators">
            <svg class="phone__wifi" viewBox="0 0 16 12" fill="none">
              <path d="M1.5 4.2a9.4 9.4 0 0 1 13 0" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" />
              <path d="M4 6.8a5.9 5.9 0 0 1 8 0" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" />
              <circle cx="8" cy="9.8" r="1.3" fill="currentColor" />
            </svg>
            <i class="sig"><b></b><b></b><b></b><b></b></i>
            <span class="batt"><b class="batt__fill"></b><em class="latin">37</em></span>
          </span>
        </div>

        <div class="phone__scroll">
          <header class="phone__head">
            <div>
              <p class="phone__title latin">ClashH</p>
              <p class="phone__sub">示例配置</p>
            </div>
            <span class="phone__app">
              <img src="/brand/clashh-logo.png" alt="" width="38" height="38" />
            </span>
          </header>

          <div class="pcard pcard--conn">
            <div class="conn__copy">
              <p class="pcard__name">示例配置</p>
              <p class="conn__state" :aria-live="status === 'connecting' ? 'polite' : 'off'">
                <i class="state-dot" aria-hidden="true"></i>
                {{ statusText }}
              </p>
            </div>
            <button
              class="connect-btn"
              :class="{ 'is-on': isConnected, 'is-busy': status === 'connecting' }"
              type="button"
              :aria-pressed="isConnected"
              @click="toggleConnection"
            >
              <span v-if="status === 'connecting'" class="spinner" aria-hidden="true"></span>
              {{ buttonText }}
            </button>
          </div>

          <div class="pcard pcard--traffic">
            <div class="traffic__head">
              <span class="pcard__title">实时流量</span>
              <span class="traffic__session">本次连接总量 <b class="latin">{{ sessionText }}</b></span>
            </div>
            <div class="traffic__rates">
              <div>
                <p class="rate rate--up latin">{{ upRateText }}</p>
                <span>上行</span>
              </div>
              <div>
                <p class="rate rate--down latin">{{ downRateText }}</p>
                <span>下行</span>
              </div>
            </div>
            <div class="traffic__month">
              <div>
                <p class="traffic__label">流量统计</p>
                <p class="traffic__hint latin">{{ monthLabel }}</p>
              </div>
              <p class="traffic__total latin">{{ monthlyText }}</p>
            </div>
            <div class="traffic__rows">
              <div><span>示例配置</span><b class="latin">{{ monthlyText }}</b></div>
              <div><span>示例订阅</span><b class="latin">0 B</b></div>
            </div>
            <p class="traffic__footnote">每月 1 日 00:00 按设备本地时间更新</p>
          </div>

          <div class="modes" role="group" aria-label="分流模式">
            <button
              v-for="item in modes"
              :key="item.id"
              type="button"
              :class="{ 'is-active': mode === item.id }"
              :aria-pressed="mode === item.id"
              @click="setMode(item.id)"
            >
              {{ item.label }}
            </button>
          </div>
          <p class="mode-hint" aria-live="polite">{{ modeHint }}</p>

          <div class="pcard pcard--nodes" :class="{ 'is-muted': mode === 'direct' }">
            <div class="nodes__sub">
              <span>当前订阅</span>
              <b>示例配置</b>
              <AppIcon name="chevron" :size="11" />
            </div>
            <div class="nodes__group">
              <span class="nodes__chev" aria-hidden="true"><AppIcon name="chevron" :size="11" /></span>
              <span class="nodes__group-name">{{ currentGroup }}</span>
              <b class="nodes__current">{{ mode === 'direct' ? 'DIRECT' : selectedNode.name }}</b>
              <button
                class="test-btn"
                type="button"
                :disabled="mode === 'direct' || testing"
                @click="testNodes"
              >
                {{ testing ? '测速中' : '延迟测试' }}
              </button>
              <span class="nodes__more" aria-hidden="true"><AppIcon name="chevron" :size="11" /></span>
            </div>
            <div class="nodes__list">
              <button
                v-for="node in nodes"
                :key="node.id"
                class="node"
                :class="{ 'is-selected': selectedNodeId === node.id && mode !== 'direct' }"
                type="button"
                :disabled="mode === 'direct' || node.delay === null"
                :aria-pressed="selectedNodeId === node.id && mode !== 'direct'"
                @click="selectNode(node)"
              >
                <span class="node__name">{{ node.name }}</span>
                <span class="node__delay latin">{{ node.delay === null ? '···' : `${node.delay} ms` }}</span>
              </button>
            </div>
            <p v-if="mode === 'direct'" class="nodes__blocked">直连模式不经过代理节点</p>
          </div>

          <div class="pcard pcard--extra" aria-hidden="true">
            <span class="nodes__chev"><AppIcon name="chevron" :size="11" /></span>
            <span class="extra__name latin">GLOBAL</span>
            <span class="extra__current latin">DIRECT</span>
            <span class="extra__pill">延迟测试</span>
            <span class="nodes__more"><AppIcon name="chevron" :size="11" /></span>
          </div>
        </div>

        <div class="phone__toast" :class="{ 'is-visible': !!toast }" role="status">{{ toast }}</div>

        <nav class="pnav" aria-label="应用页面演示">
          <button type="button" class="is-active" aria-current="page">
            <AppIcon name="home" :size="19" :stroke-width="1.9" />
            <span>首页</span>
          </button>
          <button type="button" @click="onNavClick('配置')">
            <AppIcon name="config" :size="19" :stroke-width="1.9" />
            <span>配置</span>
          </button>
          <button type="button" @click="onNavClick('工具')">
            <AppIcon name="tools" :size="19" :stroke-width="1.9" />
            <span>工具</span>
          </button>
        </nav>
        <span class="phone__homebar" aria-hidden="true"></span>
      </div>
    </div>
    <p class="demo__note">界面交互演示 · 数据为模拟，不建立真实 VPN 连接或传输数据</p>
  </div>
</template>

<style scoped>
.demo {
  position: relative;
  z-index: 2;
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 15px;
}

.phone {
  position: relative;
  width: min(332px, calc(100vw - 44px));
  min-height: 0;
  aspect-ratio: 332 / 648;
  padding: 7px;
  border-radius: 50px;
  background: linear-gradient(148deg, #d7dbe3 0%, #6d7381 14%, #2b2f39 36%, #1a1d25 56%, #4a505d 80%, #c9ced7 100%);
  box-shadow:
    0 54px 90px -38px rgba(9, 29, 84, 0.62),
    0 22px 38px -20px rgba(9, 29, 84, 0.35),
    inset 0 0 0 1px rgba(255, 255, 255, 0.35);
}

.phone__btn {
  position: absolute;
  display: block;
  border-radius: 2px;
  background: linear-gradient(180deg, #9ea4b1, #3d424e 45%, #8f95a2);
}

.phone__btn--mute {
  left: -2px;
  top: 98px;
  width: 3px;
  height: 22px;
}

.phone__btn--vol {
  left: -2px;
  top: 132px;
  width: 3px;
  height: 46px;
}

.phone__btn--power {
  right: -2px;
  top: 150px;
  width: 3px;
  height: 62px;
}

.phone__screen {
  position: relative;
  display: flex;
  flex-direction: column;
  height: 100%;
  overflow: hidden;
  border-radius: 43px;
  background:
    radial-gradient(64% 36% at 88% 4%, rgba(196, 216, 255, 0.42), transparent 70%),
    linear-gradient(180deg, #f5f6f9 0%, #eef1f6 46%, #e9edf5 100%);
  color: #0d1526;
  isolation: isolate;
}

.phone__status {
  position: relative;
  z-index: 4;
  display: flex;
  align-items: center;
  justify-content: space-between;
  flex-shrink: 0;
  height: 34px;
  padding: 8px 20px 0;
  line-height: 1;
}

.phone__time {
  font-size: 12px;
  font-weight: 800;
  letter-spacing: -0.01em;
}

.phone__cam {
  position: absolute;
  left: 50%;
  top: 10px;
  width: 13px;
  height: 13px;
  border-radius: 50%;
  background: radial-gradient(circle at 36% 32%, #2c3f63 0%, #0b1220 42%, #03060c 100%);
  box-shadow: inset 0 0 0 1px rgba(255, 255, 255, 0.1);
  transform: translateX(-50%);
}

.phone__indicators {
  display: flex;
  align-items: center;
  gap: 5px;
  font-size: 9px;
  font-weight: 800;
}

.phone__wifi {
  width: 13px;
  height: 10px;
}

.sig {
  display: flex;
  align-items: flex-end;
  gap: 1.5px;
  height: 9px;
}

.sig b {
  display: block;
  width: 2px;
  border-radius: 1px;
  background: #0d1526;
}

.sig b:nth-child(1) { height: 3px; }
.sig b:nth-child(2) { height: 5px; }
.sig b:nth-child(3) { height: 7px; }
.sig b:nth-child(4) { height: 9px; }

.batt {
  position: relative;
  display: inline-flex;
  align-items: center;
  justify-content: center;
  width: 23px;
  height: 11px;
  border: 1.2px solid rgba(13, 21, 38, 0.55);
  border-radius: 3.5px;
}

.batt::after {
  content: '';
  position: absolute;
  right: -3px;
  top: 3px;
  width: 1.5px;
  height: 4px;
  border-radius: 0 1px 1px 0;
  background: rgba(13, 21, 38, 0.55);
}

.batt__fill {
  position: absolute;
  left: 1px;
  top: 1px;
  bottom: 1px;
  width: 46%;
  border-radius: 1.5px;
  background: #0d1526;
}

.batt em {
  position: relative;
  z-index: 1;
  font-size: 6.5px;
  font-style: normal;
  font-weight: 800;
  line-height: 1;
}

.phone__scroll {
  flex: 1;
  min-height: 0;
  display: flex;
  flex-direction: column;
  gap: 7px;
  padding: 3px 13px 78px;
  overflow-y: auto;
  overscroll-behavior: contain;
  scrollbar-width: none;
}

.phone__scroll::-webkit-scrollbar {
  display: none;
}

.phone__head {
  display: flex;
  align-items: center;
  justify-content: space-between;
  flex-shrink: 0;
  padding: 1px 3px 2px;
}

.phone__title {
  font-size: 23px;
  font-weight: 800;
  letter-spacing: -0.045em;
  line-height: 1.1;
}

.phone__sub {
  margin-top: 3px;
  color: #808a9e;
  font-size: 11.5px;
  line-height: 1.25;
}

.phone__app {
  display: grid;
  place-items: center;
  width: 38px;
  height: 38px;
  overflow: hidden;
  border-radius: 50%;
  background: linear-gradient(160deg, #ffffff 0%, #eef3fb 100%);
  box-shadow:
    0 5px 14px -6px rgba(22, 44, 94, 0.32),
    inset 0 0 0 1px rgba(255, 255, 255, 0.9);
}

.phone__app img {
  width: 31px;
  height: 31px;
  object-fit: contain;
}

.pcard {
  position: relative;
  flex-shrink: 0;
  border-radius: 20px;
  background: #fff;
  box-shadow:
    0 1px 2px rgba(16, 36, 84, 0.04),
    0 10px 24px -18px rgba(16, 36, 84, 0.3);
}

.pcard--conn {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 8px;
  padding: 10px 10px 10px 14px;
}

.conn__copy {
  min-width: 0;
}

.pcard__name {
  font-size: 14.5px;
  font-weight: 700;
  line-height: 1.3;
  letter-spacing: -0.01em;
}

.conn__state {
  display: flex;
  align-items: center;
  gap: 5px;
  margin-top: 4px;
  color: #828ca0;
  font-size: 10.5px;
  line-height: 1.25;
}

.state-dot {
  flex-shrink: 0;
  width: 6px;
  height: 6px;
  border-radius: 50%;
  background: #c2cad9;
  transition: background-color 0.25s ease, box-shadow 0.25s ease;
}

.is-connected .state-dot {
  background: #1bbf8f;
  box-shadow: 0 0 0 3px rgba(27, 191, 143, 0.14);
}

.is-connected .conn__state {
  color: #0f9d78;
}

.is-connecting .state-dot {
  background: var(--amber);
  animation: pulse-dot 1s ease-in-out infinite;
}

.connect-btn {
  display: inline-flex;
  align-items: center;
  justify-content: center;
  gap: 5px;
  flex-shrink: 0;
  min-width: 74px;
  height: 36px;
  padding: 0 17px;
  border-radius: 999px;
  background: #3474ff;
  color: #fff;
  font-size: 13px;
  font-weight: 700;
  line-height: 1;
  box-shadow: 0 10px 18px -10px rgba(52, 116, 255, 0.9);
  transition:
    background-color 0.25s ease,
    transform 0.2s ease,
    box-shadow 0.25s ease;
}

.connect-btn:hover {
  background: #2563f0;
  transform: translateY(-1px);
}

.connect-btn.is-on {
  background: #101a30;
  box-shadow: 0 10px 18px -10px rgba(16, 26, 48, 0.6);
}

.connect-btn.is-on:hover {
  background: #22304d;
}

.connect-btn.is-busy {
  opacity: 0.84;
}

.spinner {
  width: 10px;
  height: 10px;
  border: 1.5px solid rgba(255, 255, 255, 0.4);
  border-top-color: #fff;
  border-radius: 50%;
  animation: spin 0.7s linear infinite;
}

.pcard--traffic {
  padding: 13px 14px 12px;
}

.traffic__head {
  display: flex;
  align-items: baseline;
  justify-content: space-between;
  gap: 8px;
}

.pcard__title {
  font-size: 15px;
  font-weight: 800;
  line-height: 1.3;
  letter-spacing: -0.01em;
}

.traffic__session {
  color: #8b94a8;
  font-size: 9.5px;
  white-space: nowrap;
}

.traffic__session b {
  color: #55627a;
  font-weight: 700;
}

.traffic__rates {
  display: grid;
  grid-template-columns: 1fr 1fr;
  gap: 8px;
  margin-top: 7px;
}

.traffic__rates > div {
  min-width: 0;
}

.rate {
  font-size: 25px;
  font-weight: 800;
  line-height: 1.15;
  letter-spacing: -0.035em;
  white-space: nowrap;
}

.rate--up { color: #ff9a1f; }
.rate--down { color: #3f73ff; }

.traffic__rates span {
  display: block;
  margin-top: 2px;
  color: #8b94a8;
  font-size: 10.5px;
  line-height: 1.25;
}

.traffic__month {
  display: flex;
  align-items: flex-end;
  justify-content: space-between;
  gap: 8px;
  margin-top: 9px;
  padding-top: 9px;
  border-top: 1px solid #edf0f6;
}

.traffic__label {
  font-size: 14px;
  font-weight: 700;
  line-height: 1.3;
  letter-spacing: -0.01em;
}

.traffic__hint {
  margin-top: 2px;
  color: #98a1b4;
  font-size: 9.5px;
  line-height: 1.25;
}

.traffic__total {
  color: #3474ff;
  font-size: 22px;
  font-weight: 800;
  line-height: 1.1;
  letter-spacing: -0.035em;
  white-space: nowrap;
}

.traffic__rows {
  display: grid;
  gap: 4px;
  margin-top: 9px;
}

.traffic__rows > div {
  display: flex;
  align-items: center;
  justify-content: space-between;
  color: #44506a;
  font-size: 11.5px;
  line-height: 1.35;
}

.traffic__rows b {
  color: #182238;
  font-weight: 700;
}

.traffic__footnote {
  margin-top: 8px;
  color: #a0a8b9;
  font-size: 9px;
  line-height: 1.35;
}

.modes {
  display: grid;
  grid-template-columns: repeat(3, 1fr);
  gap: 7px;
  flex-shrink: 0;
  margin-top: 2px;
}

.modes button {
  height: 42px;
  border-radius: 14px;
  background: #fff;
  color: #1b263e;
  font-size: 14px;
  font-weight: 700;
  line-height: 1;
  box-shadow:
    0 1px 2px rgba(16, 36, 84, 0.04),
    0 8px 18px -14px rgba(16, 36, 84, 0.32);
  transition:
    background-color 0.25s ease,
    color 0.25s ease,
    transform 0.2s ease,
    box-shadow 0.25s ease;
}

.modes button:hover {
  transform: translateY(-1px);
}

.modes button.is-active {
  background: #3474ff;
  color: #fff;
  box-shadow: 0 10px 18px -10px rgba(52, 116, 255, 0.9);
}

.mode-hint {
  min-height: 12px;
  margin: -2px 3px 0;
  overflow: hidden;
  color: #8b94a8;
  font-size: 9.5px;
  line-height: 1.3;
  text-overflow: ellipsis;
  white-space: nowrap;
  flex-shrink: 0;
}

.pcard--nodes {
  padding: 9px 11px 11px;
  overflow: hidden;
}

.nodes__sub {
  display: flex;
  align-items: center;
  gap: 5px;
  padding-bottom: 8px;
  border-bottom: 1px solid #f0f2f7;
  color: #8b94a8;
  font-size: 10px;
  line-height: 1.3;
}

.nodes__sub b {
  color: #4d5a73;
  font-weight: 600;
}

.nodes__sub svg {
  color: #aab2c3;
}

.nodes__group {
  display: flex;
  align-items: center;
  gap: 5px;
  padding: 9px 0 8px;
  min-width: 0;
  font-size: 12.5px;
  font-weight: 700;
  white-space: nowrap;
}

.nodes__chev {
  display: grid;
  place-items: center;
  color: #7f889c;
  transform: rotate(90deg);
}

.nodes__group-name {
  letter-spacing: -0.01em;
}

.nodes__current {
  margin-left: 2px;
  overflow: hidden;
  color: #8b94a8;
  font-size: 10px;
  font-weight: 600;
  text-overflow: ellipsis;
}

.test-btn {
  flex-shrink: 0;
  height: 25px;
  margin-left: auto;
  padding: 0 10px;
  border-radius: 999px;
  background: #f0f2f7;
  color: #33405a;
  font-size: 9.5px;
  font-weight: 700;
  line-height: 1;
  transition:
    background-color 0.2s ease,
    color 0.2s ease,
    opacity 0.2s ease;
}

.test-btn:hover:not(:disabled) {
  background: #e4edff;
  color: #2f5bff;
}

.nodes__more {
  display: grid;
  place-items: center;
  flex-shrink: 0;
  color: #aab2c3;
}

.nodes__list {
  display: grid;
  grid-template-columns: repeat(3, minmax(0, 1fr));
  gap: 6px;
  transition: opacity 0.25s ease;
}

.node {
  display: flex;
  flex-direction: column;
  align-items: flex-start;
  gap: 3px;
  min-width: 0;
  padding: 7px 8px;
  border: 1px solid #eef1f6;
  border-radius: 12px;
  background: #f7f9fd;
  text-align: left;
  transition:
    border-color 0.2s ease,
    background-color 0.2s ease,
    box-shadow 0.2s ease,
    opacity 0.2s ease;
}

.node:hover:not(:disabled) {
  border-color: #c7d6ff;
  background: #f1f5ff;
}

.node.is-selected {
  border-color: #3474ff;
  background: #eef4ff;
  box-shadow: inset 0 0 0 1px #3474ff;
}

.node:disabled {
  opacity: 0.45;
}

.node__name {
  max-width: 100%;
  overflow: hidden;
  font-size: 10px;
  font-weight: 700;
  line-height: 1.3;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.node__delay {
  color: #8b94a8;
  font-size: 9px;
  font-weight: 700;
  line-height: 1.3;
  white-space: nowrap;
}

.node.is-selected .node__delay {
  color: #2f5bff;
}

.pcard--nodes.is-muted .nodes__list,
.pcard--nodes.is-muted .test-btn {
  opacity: 0.22;
}

.nodes__blocked {
  position: absolute;
  inset: 0;
  display: grid;
  place-items: center;
  border-radius: inherit;
  background: rgba(255, 255, 255, 0.72);
  color: #34415e;
  font-size: 11px;
  font-weight: 700;
  backdrop-filter: blur(1.5px);
  pointer-events: none;
}

.pcard--extra {
  display: flex;
  align-items: center;
  gap: 6px;
  flex-shrink: 0;
  padding: 11px 12px;
  font-size: 12.5px;
  font-weight: 700;
  line-height: 1.3;
  white-space: nowrap;
}

.extra__name {
  letter-spacing: -0.01em;
}

.extra__current {
  color: #8b94a8;
  font-size: 10px;
  font-weight: 600;
}

.extra__pill {
  margin-left: auto;
  height: 25px;
  padding: 0 10px;
  border-radius: 999px;
  background: #f0f2f7;
  color: #33405a;
  font-size: 9.5px;
  line-height: 25px;
}

.phone__toast {
  position: absolute;
  right: 18px;
  bottom: 88px;
  left: 18px;
  z-index: 9;
  padding: 9px 12px;
  border-radius: 14px;
  background: rgba(13, 21, 38, 0.9);
  color: #fff;
  font-size: 10.5px;
  line-height: 1.45;
  text-align: center;
  pointer-events: none;
  opacity: 0;
  transform: translateY(6px);
  transition:
    opacity 0.25s ease,
    transform 0.25s ease;
}

.phone__toast.is-visible {
  opacity: 1;
  transform: none;
}

/* 悬浮光感胶囊：与真机底部 Dock 一致，内容从下方滚过并被毛玻璃虚化 */
.pnav {
  position: absolute;
  left: 50%;
  bottom: 24px;
  z-index: 8;
  display: grid;
  grid-template-columns: repeat(3, 1fr);
  align-items: center;
  width: 62%;
  min-width: 190px;
  height: 54px;
  padding: 4px 7px;
  overflow: hidden;
  border: 1px solid rgba(255, 255, 255, 0.82);
  border-radius: 999px;
  background:
    linear-gradient(180deg, rgba(255, 255, 255, 0.83) 0%, rgba(246, 249, 255, 0.64) 100%);
  box-shadow:
    0 16px 32px -14px rgba(31, 56, 124, 0.42),
    0 4px 10px -5px rgba(31, 56, 124, 0.18),
    inset 0 1px 1px rgba(255, 255, 255, 0.98),
    inset 0 -1px 1px rgba(255, 255, 255, 0.5);
  backdrop-filter: blur(22px) saturate(190%);
  -webkit-backdrop-filter: blur(22px) saturate(190%);
  transform: translateX(-50%);
  isolation: isolate;
}

.pnav::before {
  content: '';
  position: absolute;
  inset: 0;
  z-index: -1;
  border-radius: inherit;
  background:
    radial-gradient(58% 92% at 18% 0%, rgba(255, 255, 255, 0.9), transparent 62%),
    linear-gradient(112deg, transparent 34%, rgba(255, 255, 255, 0.38) 46%, transparent 58%);
  pointer-events: none;
}

.pnav button {
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  gap: 3px;
  height: 44px;
  border-radius: 999px;
  color: #7f889c;
  font-size: 9.5px;
  font-weight: 700;
  line-height: 1;
  transition:
    color 0.2s ease,
    transform 0.2s ease;
}

.pnav button svg {
  width: 19px;
  height: 19px;
}

.pnav button:hover {
  color: #14203a;
}

.pnav button:active {
  transform: scale(0.94);
}

.pnav button.is-active {
  color: #2f6bff;
}

.phone__homebar {
  position: absolute;
  left: 50%;
  bottom: 7px;
  z-index: 9;
  width: 35%;
  height: 4px;
  border-radius: 999px;
  background: rgba(13, 21, 38, 0.26);
  transform: translateX(-50%);
}

.demo__note {
  display: inline-flex;
  align-items: center;
  gap: 7px;
  max-width: 100%;
  padding: 6px 12px;
  border: 1px solid rgba(255, 255, 255, 0.9);
  border-radius: 999px;
  background: rgba(255, 255, 255, 0.64);
  color: var(--muted);
  font-size: 11.5px;
  font-weight: 500;
  line-height: 1.45;
  white-space: nowrap;
  backdrop-filter: blur(10px);
}

.demo__note::before {
  content: '';
  flex-shrink: 0;
  width: 6px;
  height: 6px;
  border-radius: 50%;
  background: var(--mint);
  box-shadow: 0 0 0 3px rgba(22, 191, 164, 0.16);
}

@keyframes spin {
  to { transform: rotate(360deg); }
}

@keyframes pulse-dot {
  50% { opacity: 0.45; }
}

@media (max-width: 360px) {
  .demo__note {
    font-size: 10px;
    white-space: normal;
    text-align: center;
  }
}
</style>
