<script setup>
import { ref, reactive, onBeforeUnmount } from 'vue';
import AppIcon from './AppIcon.vue';

const widgetNodes = reactive([
  { name: '香港 01', delay: 32 },
  { name: '新加坡 01', delay: 58 },
  { name: '日本 01', delay: 76 },
]);

const widgetConnected = ref(false);
const widgetTesting = ref(false);
const testTimers = new Set();

function toggleWidget() {
  widgetConnected.value = !widgetConnected.value;
}

function testWidget() {
  if (widgetTesting.value) return;
  widgetTesting.value = true;
  widgetNodes.forEach((node) => {
    node.delay = null;
  });
  widgetNodes.forEach((node, index) => {
    const timer = setTimeout(() => {
      testTimers.delete(timer);
      node.delay = 22 + Math.round(Math.random() * 58);
      if (index === widgetNodes.length - 1) widgetTesting.value = false;
    }, 420 + index * 240);
    testTimers.add(timer);
  });
}

onBeforeUnmount(() => {
  testTimers.forEach((timer) => clearTimeout(timer));
  testTimers.clear();
});
</script>

<template>
  <section id="highlights" class="section highlights" aria-labelledby="highlights-title">
    <div class="container">
      <div class="highlights__head" v-reveal>
        <p class="kicker">为什么是 ClashH</p>
        <h2 id="highlights-title" class="section-title">为鸿蒙而生，也为顺手而来。</h2>
        <p class="section-lead">
          不是把别的客户端搬过来，而是照着鸿蒙的样子重新做了一遍：该在后台待着的时候安静守着，该出现的时候一碰就开。
        </p>
      </div>

      <div class="bento">
        <!-- 桌面卡片快速连接 -->
        <article class="hl hl--widget" v-reveal>
          <div class="hl__copy">
            <p class="hl__eyebrow">
              <span class="hl__icon"><AppIcon name="rocket" :size="17" /></span>
              桌面卡片
            </p>
            <h3>点一下火箭，连上。</h3>
            <p class="hl__desc">
              把 2×1 小卡片放在桌面：大字是正在用的订阅，小字是当前节点。点一下右边的小火箭就能连接或断开，不用先打开应用。
            </p>
            <ul class="hl__list">
              <li>
                <AppIcon name="check" :size="14" :stroke-width="2.4" />
                2×1 小卡片：订阅、当前节点，加上一个小火箭
              </li>
              <li>
                <AppIcon name="check" :size="14" :stroke-width="2.4" />
                2×2 卡片：3 个节点和延迟，还能直接测速
              </li>
              <li>
                <AppIcon name="check" :size="14" :stroke-width="2.4" />
                点卡片其他地方，直接进入 ClashH
              </li>
            </ul>
          </div>

          <div class="widget-stage">
            <div class="widget-stack">
              <div class="widget widget--wide" :class="{ 'is-on': widgetConnected }">
                <div class="widget__wide-copy">
                  <p class="widget__name">示例配置</p>
                  <p class="widget__node">香港 01</p>
                </div>
                <button
                  class="widget__rocket"
                  :class="{ 'is-on': widgetConnected }"
                  type="button"
                  :aria-pressed="widgetConnected"
                  :aria-label="widgetConnected ? '断开连接（界面演示）' : '连接（界面演示）'"
                  @click="toggleWidget"
                >
                  <AppIcon name="rocket" :size="19" :stroke-width="2" />
                </button>
              </div>

              <div class="widget widget--large" :class="{ 'is-on': widgetConnected }">
                <div class="widget__top">
                  <p class="widget__name">示例配置</p>
                  <button
                    class="widget__rocket"
                    :class="{ 'is-on': widgetConnected }"
                    type="button"
                    :aria-pressed="widgetConnected"
                    :aria-label="widgetConnected ? '断开连接（2×2 卡片演示）' : '连接（2×2 卡片演示）'"
                    @click="toggleWidget"
                  >
                    <AppIcon name="rocket" :size="15" :stroke-width="2" />
                  </button>
                </div>
                <ul class="widget__nodes">
                  <li
                    v-for="(node, index) in widgetNodes"
                    :key="node.name"
                    :class="{ 'is-current': widgetConnected && index === 0 }"
                  >
                    <i class="widget__dot" aria-hidden="true"></i>
                    <span>{{ node.name }}</span>
                    <b class="latin">{{ node.delay === null ? '···' : `${node.delay} ms` }}</b>
                  </li>
                </ul>
                <div class="widget__foot">
                  <span class="latin widget__more">+12</span>
                  <button class="widget__test" type="button" :disabled="widgetTesting" @click="testWidget">
                    {{ widgetTesting ? '测速中' : '测速' }}
                  </button>
                </div>
              </div>
            </div>
            <p class="widget-caption">
              <span aria-live="polite">当前：{{ widgetConnected ? '已连接' : '未连接' }}</span>
              <span>上为 2×1 小卡片，下为 2×2 卡片 · 点一下小火箭试试</span>
              <span>界面示意，数据为模拟</span>
            </p>
          </div>
        </article>

        <!-- 原生鸿蒙 -->
        <article class="hl hl--native" v-reveal="70">
          <div class="hl__copy">
            <p class="hl__eyebrow">
              <span class="hl__icon"><AppIcon name="monitor" :size="17" /></span>
              原生鸿蒙
            </p>
            <h3>不是套壳，是原生。</h3>
            <p class="hl__desc">
              界面用 ArkUI 从零搭起，连接交给系统 VPN。深浅色跟着系统走，手机和平板各有一套顺手的布局；支持的设备上，连底部胶囊都带着系统的沉浸光感。
            </p>
          </div>

          <div class="native-visual" aria-hidden="true">
            <div class="native-visual__chips">
              <span>深浅色跟随系统</span>
              <span>手机 / 平板自适应</span>
            </div>
            <div class="native-dock">
              <span class="is-active">
                <AppIcon name="home" :size="15" />
                首页
              </span>
              <span>
                <AppIcon name="config" :size="15" />
                配置
              </span>
              <span>
                <AppIcon name="tools" :size="15" />
                工具
              </span>
            </div>
          </div>
          <p class="hl__caption">界面示意 · 支持设备上使用系统沉浸光感材质</p>
        </article>

        <!-- 后台保活 -->
        <article class="hl hl--bg" v-reveal="70">
          <div class="hl__copy">
            <p class="hl__eyebrow">
              <span class="hl__icon hl__icon--mint"><AppIcon name="bell" :size="17" /></span>
              后台保活
            </p>
            <h3>退到后台，连接也守着。</h3>
            <p class="hl__desc">
              连上之后切去别的应用，ClashH 会向系统申请长时任务，让代理继续在后台运行。运行状态交给系统通知照看，一眼就知道它还在。
            </p>
          </div>

          <div class="bg-visual" aria-hidden="true">
            <div class="bg-apps">
              <span class="bg-apps__label">你正在用别的应用</span>
              <span class="bg-apps__tiles">
                <i></i><i></i><i></i><i></i>
              </span>
            </div>
            <div class="bg-notice">
              <span class="bg-notice__icon">
                <img src="/brand/box-cat.png" alt="" width="30" height="30" />
              </span>
              <div class="bg-notice__copy">
                <b>ClashH 代理已连接</b>
                <span>后台运行中</span>
              </div>
              <span class="bg-notice__tag">系统长时任务</span>
            </div>
          </div>
          <p class="hl__caption">前台不打扰，退到后台才申请 · 通知样式为示意</p>
        </article>

        <!-- 开源透明 -->
        <article class="hl hl--open" v-reveal>
          <div class="hl__copy">
            <p class="hl__eyebrow">
              <span class="hl__icon"><AppIcon name="code" :size="17" /></span>
              开源透明
            </p>
            <h3>东西从哪来，看得见。</h3>
            <p class="hl__desc">
              源码全部公开在 GitHub 上：界面、连接逻辑和每次改动都查得到，没有藏着掖着的成品。想自己动手的朋友，照着仓库里的安装说明就能把它装进手机。
            </p>
          </div>

          <div class="build-visual" aria-hidden="true">
            <ol class="build-flow">
              <li>GitHub 源码</li>
              <li class="build-flow__arrow"><AppIcon name="arrow-right" :size="14" /></li>
              <li>安装说明</li>
              <li class="build-flow__arrow"><AppIcon name="arrow-right" :size="14" /></li>
              <li class="build-flow__end">装进手机</li>
            </ol>
            <div class="open-tags">
              <span>GPL-3.0</span>
              <span>改动可查</span>
            </div>
          </div>
        </article>
      </div>
    </div>
  </section>
