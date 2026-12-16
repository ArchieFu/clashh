<script setup>
import AppIcon from './AppIcon.vue';
import { DOCS, REPO_URL } from '../data/content.js';

const boundaries = [
  {
    label: '发布方式',
    title: '只发布源码，没有现成安装包',
    text: '仓库不提供现成的 HAP 或签名材料，也没有上架应用商店；需要按 GitHub 上的指南在自己的电脑上安装。main 源码版本为 v0.2.0（versionCode 1000009）。',
  },
  {
    label: '服务边界',
    title: '自备配置，不带订阅',
    text: 'ClashH 是客户端，不提供代理服务、订阅、账号或跨设备流量账单。配置、订阅和节点都需要自己准备。',
  },
  {
    label: '设备要求',
    title: 'HarmonyOS 6.1 及以上的 ARM64 真机',
    text: '兼容 API 23 及以上，targetSdk 为 26.0.0。VPN / TUN 需要真机调试签名和系统授权，模拟器无法验证 VPN 行为。',
  },
  {
    label: '验证范围',
    title: '有验收，但不是全能承诺',
    text: '维护者已确认真机基线通过验收，但不代表所有机型、节点协议或网络。IPv6 不在当前范围；桌面卡片、API 26 材质 / 沉浸光感与后台长时任务属于条件能力，实际表现以你的设备和系统为准。',
  },
  {
    label: '开源许可',
    title: 'GPL-3.0-only，来源与修改可查',
    text: '内核基于 mihomo Alpha，部分接口与资源参考 ClashBox 等上游项目。许可证、修改说明与第三方组件都列在仓库的 LICENSE 与 NOTICE。',
  },
];
</script>

<template>
  <section id="boundaries" class="section boundaries" aria-labelledby="boundaries-title">
    <div class="container">
      <div class="boundaries__grid">
        <div class="boundaries__intro" v-reveal>
          <p class="kicker">边界与发布方式</p>
          <h2 id="boundaries-title" class="section-title">开始之前，先说清楚。</h2>
          <p class="section-lead">
            ClashH 开源、免费，也只发布源码：没有现成安装包，内核和安装包都需要按 GitHub 上的说明在自己的电脑上准备。也不附带订阅或代理服务。
          </p>

          <aside class="source-card">
            <span class="source-card__tag">
              <AppIcon name="lock" :size="13" />
              只发源码 · 开源发布
            </span>
            <h3>没有安装包，因为从源码开始。</h3>
            <p>仓库里是完整源码、安装指南和构建脚本，不是来源不明的二进制。懂技术的朋友可以照着文档自己动手，每一步都看得见。</p>
            <div class="source-card__actions">
              <a class="btn btn--light" :href="DOCS.build" target="_blank" rel="noopener noreferrer">
                构建指南
              </a>
              <a class="source-card__link" :href="REPO_URL" target="_blank" rel="noopener noreferrer">
                GitHub 仓库
                <AppIcon name="arrow-up-right" :size="14" />
              </a>
            </div>
            <div class="source-card__cat" aria-hidden="true">
              <img src="/brand/box-cat.png" alt="" width="168" height="168" />
            </div>
          </aside>
        </div>

        <ul class="boundaries__list">
          <li
            v-for="(item, index) in boundaries"
            :key="item.label"
            class="boundary"
            v-reveal="index * 50"
          >
            <div class="boundary__side">
              <span class="boundary__label">{{ item.label }}</span>
              <span class="boundary__index latin">0{{ index + 1 }}</span>
            </div>
            <div class="boundary__body">
              <h3>{{ item.title }}</h3>
              <p>{{ item.text }}</p>
            </div>
          </li>
        </ul>
      </div>

      <div class="boundaries__foot" v-reveal>
        <p>这些不是客套的免责声明，而是开始之前真正需要知道的事。</p>
        <a class="text-link" :href="DOCS.verification" target="_blank" rel="noopener noreferrer">
          查看验收范围与已知边界
          <AppIcon name="arrow-up-right" :size="15" />
        </a>
      </div>
    </div>
  </section>
</template>

