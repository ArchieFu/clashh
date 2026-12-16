<script setup>
import { ref, computed } from 'vue';
import AppIcon from './AppIcon.vue';
import { DOCS, REPO_URL } from '../data/content.js';

const steps = [
  {
    id: 'check',
    short: '准备手机',
    icon: 'monitor',
    title: '先看手机行不行',
    desc: 'ClashH 需要一台 HarmonyOS 6.1（API 23）及以上的 ARM64 真机，模拟器不行。再准备好你自己的订阅链接、YAML 配置文件或二维码——ClashH 不附带节点，也不提供订阅。',
    need: '一台鸿蒙真机 + 一份自己的配置',
    items: [
      '在手机「设置 → 关于手机」里确认系统版本',
      '准备好订阅链接、YAML 文件或二维码其中一种',
    ],
    note: '设备或系统版本不够，就暂时用不了。',
  },
  {
    id: 'tools',
    short: '准备电脑',
    icon: 'download',
    title: '在电脑上装好 DevEco Studio',
    desc: '目前安装 ClashH 需要一台电脑帮一次忙。先到华为开发者官网下载并安装 DevEco Studio（免费），这是把 ClashH 装进鸿蒙手机要用的官方工具。',
    need: '一台电脑 + DevEco Studio',
    items: [
      'Windows 或 macOS 电脑，留出足够磁盘空间',
      '从华为开发者官网下载并安装 DevEco Studio',
      '按华为官方说明，在手机上开启开发者模式并连接电脑',
    ],
    note: '第一次安装需要电脑配合，装好之后日常使用不再需要它。',
  },
  {
    id: 'install',
    short: '装进手机',
    icon: 'github',
    title: '照着 GitHub 上的指南装进手机',
    desc: '打开项目 GitHub 页面，跟着安装说明一步步操作即可。懂技术的朋友可以自己看文档完成；不想自己折腾，也可以请身边懂电脑的人照指南帮忙装一次。',
    need: 'GitHub 上的安装说明',
    items: [
      '打开仓库里的安装指南，按顺序照做',
      '遇到看不懂的术语，直接搜原文或问懂行的朋友',
    ],
    links: [
      { label: '打开 GitHub 仓库', href: REPO_URL, primary: true },
      { label: '查看安装指南', href: DOCS.build },
    ],
    note: '仓库里只有源码和文档，没有可以直接点开安装的成品。',
  },
  {
    id: 'connect',
    short: '导入连接',
    icon: 'rocket',
    title: '打开 ClashH，导入配置并连接',
    desc: '打开应用，在「配置」里用订阅链接、YAML 文件或二维码导入配置；回到「首页」选好规则 / 全局 / 直连，点「连接」，再按系统提示允许 VPN 授权。',
    need: '导入配置 → 点连接 → 允许 VPN',
    items: [
      '在「配置」导入订阅、YAML 文件或二维码',
      '确认配置旁出现「当前」标记',
      '回「首页」选好模式，点「连接」并允许系统 VPN 授权',
      '在桌面添加 2×1 卡片，以后点小火箭就能连接',
    ],
    note: '直连模式不会断开系统 VPN；要停止 VPN，请点「断开」。',
  },
];

const requirements = ['HarmonyOS 6.1 及以上', 'ARM64 真机', '需要一台电脑配合首次安装', '开源免费 · 不附带节点'];

const active = ref(0);
const activeStep = computed(() => steps[active.value]);

function selectStep(index) {
  active.value = index;
}

function go(delta) {
  const next = Math.min(steps.length - 1, Math.max(0, active.value + delta));
  if (next !== active.value) active.value = next;
}

function onStepKeydown(event, index) {
  const keys = ['ArrowDown', 'ArrowUp', 'ArrowRight', 'ArrowLeft', 'Home', 'End'];
  if (!keys.includes(event.key)) return;
  event.preventDefault();

  let next = index;
  if (event.key === 'ArrowDown' || event.key === 'ArrowRight') next = (index + 1) % steps.length;
  if (event.key === 'ArrowUp' || event.key === 'ArrowLeft') next = (index - 1 + steps.length) % steps.length;
  if (event.key === 'Home') next = 0;
  if (event.key === 'End') next = steps.length - 1;

  active.value = next;
  event.currentTarget.parentElement?.querySelectorAll('[role="tab"]')[next]?.focus();
}
</script>