</template>

<style scoped>
.highlights {
  overflow: clip;
  background:
    radial-gradient(46% 36% at 96% 0%, rgba(127, 172, 255, 0.2), transparent 68%),
    linear-gradient(180deg, #f4f8fe 0%, #ecf2fb 100%);
}

.highlights__head {
  max-width: 760px;
  margin-bottom: clamp(34px, 4.4vw, 52px);
}

.bento {
  display: grid;
  grid-template-columns: repeat(12, minmax(0, 1fr));
  gap: 18px;
}

.hl {
  position: relative;
  display: flex;
  flex-direction: column;
  min-width: 0;
  padding: clamp(24px, 2.6vw, 36px);
  overflow: hidden;
  border-radius: 32px;
  background: #fff;
  box-shadow:
    0 28px 60px -42px rgba(15, 42, 102, 0.38),
    inset 0 1px 0 #fff;
  transition:
    transform 0.4s var(--ease-out),
    box-shadow 0.4s var(--ease-out);
}

.hl:hover {
  transform: translateY(-3px);
  box-shadow:
    0 36px 70px -42px rgba(15, 42, 102, 0.46),
    inset 0 1px 0 #fff;
}

.hl--widget {
  grid-column: span 7;
  display: grid;
  grid-template-columns: minmax(0, 1.04fr) minmax(0, 0.96fr);
  gap: clamp(18px, 2vw, 28px);
  align-items: center;
  color: #fff;
  background:
    radial-gradient(58% 64% at 88% 12%, rgba(84, 128, 255, 0.42), transparent 70%),
    radial-gradient(40% 44% at 4% 96%, rgba(24, 191, 164, 0.18), transparent 72%),
    linear-gradient(150deg, #0a1a3c 0%, #0c2250 54%, #071530 100%);
  box-shadow:
    0 34px 70px -38px rgba(8, 26, 72, 0.68),
    inset 0 1px 0 rgba(255, 255, 255, 0.12);
}

.hl--widget:hover {
  box-shadow:
    0 42px 80px -38px rgba(8, 26, 72, 0.74),
    inset 0 1px 0 rgba(255, 255, 255, 0.12);
}

.hl--widget::before {
  content: '';
  position: absolute;
  inset: 0;
  background-image:
    linear-gradient(rgba(169, 203, 255, 0.07) 1px, transparent 1px),
    linear-gradient(90deg, rgba(169, 203, 255, 0.07) 1px, transparent 1px);
  background-size: 44px 44px;
  -webkit-mask-image: radial-gradient(72% 72% at 76% 46%, #000, transparent 78%);
  mask-image: radial-gradient(72% 72% at 76% 46%, #000, transparent 78%);
  pointer-events: none;
}

.hl--widget .hl__copy,
.hl--widget .widget-stage {
  position: relative;
  z-index: 1;
}

.hl--native {
  grid-column: span 5;
  border: 1px solid rgba(255, 255, 255, 0.95);
}

.hl--bg {
  grid-column: span 5;
  border: 1px solid rgba(255, 255, 255, 0.95);
}

.hl--open {
  grid-column: span 7;
  border: 1px solid rgba(255, 255, 255, 0.95);
  background:
    radial-gradient(52% 70% at 100% 0%, rgba(140, 180, 255, 0.34), transparent 70%),
    linear-gradient(140deg, #e9f2ff 0%, #f6f9ff 58%, #eef7ff 100%);
}

.hl__eyebrow {
  display: inline-flex;
  align-items: center;
  gap: 9px;
  font-size: 13px;
  font-weight: 700;
  line-height: 1.4;
  letter-spacing: 0.02em;
  color: var(--blue);
}

.hl--widget .hl__eyebrow {
  color: #b9d0ff;
}

.hl__icon {
  display: grid;
  place-items: center;
  width: 32px;
  height: 32px;
  border-radius: 11px;
  background: #e8efff;
  color: var(--blue);
}

.hl__icon--mint {
  background: #e1f7f2;
  color: #0a9d83;
}

.hl--widget .hl__icon {
  background: rgba(255, 255, 255, 0.12);
  color: #dbe7ff;
  box-shadow: inset 0 0 0 1px rgba(255, 255, 255, 0.14);
}

.hl h3 {
  margin-top: 16px;
  font-size: clamp(1.45rem, 2.2vw, 1.95rem);
  font-weight: 800;
  line-height: 1.3;
  letter-spacing: -0.03em;
}

.hl__desc {
  margin-top: 12px;
  color: var(--ink-2);
  font-size: 14.5px;
  line-height: 1.85;
}

.hl--widget .hl__desc {
  color: #b6c7e6;
}

.hl__list {
  display: grid;
  gap: 8px;
  margin-top: 18px;
}

.hl__list li {
  display: flex;
  align-items: flex-start;
  gap: 8px;
  color: #d5e1f7;
  font-size: 13px;
  line-height: 1.6;
}

.hl__list svg {
  flex-shrink: 0;
  margin-top: 4px;
  color: #7fb2ff;
}

.hl__caption {
  margin-top: 12px;
  color: #8490a8;
  font-size: 11.5px;
  line-height: 1.5;
}

/* 桌面卡片示意 */
.widget-stage {
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 14px;
  padding: 22px 18px 16px;
  border: 1px solid rgba(255, 255, 255, 0.16);
  border-radius: 28px;
  background:
    radial-gradient(64% 58% at 18% 14%, rgba(255, 159, 63, 0.5), transparent 64%),
    radial-gradient(58% 64% at 88% 82%, rgba(47, 91, 255, 0.72), transparent 68%),
    linear-gradient(150deg, #263b6e 0%, #3c4d92 46%, #1b2c61 100%);
  box-shadow: inset 0 1px 0 rgba(255, 255, 255, 0.2);
}

.widget-stack {
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 12px;
  width: 100%;
}

.widget {
  position: relative;
  display: flex;
  flex-direction: column;
  width: min(100%, 196px);
  aspect-ratio: 1 / 1;
  padding: 13px 13px 11px;
  overflow: hidden;
  border: 1px solid rgba(255, 255, 255, 0.5);
  border-radius: 22px;
  background:
    linear-gradient(160deg, rgba(255, 255, 255, 0.36) 0%, rgba(255, 255, 255, 0.14) 54%, rgba(255, 255, 255, 0.22) 100%);
  box-shadow:
    0 22px 40px -20px rgba(5, 12, 34, 0.65),
    inset 0 1px 1px rgba(255, 255, 255, 0.62);
  color: #fff;
  backdrop-filter: blur(16px) saturate(1.3);
  transition:
    border-color 0.3s ease,
    box-shadow 0.3s ease,
    background-color 0.3s ease;
}

.widget--wide {
  flex-direction: row;
  align-items: center;
  justify-content: space-between;
  gap: 10px;
  width: min(100%, 300px);
  aspect-ratio: 2 / 1;
  padding: 16px 14px 16px 18px;
  border-radius: 24px;
}

.widget__wide-copy {
  position: relative;
  z-index: 1;
  min-width: 0;
}

.widget--wide .widget__name {
  padding-top: 0;
  font-size: 20px;
}

.widget__node {
  margin-top: 3px;
  overflow: hidden;
  color: rgba(255, 255, 255, 0.72);
  font-size: 12.5px;
  font-weight: 500;
  line-height: 1.4;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.widget--wide .widget__rocket {
  width: 40px;
  height: 40px;
}

.widget::before {
  content: '';
  position: absolute;
  inset: 0;
  background: radial-gradient(64% 52% at 82% 8%, rgba(255, 255, 255, 0.42), transparent 64%);
  pointer-events: none;
}

.widget.is-on {
  border-color: rgba(173, 204, 255, 0.78);
  background:
    linear-gradient(160deg, rgba(255, 255, 255, 0.4) 0%, rgba(208, 225, 255, 0.2) 54%, rgba(120, 162, 255, 0.26) 100%);
  box-shadow:
    0 24px 44px -20px rgba(5, 12, 34, 0.68),
    0 0 0 1px rgba(111, 160, 255, 0.25),
    inset 0 1px 1px rgba(255, 255, 255, 0.7);
}

.widget__top {
  position: relative;
  z-index: 1;
  display: flex;
  align-items: flex-start;
  justify-content: space-between;
  gap: 10px;
}

.widget__name {
  padding-top: 2px;
  font-size: 14.5px;
  font-weight: 800;
  line-height: 1.25;
  letter-spacing: -0.03em;
  text-shadow: 0 2px 10px rgba(8, 20, 56, 0.25);
}

.widget__rocket {
  display: grid;
  place-items: center;
  flex-shrink: 0;
  width: 32px;
  height: 32px;
  border: 1px solid rgba(255, 255, 255, 0.4);
  border-radius: 50%;
  background: rgba(255, 255, 255, 0.2);
  color: rgba(255, 255, 255, 0.86);
  box-shadow: inset 0 1px 0 rgba(255, 255, 255, 0.45);
  backdrop-filter: blur(8px);
  transition:
    background-color 0.25s ease,
    color 0.25s ease,
    box-shadow 0.3s ease,
    transform 0.25s var(--ease-out);
}

.widget__rocket svg {
  transition: transform 0.35s var(--ease-out);
}

.widget__rocket:hover {
  background: rgba(255, 255, 255, 0.34);
  transform: translateY(-1px);
}

.widget__rocket:active {
  transform: scale(0.94);
}

.widget__rocket.is-on {
  background: linear-gradient(150deg, #4c86ff, #2f5bff);
  color: #fff;
  box-shadow:
    0 0 0 5px rgba(84, 134, 255, 0.24),
    0 10px 20px -8px rgba(6, 18, 52, 0.6),
    inset 0 1px 0 rgba(255, 255, 255, 0.35);
}

.widget__rocket.is-on svg {
  transform: translateY(-1px) scale(1.06);
}

.widget__nodes {
  position: relative;
  z-index: 1;
  display: grid;
  gap: 0;
  margin-top: 8px;
}

.widget__nodes li {
  display: flex;
  align-items: center;
  gap: 6px;
  padding: 4.5px 0;
  color: rgba(255, 255, 255, 0.78);
  font-size: 11.5px;
  font-weight: 500;
  line-height: 1.4;
}

.widget__dot {
  flex-shrink: 0;
  width: 4px;
  height: 4px;
  border-radius: 50%;
  background: rgba(255, 255, 255, 0.45);
  transition: background-color 0.25s ease, box-shadow 0.25s ease;
}

.widget__nodes b {
  margin-left: auto;
  color: rgba(255, 255, 255, 0.64);
  font-size: 10px;
  font-weight: 600;
}

.widget__nodes li.is-current {
  color: #fff;
  font-weight: 700;
}

.widget__nodes li.is-current .widget__dot {
  background: #8ff5df;
  box-shadow: 0 0 0 3px rgba(143, 245, 223, 0.22);
}

.widget__nodes li.is-current b {
  color: #d9e7ff;
}

.widget__foot {
  position: relative;
  z-index: 1;
  display: flex;
  align-items: center;
  justify-content: space-between;
  margin-top: auto;
  padding-top: 4px;
}

.widget__more {
  color: rgba(255, 255, 255, 0.82);
  font-size: 11px;
  font-weight: 700;
}

.widget__test {
  padding: 3px 10px;
  border: 1px solid rgba(255, 255, 255, 0.3);
  border-radius: 999px;
  background: rgba(255, 255, 255, 0.16);
  color: #fff;
  font-size: 10px;
  font-weight: 700;
  line-height: 1.4;
  transition:
    background-color 0.2s ease,
    opacity 0.2s ease;
}

.widget__test:hover:not(:disabled) {
  background: rgba(255, 255, 255, 0.28);
}

.widget__test:disabled {
  opacity: 0.6;
}

.widget-caption {
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 3px;
  color: rgba(214, 227, 250, 0.7);
  font-size: 10.5px;
  line-height: 1.5;
  text-align: center;
}

.widget-caption span:first-child {
  color: #fff;
  font-size: 11.5px;
  font-weight: 700;
}

/* 原生鸿蒙示意 */
.native-visual {
  position: relative;
  display: flex;
  flex-direction: column;
  gap: 14px;
  margin-top: auto;
  padding: 16px;
  overflow: hidden;
  border-radius: 24px;
  background:
    radial-gradient(56% 74% at 12% 4%, rgba(255, 255, 255, 0.9), transparent 66%),
    radial-gradient(52% 64% at 92% 96%, rgba(125, 232, 214, 0.5), transparent 70%),
    linear-gradient(140deg, #dbe8ff 0%, #e9f2ff 52%, #dff5f4 100%);
  isolation: isolate;
}

.native-visual::before {
  content: '';
  position: absolute;
  inset: 0;
  z-index: -1;
  background-image: radial-gradient(rgba(47, 91, 255, 0.18) 1px, transparent 1px);
  background-size: 16px 16px;
  opacity: 0.5;
  -webkit-mask-image: linear-gradient(180deg, #000, transparent 72%);
  mask-image: linear-gradient(180deg, #000, transparent 72%);
}

.hl--native .hl__caption {
  margin-top: 10px;
}

.native-visual__chips {
  display: flex;
  flex-wrap: wrap;
  gap: 6px;
}

.native-visual__chips span {
  padding: 5px 10px;
  border: 1px solid rgba(255, 255, 255, 0.9);
  border-radius: 999px;
  background: rgba(255, 255, 255, 0.68);
  color: #42527a;
  font-size: 10.5px;
  font-weight: 600;
  line-height: 1.4;
  box-shadow: 0 6px 14px -12px rgba(20, 50, 130, 0.5);
  backdrop-filter: blur(8px);
}

.native-dock {
  display: grid;
  grid-template-columns: repeat(3, 1fr);
  align-items: center;
  width: min(100%, 228px);
  height: 52px;
  margin: 10px auto 2px;
  padding: 4px 8px;
  border: 1px solid rgba(255, 255, 255, 0.85);
  border-radius: 999px;
  background: linear-gradient(180deg, rgba(255, 255, 255, 0.76), rgba(246, 249, 255, 0.48));
  box-shadow:
    0 16px 30px -16px rgba(31, 56, 124, 0.42),
    inset 0 1px 1px rgba(255, 255, 255, 0.98);
  backdrop-filter: blur(16px) saturate(180%);
}

.native-dock span {
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  gap: 3px;
  color: #7f889c;
  font-size: 9.5px;
  font-weight: 700;
  line-height: 1;
}

.native-dock span.is-active {
  color: #2f6bff;
}

/* 后台保活示意 */
.bg-visual {
  position: relative;
  display: flex;
  flex-direction: column;
  gap: 14px;
  margin-top: auto;
  padding: 16px;
  overflow: hidden;
  border-radius: 24px;
  background:
    radial-gradient(52% 64% at 6% 0%, rgba(255, 255, 255, 0.9), transparent 64%),
    linear-gradient(140deg, #e3eeff 0%, #e6f3fb 48%, #ddf5ee 100%);
}

.bg-apps {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 10px;
}

.bg-apps__label {
  color: #63728f;
  font-size: 11px;
  font-weight: 600;
  line-height: 1.4;
}

.bg-apps__tiles {
  display: flex;
  gap: 6px;
}

.bg-apps__tiles i {
  display: block;
  width: 26px;
  height: 26px;
  border-radius: 9px;
  box-shadow: 0 6px 12px -8px rgba(15, 42, 102, 0.4);
}

.bg-apps__tiles i:nth-child(1) { background: linear-gradient(145deg, #ffd08a, #ff9f3f); }
.bg-apps__tiles i:nth-child(2) { background: linear-gradient(145deg, #93b4ff, #2f5bff); }
.bg-apps__tiles i:nth-child(3) { background: linear-gradient(145deg, #8fe7d5, #16bfa4); }
.bg-apps__tiles i:nth-child(4) { background: linear-gradient(145deg, #d9e1f0, #9eabc4); }

.bg-notice {
  display: flex;
  align-items: center;
  gap: 10px;
  padding: 10px 12px;
  border: 1px solid rgba(255, 255, 255, 0.95);
  border-radius: 18px;
  background: rgba(255, 255, 255, 0.88);
  box-shadow:
    0 18px 34px -22px rgba(15, 42, 102, 0.45),
    inset 0 1px 0 #fff;
  backdrop-filter: blur(12px);
}

.bg-notice__icon {
  display: grid;
  place-items: center;
  flex-shrink: 0;
  width: 36px;
  height: 36px;
  overflow: hidden;
  border-radius: 11px;
  background: #eef4ff;
}

.bg-notice__icon img {
  width: 29px;
  height: 29px;
  object-fit: contain;
}

.bg-notice__copy {
  min-width: 0;
  line-height: 1.35;
}

.bg-notice__copy b {
  display: block;
  color: #101b32;
  font-size: 12px;
  font-weight: 800;
  white-space: nowrap;
}

.bg-notice__copy span {
  display: block;
  margin-top: 1px;
  color: #6f7b92;
  font-size: 10.5px;
}

.bg-notice__tag {
  flex-shrink: 0;
  margin-left: auto;
  padding: 4px 8px;
  border-radius: 999px;
  background: #e3f8f2;
  color: #0a8f76;
  font-size: 9.5px;
  font-weight: 700;
  line-height: 1.4;
  white-space: nowrap;
}

/* 开源流程示意 */
.build-visual {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: 12px 16px;
  margin-top: auto;
  padding-top: 24px;
}

.build-flow {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: 6px;
}

.build-flow li {
  display: inline-flex;
  align-items: center;
  min-height: 34px;
  padding: 6px 12px;
  border: 1px solid rgba(255, 255, 255, 0.95);
  border-radius: 999px;
  background: rgba(255, 255, 255, 0.74);
  color: #25365a;
  font-size: 12px;
  font-weight: 700;
  line-height: 1.4;
  white-space: nowrap;
  box-shadow: 0 8px 18px -16px rgba(20, 50, 130, 0.45);
}

.build-flow li.build-flow__arrow {
  min-height: 0;
  padding: 0 1px;
  border: 0;
  background: none;
  color: #8fa3c8;
  box-shadow: none;
}

.build-flow li.build-flow__end {
  border-color: transparent;
  background: #2f5bff;
  color: #fff;
  box-shadow: 0 10px 20px -12px rgba(47, 91, 255, 0.8);
}

.open-tags {
  display: flex;
  gap: 8px;
  margin-left: auto;
}

.open-tags span {
  padding: 7px 12px;
  border: 1px solid rgba(255, 255, 255, 0.95);
  border-radius: 999px;
  background: #fff;
  color: #25365a;
  font-size: 12px;
  font-weight: 700;
  line-height: 1.4;
  white-space: nowrap;
  box-shadow: 0 8px 18px -16px rgba(20, 50, 130, 0.45);
}

@media (max-width: 1020px) {
  .hl--widget,
  .hl--open {
    grid-column: span 12;
  }

  .hl--native,
  .hl--bg {
    grid-column: span 6;
  }
}

@media (max-width: 720px) {
  .bento {
    gap: 14px;
  }

  .hl {
    grid-column: span 12 !important;
    padding: 24px 22px;
    border-radius: 28px;
  }

  .hl--widget {
    grid-template-columns: 1fr;
    gap: 22px;
  }

  .widget-stage {
    padding: 18px 14px 14px;
    border-radius: 24px;
  }

  .build-visual {
    padding-top: 18px;
  }

  .open-tags {
    margin-left: 0;
  }
}

@media (max-width: 400px) {
  .widget__name {
    font-size: 13.5px;
  }

  .widget--wide .widget__name {
    font-size: 18px;
  }

  .open-tags {
    flex-wrap: wrap;
  }

  .bg-notice {
    flex-wrap: wrap;
  }

  .bg-notice__tag {
    margin-left: 46px;
  }
}
</style>
