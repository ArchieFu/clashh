<script setup>
import AppIcon from './AppIcon.vue';
import LiveDemo from './LiveDemo.vue';
import { REPO_URL } from '../data/content.js';

const facts = ['HarmonyOS 原生界面', '无需 ClashH 账号', '开源 · GPL-3.0'];
</script>

<template>
  <section id="top" class="hero" aria-labelledby="hero-title">
    <div class="hero__grid" aria-hidden="true"></div>
    <div class="hero__glow" aria-hidden="true"></div>

    <div class="container hero__inner">
      <div class="hero__text">
        <p class="hero__eyebrow">
          <span class="hero__eyebrow-dot" aria-hidden="true"></span>
          基于 mihomo 的鸿蒙原生网络代理客户端
        </p>
        <h1 id="hero-title" class="hero__title">
          <span class="hero__line">网络代理，</span>
          <span class="hero__choice">在鸿蒙更顺手。</span>
        </h1>
        <p class="hero__lead">
          导入已有的订阅或配置，在首页连接、切换分流模式、挑节点、测延迟。实时速度和每份配置的本月用量都能随手查看，不用另外注册 ClashH 账号。
        </p>

        <div class="hero__actions">
          <a class="btn btn--primary" :href="REPO_URL" target="_blank" rel="noopener noreferrer">
            <AppIcon name="github" :size="18" />
            查看源码
          </a>
          <a class="btn btn--ghost" href="#highlights">
            <AppIcon name="arrow-down" :size="17" />
            看看能做什么
          </a>
        </div>

        <ul class="hero__facts" aria-label="项目要点">
          <li v-for="fact in facts" :key="fact">
            <AppIcon name="check" :size="14" :stroke-width="2.4" />
            {{ fact }}
          </li>
        </ul>
      </div>

      <div class="hero__visual">
        <div class="stage" aria-hidden="true">
          <svg class="stage__orbit" viewBox="0 0 560 560">
            <circle cx="280" cy="280" r="262" class="orbit orbit--outer" />
            <circle cx="280" cy="280" r="198" class="orbit orbit--inner" />
            <circle cx="280" cy="280" r="262" class="orbit orbit--arc" />
            <circle cx="280" cy="18" r="6" class="satellite satellite--blue" />
            <circle cx="498" cy="402" r="5" class="satellite satellite--mint" />
            <circle cx="78" cy="404" r="4" class="satellite satellite--amber" />
          </svg>
          <span class="stage__glass stage__glass--back"></span>
          <span class="stage__glass stage__glass--front"></span>
        </div>

        <div class="packet packet--route" aria-hidden="true">
          <span class="packet__icon"><AppIcon name="rocket" :size="17" /></span>
          <div class="packet__copy">
            <b>桌面卡片</b>
            <span>不打开应用也能连接或断开</span>
          </div>
        </div>

        <div class="packet packet--speed" aria-hidden="true">
          <span class="packet__icon"><AppIcon name="bell" :size="17" /></span>
          <div class="packet__copy">
            <b>后台保活</b>
            <span>连接后可申请系统长时任务</span>
          </div>
        </div>

        <LiveDemo />
      </div>
    </div>
  </section>
</template>