<template>
  <section id="quickstart" class="section quickstart" aria-labelledby="quickstart-title">
    <div class="container">
      <div class="quickstart__head" v-reveal>
        <div>
          <p class="kicker">怎么安装</p>
          <h2 id="quickstart-title" class="section-title">四步，把它装进手机。</h2>
          <p class="section-lead">
            目前 ClashH 只发布源码，没有一键安装包。普通用户照着下面的顺序准备就行；懂技术的朋友可以直接去 GitHub 看文档。
          </p>
          <ul class="quickstart__req" aria-label="安装前需要准备">
            <li v-for="item in requirements" :key="item">{{ item }}</li>
          </ul>
        </div>
        <div class="quickstart__actions">
          <a class="btn btn--ghost" :href="REPO_URL" target="_blank" rel="noopener noreferrer">
            <AppIcon name="github" :size="17" />
            GitHub 仓库
          </a>
          <a class="quickstart__doc" :href="DOCS.build" target="_blank" rel="noopener noreferrer">
            安装指南
            <AppIcon name="arrow-up-right" :size="15" />
          </a>
        </div>
      </div>

      <div class="builder" v-reveal="80">
        <div class="steps" role="tablist" aria-label="安装 ClashH 的四个步骤" aria-orientation="vertical">
          <button
            v-for="(step, index) in steps"
            :id="`step-tab-${step.id}`"
            :key="step.id"
            class="step"
            :class="{ 'is-active': active === index, 'is-passed': index < active }"
            type="button"
            role="tab"
            :aria-selected="active === index"
            aria-controls="step-panel"
            :tabindex="active === index ? 0 : -1"
            @click="selectStep(index)"
            @keydown="onStepKeydown($event, index)"
          >
            <span class="step__marker latin">0{{ index + 1 }}</span>
            <span class="step__content">
              <span class="step__short">{{ step.short }}</span>
              <span class="step__title">{{ step.title }}</span>
              <Transition name="step-desc">
                <span v-if="active === index" class="step__desc">{{ step.desc }}</span>
              </Transition>
            </span>
          </button>
        </div>

        <div
          id="step-panel"
          class="guide"
          role="tabpanel"
          :aria-labelledby="`step-tab-${activeStep.id}`"
        >
          <div class="guide__bar">
            <span class="guide__step">
              <AppIcon :name="activeStep.icon" :size="16" />
              <span>第 {{ active + 1 }} 步，共 {{ steps.length }} 步</span>
            </span>
            <span class="guide__need">{{ activeStep.need }}</span>
          </div>

          <div class="guide__body">
            <Transition name="term" mode="out-in">
              <div :key="activeStep.id" class="guide__content">
                <h3>{{ activeStep.title }}</h3>
                <p class="guide__desc">{{ activeStep.desc }}</p>
                <ul class="guide__list">
                  <li v-for="item in activeStep.items" :key="item">
                    <span class="guide__check" aria-hidden="true">
                      <AppIcon name="check" :size="12" :stroke-width="2.6" />
                    </span>
                    {{ item }}
                  </li>
                </ul>
                <div v-if="activeStep.links" class="guide__actions">
                  <a
                    v-for="link in activeStep.links"
                    :key="link.href"
                    class="guide__link"
                    :class="{ 'is-primary': link.primary }"
                    :href="link.href"
                    target="_blank"
                    rel="noopener noreferrer"
                  >
                    {{ link.label }}
                    <AppIcon name="arrow-up-right" :size="14" />
                  </a>
                </div>
              </div>
            </Transition>
          </div>

          <div class="guide__foot">
            <p class="guide__note">
              <AppIcon name="info" :size="14" />
              <span>{{ activeStep.note }}</span>
            </p>
            <div class="guide__nav">
              <button type="button" aria-label="上一步" :disabled="active === 0" @click="go(-1)">
                <AppIcon name="arrow-left" :size="16" />
              </button>
              <span class="latin guide__count">{{ active + 1 }} / {{ steps.length }}</span>
              <button
                type="button"
                aria-label="下一步"
                :disabled="active === steps.length - 1"
                @click="go(1)"
              >
                <AppIcon name="arrow-right" :size="16" />
              </button>
            </div>
          </div>
        </div>
      </div>

      <aside class="teaser" v-reveal="120" aria-label="侧载工具预告">
        <span class="teaser__badge">
          <span class="teaser__pulse" aria-hidden="true"></span>
          正在开发
        </span>
        <div class="teaser__copy">
          <h3>更省事的安装方式，正在路上。</h3>
          <p>
            <b>有谱助手：</b>一款全新的「侧载工具」正在开发中，大幅简化安装流程，降低安装难度，无需再下载安装开发者工具。
          </p>
        </div>
        <span class="teaser__coming">敬请期待</span>
      </aside>
    </div>
  </section>
</template>