<style scoped>
.boundaries {
  background: linear-gradient(180deg, #f7faff 0%, #eef4fc 100%);
}

.boundaries__grid {
  display: grid;
  grid-template-columns: minmax(0, 0.94fr) minmax(0, 1.06fr);
  gap: clamp(36px, 6vw, 84px);
  align-items: start;
}

.source-card {
  position: relative;
  margin-top: 38px;
  padding: 28px 28px 30px;
  overflow: hidden;
  border-radius: 32px;
  background:
    radial-gradient(56% 62% at 88% 16%, rgba(155, 196, 255, 0.5), transparent 70%),
    linear-gradient(145deg, #2f5bff 0%, #1c44d6 56%, #1635ad 100%);
  color: #fff;
  box-shadow:
    0 36px 70px -34px rgba(28, 68, 214, 0.65),
    inset 0 1px 0 rgba(255, 255, 255, 0.25);
}

.source-card__tag {
  position: relative;
  z-index: 1;
  display: inline-flex;
  align-items: center;
  gap: 6px;
  padding: 5px 11px;
  border: 1px solid rgba(255, 255, 255, 0.26);
  border-radius: 999px;
  background: rgba(255, 255, 255, 0.14);
  font-size: 12px;
  font-weight: 600;
  line-height: 1.5;
}

.source-card h3 {
  position: relative;
  z-index: 1;
  margin-top: 22px;
  font-size: clamp(1.55rem, 2.6vw, 2.05rem);
  font-weight: 800;
  line-height: 1.3;
  letter-spacing: -0.03em;
}

.source-card p {
  position: relative;
  z-index: 1;
  max-width: 23em;
  margin-top: 10px;
  color: rgba(255, 255, 255, 0.84);
  font-size: 14px;
  line-height: 1.85;
}

.source-card__actions {
  position: relative;
  z-index: 1;
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: 12px 18px;
  margin-top: 24px;
}

.source-card__actions .btn {
  min-height: 44px;
  padding: 0 20px;
  font-size: 14px;
}

.source-card__link {
  display: inline-flex;
  align-items: center;
  gap: 4px;
  padding-bottom: 2px;
  border-bottom: 1px solid rgba(255, 255, 255, 0.42);
  color: #fff;
  font-size: 13.5px;
  font-weight: 700;
  line-height: 1.5;
}

.source-card__link:hover {
  border-color: #fff;
}

.source-card__cat {
  position: absolute;
  right: -18px;
  bottom: -24px;
  width: 156px;
  height: 156px;
  pointer-events: none;
  transform: rotate(-8deg);
  filter: drop-shadow(0 18px 24px rgba(7, 20, 60, 0.35));
}

.source-card__cat img {
  width: 100%;
  height: 100%;
  object-fit: contain;
}

.boundaries__list {
  margin-inline: -16px;
}

.boundary {
  display: grid;
  grid-template-columns: 88px minmax(0, 1fr);
  gap: 18px;
  padding: 24px 16px;
  border-top: 1px solid var(--line);
  border-radius: 18px;
  transition: background-color 0.25s ease;
}

.boundary:last-child {
  border-bottom: 1px solid var(--line);
}

.boundary:hover {
  background: rgba(255, 255, 255, 0.6);
}

.boundary__side {
  display: flex;
  flex-direction: column;
  align-items: flex-start;
  gap: 9px;
  padding-top: 2px;
}

.boundary__label {
  display: inline-flex;
  padding: 3px 10px;
  border: 1px solid rgba(255, 255, 255, 0.95);
  border-radius: 999px;
  background: rgba(255, 255, 255, 0.72);
  color: var(--blue-deep);
  font-size: 11.5px;
  font-weight: 700;
  line-height: 1.5;
  white-space: nowrap;
}

.boundary__index {
  padding-left: 4px;
  color: #9aa7bf;
  font-size: 11px;
  font-weight: 700;
  letter-spacing: 0.04em;
}

.boundary__body h3 {
  font-size: 18px;
  font-weight: 700;
  line-height: 1.5;
  letter-spacing: -0.015em;
}

.boundary__body p {
  margin-top: 7px;
  color: var(--muted);
  font-size: 14px;
  line-height: 1.85;
}

.boundaries__foot {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  justify-content: space-between;
  gap: 12px 24px;
  margin-top: 54px;
  padding-top: 26px;
  border-top: 1px solid var(--line);
}

.boundaries__foot p {
  color: var(--muted);
  font-size: 13px;
}

.text-link {
  display: inline-flex;
  align-items: center;
  gap: 4px;
  color: var(--blue-deep);
  font-size: 13.5px;
  font-weight: 700;
  line-height: 1.5;
}

.text-link:hover {
  text-decoration: underline;
  text-underline-offset: 4px;
}

@media (min-width: 1021px) {
  .boundaries__intro {
    position: sticky;
    top: 108px;
  }
}

@media (max-width: 1020px) {
  .boundaries__grid {
    grid-template-columns: 1fr;
    gap: 44px;
  }

  .source-card {
    max-width: 560px;
    margin-top: 30px;
  }

  .boundaries__list {
    margin-inline: 0;
  }

  .boundary {
    padding-inline: 8px;
  }

  .boundaries__foot {
    margin-top: 38px;
  }
}

@media (max-width: 600px) {
  .source-card {
    padding: 24px 22px 26px;
    border-radius: 26px;
  }

  .source-card p {
    max-width: 17em;
  }

  .source-card__cat {
    right: -22px;
    bottom: -26px;
    width: 138px;
    height: 138px;
  }

  .boundary {
    grid-template-columns: 1fr;
    gap: 10px;
    padding: 20px 6px;
  }

  .boundary__side {
    flex-direction: row;
    align-items: center;
    gap: 10px;
  }

  .boundary__body h3 {
    font-size: 17px;
  }
}
</style>