<style scoped>
.hero {
  position: relative;
  overflow: clip;
  padding: clamp(128px, 15vh, 162px) 0 clamp(64px, 8vw, 100px);
  background:
    radial-gradient(52% 46% at 86% 34%, rgba(112, 161, 255, 0.34), transparent 68%),
    radial-gradient(36% 34% at 72% 82%, rgba(46, 205, 184, 0.13), transparent 72%),
    linear-gradient(180deg, #f6f9fe 0%, #edf3fc 100%);
}

.hero__grid {
  position: absolute;
  inset: 0;
  background-image:
    linear-gradient(rgba(24, 58, 150, 0.055) 1px, transparent 1px),
    linear-gradient(90deg, rgba(24, 58, 150, 0.055) 1px, transparent 1px);
  background-size: 64px 64px;
  -webkit-mask-image: radial-gradient(68% 68% at 74% 44%, #000 8%, transparent 74%);
  mask-image: radial-gradient(68% 68% at 74% 44%, #000 8%, transparent 74%);
  pointer-events: none;
}

.hero__glow {
  position: absolute;
  top: 2%;
  right: -140px;
  width: 680px;
  height: 680px;
  border-radius: 50%;
  background: radial-gradient(circle, rgba(125, 175, 255, 0.48), rgba(125, 175, 255, 0) 68%);
  pointer-events: none;
}

.hero__inner {
  position: relative;
  z-index: 1;
  display: grid;
  grid-template-columns: minmax(0, 1.06fr) minmax(0, 0.94fr);
  align-items: center;
  gap: clamp(32px, 5vw, 72px);
}

.hero__eyebrow {
  display: inline-flex;
  align-items: center;
  gap: 10px;
  padding: 7px 15px 7px 12px;
  border: 1px solid rgba(255, 255, 255, 0.92);
  border-radius: 999px;
  background: rgba(255, 255, 255, 0.62);
  color: var(--ink-2);
  font-size: 13px;
  font-weight: 600;
  line-height: 1.5;
  box-shadow: 0 12px 28px -22px rgba(15, 42, 102, 0.45);
  backdrop-filter: blur(10px);
}

.hero__eyebrow-dot {
  width: 8px;
  height: 8px;
  border-radius: 50%;
  background: var(--blue);
  box-shadow: 0 0 0 4px rgba(47, 91, 255, 0.14);
}

.hero__title {
  margin-top: 26px;
  font-size: clamp(2.35rem, 6.5vw, 4.9rem);
  font-weight: 800;
  line-height: 1.14;
  letter-spacing: -0.045em;
}

.hero__line {
  display: block;
}

.hero__choice {
  display: inline-block;
  margin-top: 0.12em;
  padding: 0.02em 0.2em 0.1em;
  border-radius: 0.22em 0.22em 0.3em 0.3em;
  background: var(--blue);
  color: #fff;
  white-space: nowrap;
  transform: rotate(-1.4deg);
  transform-origin: 20% 70%;
  box-shadow:
    0 24px 48px -22px rgba(35, 80, 214, 0.72),
    inset 0 1px 0 rgba(255, 255, 255, 0.24);
}

.hero__lead {
  max-width: 31em;
  margin-top: 26px;
  color: var(--ink-2);
  font-size: clamp(1rem, 1.18vw, 1.1rem);
  line-height: 1.95;
}

.hero__actions {
  display: flex;
  flex-wrap: wrap;
  gap: 12px;
  margin-top: 32px;
}

.hero__facts {
  display: flex;
  flex-wrap: wrap;
  gap: 8px 20px;
  margin-top: 30px;
  color: var(--muted);
  font-size: 12.5px;
  font-weight: 500;
}

.hero__facts li {
  display: inline-flex;
  align-items: center;
  gap: 6px;
}

.hero__facts svg {
  color: var(--blue);
}

.hero__visual {
  position: relative;
  display: flex;
  align-items: center;
  justify-content: center;
  min-height: 704px;
}

.stage {
  position: absolute;
  left: 50%;
  top: 50%;
  width: min(100%, 560px);
  aspect-ratio: 1;
  pointer-events: none;
  transform: translate(-50%, -53%);
}

.stage__orbit {
  position: absolute;
  inset: 0;
  z-index: 0;
  width: 100%;
  height: 100%;
  overflow: visible;
  animation: orbit-spin 90s linear infinite;
}

.orbit {
  fill: none;
  stroke: rgba(47, 91, 255, 0.16);
  stroke-width: 1;
}

.orbit--inner {
  stroke: rgba(47, 91, 255, 0.28);
  stroke-dasharray: 3 10;
}

.orbit--arc {
  stroke: rgba(255, 255, 255, 0.9);
  stroke-width: 2.5;
  stroke-linecap: round;
  stroke-dasharray: 170 1300;
}

.satellite {
  stroke: #fff;
  stroke-width: 2;
}

.satellite--blue { fill: var(--blue); }
.satellite--mint { fill: var(--mint); }
.satellite--amber { fill: var(--amber); }

.stage__glass {
  position: absolute;
  left: 50%;
  top: 50%;
  width: 62%;
  aspect-ratio: 0.82;
  border: 1.5px solid rgba(255, 255, 255, 0.92);
  border-radius: 54px;
  background: linear-gradient(150deg, rgba(255, 255, 255, 0.66), rgba(255, 255, 255, 0.14));
  box-shadow:
    0 40px 80px -36px rgba(28, 68, 176, 0.4),
    inset 0 1px 0 rgba(255, 255, 255, 0.9);
  backdrop-filter: blur(10px);
}

.stage__glass--back {
  z-index: 1;
  opacity: 0.76;
  transform: translate(-63%, -57%) rotate(-11deg);
}

.stage__glass--front {
  z-index: 2;
  transform: translate(-37%, -47%) rotate(8deg);
}

.packet {
  position: absolute;
  z-index: 4;
  display: flex;
  align-items: center;
  gap: 10px;
  padding: 10px 14px 10px 10px;
  border: 1px solid rgba(255, 255, 255, 0.95);
  border-radius: 18px;
  background: rgba(255, 255, 255, 0.82);
  box-shadow: 0 22px 44px -24px rgba(23, 58, 160, 0.45);
  backdrop-filter: blur(14px);
  pointer-events: none;
  animation: float 7s ease-in-out infinite;
}

.packet--route {
  top: 13%;
  left: calc(50% - 326px);
}

.packet--speed {
  right: calc(50% - 326px);
  bottom: 18%;
  animation-delay: -3.2s;
}

.packet__icon {
  display: grid;
  place-items: center;
  flex-shrink: 0;
  width: 34px;
  height: 34px;
  border-radius: 11px;
  background: #e8efff;
  color: var(--blue);
}

.packet--speed .packet__icon {
  background: #e2f8f3;
  color: #0aa38b;
}

.packet__copy b {
  display: block;
  color: var(--ink);
  font-size: 12px;
  font-weight: 800;
  line-height: 1.35;
  white-space: nowrap;
}

.packet__copy span {
  display: block;
  color: var(--muted);
  font-size: 10.5px;
  line-height: 1.45;
  white-space: nowrap;
}

@keyframes orbit-spin {
  to { transform: rotate(360deg); }
}

@keyframes float {
  0%,
  100% { transform: translateY(0); }
  50% { transform: translateY(-9px); }
}

@media (max-width: 1020px) {
  .hero__inner {
    grid-template-columns: 1fr;
    gap: 28px;
  }

  .hero__text {
    max-width: 760px;
  }

  .hero__lead {
    max-width: 36em;
  }

  .hero__visual {
    margin-top: 6px;
  }
}

@media (max-width: 720px) {
  .hero {
    padding-top: 112px;
    padding-bottom: 58px;
  }

  .hero__title {
    margin-top: 22px;
  }

  .hero__lead {
    margin-top: 22px;
  }

  .hero__actions {
    margin-top: 28px;
  }

  .hero__facts {
    margin-top: 24px;
    gap: 8px 16px;
  }

  .hero__visual {
    min-height: 660px;
  }
}

@media (max-width: 640px) {
  .packet {
    display: none;
  }

  .hero__visual {
    min-height: 0;
    padding-top: 10px;
  }

  .stage {
    width: min(100%, 380px);
    transform: translate(-50%, -56%);
  }

  .stage__glass {
    border-radius: 40px;
  }
}

@media (max-width: 460px) {
  .hero__eyebrow {
    font-size: 12px;
    padding: 6px 12px 6px 10px;
  }

  .hero__actions {
    gap: 10px;
  }

  .hero__actions .btn {
    flex: 1 1 auto;
    padding: 0 16px;
    font-size: 14px;
  }
}
</style>