<style scoped>
.quickstart {
  overflow: clip;
  background:
    radial-gradient(44% 44% at 98% 0%, rgba(127, 172, 255, 0.2), transparent 70%),
    linear-gradient(180deg, #f1f5fc 0%, #f8faff 100%);
}

.quickstart__head {
  display: flex;
  align-items: flex-end;
  justify-content: space-between;
  gap: 32px;
  margin-bottom: 46px;
}

.quickstart__actions {
  display: flex;
  flex-direction: column;
  align-items: flex-end;
  gap: 12px;
  flex-shrink: 0;
}

.quickstart__doc {
  display: inline-flex;
  align-items: center;
  gap: 6px;
  color: var(--blue-deep);
  font-size: 13px;
  font-weight: 700;
  line-height: 1.5;
  text-decoration: none;
  white-space: nowrap;
  transition: color 0.2s ease;
}

.quickstart__doc:hover {
  color: var(--blue);
}

.quickstart__req {
  display: flex;
  flex-wrap: wrap;
  gap: 8px;
  margin-top: 24px;
}

.quickstart__req li {
  padding: 6px 12px;
  border: 1px solid rgba(255, 255, 255, 0.95);
  border-radius: 999px;
  background: rgba(255, 255, 255, 0.72);
  color: var(--ink-2);
  font-size: 12.5px;
  font-weight: 500;
  line-height: 1.5;
  box-shadow: 0 10px 22px -20px rgba(15, 42, 102, 0.4);
}

.builder {
  display: grid;
  grid-template-columns: minmax(0, 0.84fr) minmax(0, 1.16fr);
  gap: clamp(22px, 3.4vw, 44px);
  align-items: start;
}

.steps {
  display: flex;
  flex-direction: column;
  gap: 8px;
}

.step {
  position: relative;
  display: flex;
  align-items: flex-start;
  gap: 14px;
  width: 100%;
  padding: 16px 16px 16px 14px;
  border: 1px solid transparent;
  border-radius: 20px;
  color: var(--ink-2);
  text-align: left;
  transition:
    background-color 0.3s ease,
    border-color 0.3s ease,
    box-shadow 0.3s ease,
    color 0.3s ease;
}

.step:not(:last-child)::after {
  content: '';
  position: absolute;
  left: 34px;
  top: 56px;
  bottom: -18px;
  width: 2px;
  border-radius: 2px;
  background: var(--line-strong);
  transition: background-color 0.3s ease;
}

.step.is-passed::after {
  background: rgba(47, 91, 255, 0.4);
}

.step:hover {
  background: rgba(255, 255, 255, 0.52);
}

.step.is-active {
  border-color: rgba(255, 255, 255, 0.95);
  background: rgba(255, 255, 255, 0.86);
  color: var(--ink);
  box-shadow: 0 24px 48px -32px rgba(15, 42, 102, 0.42);
}

.step__marker {
  position: relative;
  z-index: 1;
  display: grid;
  place-items: center;
  flex-shrink: 0;
  width: 42px;
  height: 42px;
  border: 1.5px solid var(--line-strong);
  border-radius: 50%;
  background: #f8faff;
  color: var(--muted);
  font-size: 12px;
  font-weight: 800;
  letter-spacing: 0.02em;
  transition:
    background-color 0.3s ease,
    border-color 0.3s ease,
    color 0.3s ease,
    box-shadow 0.3s ease;
}

.step.is-passed .step__marker {
  border-color: rgba(47, 91, 255, 0.45);
  background: var(--blue-soft);
  color: var(--blue-deep);
}

.step.is-active .step__marker {
  border-color: var(--blue);
  background: var(--blue);
  color: #fff;
  box-shadow: 0 0 0 5px rgba(47, 91, 255, 0.13);
}

.step__content {
  display: flex;
  flex-direction: column;
  gap: 3px;
  min-width: 0;
  padding-top: 1px;
}

.step__short {
  color: var(--blue-deep);
  font-size: 11.5px;
  font-weight: 700;
  line-height: 1.4;
  letter-spacing: 0.03em;
}

.step__title {
  font-size: 15.5px;
  font-weight: 700;
  line-height: 1.55;
  letter-spacing: -0.01em;
}

.step__desc {
  display: block;
  margin-top: 4px;
  color: var(--muted);
  font-size: 13px;
  line-height: 1.8;
}

.step-desc-enter-active,
.step-desc-leave-active {
  transition:
    opacity 0.22s ease,
    transform 0.25s var(--ease-out);
}

.step-desc-enter-from,
.step-desc-leave-to {
  opacity: 0;
  transform: translateY(-4px);
}

.guide {
  display: flex;
  flex-direction: column;
  min-height: 436px;
  overflow: hidden;
  border: 1px solid rgba(169, 203, 255, 0.16);
  border-radius: 28px;
  background:
    radial-gradient(60% 70% at 88% 0%, rgba(47, 91, 255, 0.24), transparent 64%),
    linear-gradient(160deg, #091a3c 0%, #061229 60%, #07142f 100%);
  color: #e8f0ff;
  box-shadow:
    0 42px 80px -40px rgba(6, 18, 41, 0.75),
    inset 0 1px 0 rgba(255, 255, 255, 0.08);
}

.guide__bar {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 12px;
  padding: 15px 22px;
  border-bottom: 1px solid rgba(255, 255, 255, 0.09);
  background: rgba(255, 255, 255, 0.03);
}

.guide__step {
  display: inline-flex;
  align-items: center;
  flex-shrink: 0;
  gap: 8px;
  color: #a9bfe8;
  font-size: 12.5px;
  font-weight: 600;
  letter-spacing: 0.02em;
  white-space: nowrap;
}

.guide__step svg {
  color: var(--sky);
}

.guide__need {
  min-width: 0;
  padding: 5px 11px;
  border: 1px solid rgba(169, 203, 255, 0.22);
  border-radius: 999px;
  background: rgba(47, 91, 255, 0.16);
  color: #cfe0ff;
  font-size: 11.5px;
  font-weight: 600;
  line-height: 1.4;
  text-align: right;
}

.guide__body {
  display: flex;
  flex: 1;
  flex-direction: column;
  justify-content: center;
  padding: clamp(24px, 3vw, 34px) clamp(20px, 2.6vw, 30px) 26px;
}

.guide__content h3 {
  color: #fff;
  font-size: clamp(1.3rem, 1.9vw, 1.65rem);
  font-weight: 800;
  line-height: 1.35;
  letter-spacing: -0.02em;
}

.guide__desc {
  max-width: 34em;
  margin-top: 12px;
  color: #a9bfe8;
  font-size: 14px;
  line-height: 1.9;
}

.guide__list {
  display: grid;
  gap: 10px;
  margin-top: 22px;
}

.guide__list li {
  display: flex;
  align-items: flex-start;
  gap: 10px;
  color: #e3edff;
  font-size: 13.5px;
  line-height: 1.65;
}

.guide__check {
  display: grid;
  place-items: center;
  flex-shrink: 0;
  width: 20px;
  height: 20px;
  margin-top: 1px;
  border-radius: 50%;
  background: rgba(22, 191, 164, 0.22);
  color: #7ef0dc;
}

.guide__actions {
  display: flex;
  flex-wrap: wrap;
  gap: 10px;
  margin-top: 24px;
}

.guide__link {
  display: inline-flex;
  align-items: center;
  gap: 6px;
  padding: 9px 14px;
  border: 1px solid rgba(255, 255, 255, 0.16);
  border-radius: 999px;
  background: rgba(255, 255, 255, 0.06);
  color: #dce8ff;
  font-size: 12.5px;
  font-weight: 700;
  line-height: 1.5;
  text-decoration: none;
  transition:
    background-color 0.25s ease,
    border-color 0.25s ease,
    color 0.25s ease;
}

.guide__link:hover {
  border-color: rgba(169, 203, 255, 0.5);
  background: rgba(47, 91, 255, 0.24);
  color: #fff;
}

.guide__link.is-primary {
  border-color: transparent;
  background: #2f5bff;
  color: #fff;
  box-shadow: 0 12px 24px -14px rgba(47, 91, 255, 0.9);
}

.guide__link.is-primary:hover {
  background: #3e6bff;
}

.term-enter-active,
.term-leave-active {
  transition:
    opacity 0.2s ease,
    transform 0.26s var(--ease-out);
}

.term-enter-from {
  opacity: 0;
  transform: translateY(8px);
}

.term-leave-to {
  opacity: 0;
  transform: translateY(-6px);
}

.guide__foot {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  justify-content: space-between;
  gap: 12px 18px;
  padding: 16px 22px 18px;
  border-top: 1px solid rgba(255, 255, 255, 0.09);
  background: rgba(2, 9, 24, 0.36);
}

.guide__note {
  display: flex;
  align-items: flex-start;
  gap: 8px;
  max-width: 32em;
  color: #9db2d8;
  font-size: 12px;
  line-height: 1.7;
}

.guide__note svg {
  flex-shrink: 0;
  margin-top: 3px;
  color: var(--sky);
}

.guide__nav {
  display: inline-flex;
  align-items: center;
  gap: 8px;
  flex-shrink: 0;
}

.guide__nav button {
  display: grid;
  place-items: center;
  width: 34px;
  height: 34px;
  border: 1px solid rgba(255, 255, 255, 0.16);
  border-radius: 50%;
  background: rgba(255, 255, 255, 0.05);
  color: #e8f0ff;
  transition:
    background-color 0.25s ease,
    border-color 0.25s ease,
    opacity 0.25s ease;
}

.guide__nav button:hover:not(:disabled) {
  border-color: rgba(169, 203, 255, 0.6);
  background: rgba(47, 91, 255, 0.28);
}

.guide__nav button:disabled {
  opacity: 0.32;
}

.guide__count {
  min-width: 38px;
  color: #a9bfe8;
  font-size: 12px;
  font-weight: 700;
  text-align: center;
}

/* 侧载工具预告 */
.teaser {
  display: flex;
  align-items: center;
  gap: 20px;
  margin-top: 26px;
  padding: 22px 26px;
  border-radius: 26px;
  color: #fff;
  background:
    radial-gradient(60% 120% at 6% 0%, rgba(22, 191, 164, 0.28), transparent 60%),
    linear-gradient(135deg, #0c2250 0%, #0a1a3c 70%);
  box-shadow:
    0 30px 60px -36px rgba(8, 26, 72, 0.7),
    inset 0 1px 0 rgba(255, 255, 255, 0.12);
}

.teaser__badge {
  display: inline-flex;
  align-items: center;
  flex-shrink: 0;
  gap: 8px;
  padding: 7px 13px;
  border: 1px solid rgba(255, 255, 255, 0.16);
  border-radius: 999px;
  background: rgba(255, 255, 255, 0.08);
  color: #bfe9ff;
  font-size: 12px;
  font-weight: 700;
  white-space: nowrap;
}

.teaser__pulse {
  width: 7px;
  height: 7px;
  border-radius: 50%;
  background: #16bfa4;
  box-shadow: 0 0 0 4px rgba(22, 191, 164, 0.22);
  animation: teaser-pulse 2.4s ease-in-out infinite;
}

@keyframes teaser-pulse {
  50% {
    box-shadow: 0 0 0 7px rgba(22, 191, 164, 0.05);
  }
}

.teaser__copy {
  min-width: 0;
  flex: 1;
}

.teaser__copy h3 {
  font-size: 1.08rem;
  font-weight: 800;
  line-height: 1.4;
}

.teaser__copy p {
  margin-top: 4px;
  color: #a9bfe8;
  font-size: 13px;
  line-height: 1.75;
}

.teaser__copy b {
  color: #e8f0ff;
  font-weight: 700;
}

.teaser__coming {
  flex-shrink: 0;
  padding: 8px 15px;
  border-radius: 999px;
  background: #fff;
  color: #0c2250;
  font-size: 12.5px;
  font-weight: 800;
  white-space: nowrap;
}

@media (max-width: 1020px) {
  .quickstart__head {
    align-items: flex-start;
    flex-direction: column;
    gap: 22px;
    margin-bottom: 36px;
  }

  .quickstart__actions {
    align-items: center;
    flex-direction: row;
    flex-wrap: wrap;
    gap: 16px;
  }

  .builder {
    grid-template-columns: 1fr;
  }

  .steps {
    gap: 6px;
  }

  .step {
    padding: 13px 14px;
  }

  .step:not(:last-child)::after {
    top: 54px;
    bottom: -16px;
  }

  .guide {
    min-height: 0;
  }
}

@media (max-width: 720px) {
  .teaser {
    flex-direction: column;
    align-items: flex-start;
    gap: 12px;
    padding: 20px;
  }

  .teaser__copy {
    flex: none;
  }

  .teaser__coming {
    display: none;
  }
}

@media (max-width: 600px) {
  .step {
    gap: 12px;
    border-radius: 16px;
  }

  .step__marker {
    width: 38px;
    height: 38px;
  }

  .step:not(:last-child)::after {
    left: 32px;
    top: 50px;
    bottom: -16px;
  }

  .step__title {
    font-size: 14.5px;
  }

  .guide {
    border-radius: 22px;
  }

  .guide__bar {
    flex-wrap: wrap;
    padding: 12px 16px;
  }

  .guide__body {
    padding: 22px 18px 20px;
  }

  .guide__desc {
    font-size: 13.5px;
  }

  .guide__list li {
    font-size: 13px;
  }

  .guide__foot {
    padding: 14px 16px 16px;
  }
}

@media (prefers-reduced-motion: reduce) {
  .teaser__pulse {
    animation: none;
  }
}
</style>
