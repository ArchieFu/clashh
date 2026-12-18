<script setup>
import { ref, watch, onMounted, onBeforeUnmount } from 'vue';
import AppIcon from './AppIcon.vue';
import { NAV_LINKS, REPO_URL } from '../data/content.js';

const active = ref('top');
const scrolled = ref(false);
const progress = ref(0);
const menuOpen = ref(false);

let sectionObserver;
let ticking = false;
let previousOverflow = '';

function onScroll() {
  if (ticking) return;
  ticking = true;
  requestAnimationFrame(() => {
    const root = document.documentElement;
    const scrollable = root.scrollHeight - window.innerHeight;
    progress.value = scrollable > 0 ? Math.min(1, window.scrollY / scrollable) : 0;
    scrolled.value = window.scrollY > 24;
    ticking = false;
  });
}

function onKeydown(event) {
  if (event.key === 'Escape') menuOpen.value = false;
}

function closeMenu() {
  menuOpen.value = false;
}

watch(menuOpen, (open) => {
  if (open) {
    previousOverflow = document.body.style.overflow;
    document.body.style.overflow = 'hidden';
  } else {
    document.body.style.overflow = previousOverflow;
  }
});

onMounted(() => {
  window.addEventListener('scroll', onScroll, { passive: true });
  window.addEventListener('keydown', onKeydown);
  onScroll();

  const sections = NAV_LINKS.map((link) => document.getElementById(link.id)).filter(Boolean);
  sectionObserver = new IntersectionObserver(
    (entries) => {
      entries.forEach((entry) => {
        if (entry.isIntersecting) active.value = entry.target.id;
      });
    },
    { rootMargin: '-38% 0px -55% 0px', threshold: 0 },
  );
  sections.forEach((section) => sectionObserver.observe(section));
});

onBeforeUnmount(() => {
  window.removeEventListener('scroll', onScroll);
  window.removeEventListener('keydown', onKeydown);
  sectionObserver?.disconnect();
  document.body.style.overflow = previousOverflow;
});
</script>

<template>
  <header class="site-nav" :class="{ 'is-scrolled': scrolled, 'is-open': menuOpen }">
    <div class="site-nav__progress" :style="{ transform: `scaleX(${progress})` }" aria-hidden="true"></div>
    <div class="container site-nav__inner">
      <a href="#top" class="brand" aria-label="ClashH 首页" @click="closeMenu">
        <span class="brand__mark">
          <img src="/brand/clashh-logo.png" alt="" width="38" height="38" />
        </span>
        <span class="brand__name latin">ClashH</span>
      </a>

      <nav class="site-nav__links" aria-label="主导航">
        <a
          v-for="link in NAV_LINKS"
          :key="link.id"
          :href="`#${link.id}`"
          class="site-nav__link"
          :class="{ 'is-active': active === link.id }"
          :aria-current="active === link.id ? 'location' : undefined"
        >
          {{ link.label }}
        </a>
      </nav>

      <div class="site-nav__actions">
        <a class="nav-github" :href="REPO_URL" target="_blank" rel="noopener noreferrer">
          <AppIcon name="github" :size="17" />
          <span>GitHub</span>
        </a>
        <button
          class="menu-toggle"
          type="button"
          :aria-expanded="menuOpen"
          aria-controls="mobile-menu"
          :aria-label="menuOpen ? '关闭菜单' : '打开菜单'"
          @click="menuOpen = !menuOpen"
        >
          <AppIcon :name="menuOpen ? 'close' : 'menu'" :size="22" />
        </button>
      </div>
    </div>

    <Transition name="menu">
      <div v-if="menuOpen" id="mobile-menu" class="mobile-menu">
        <nav class="mobile-menu__links" aria-label="移动端导航">
          <a
            v-for="(link, index) in NAV_LINKS"
            :key="link.id"
            :href="`#${link.id}`"
            class="mobile-menu__link"
            :class="{ 'is-active': active === link.id }"
            @click="closeMenu"
          >
            <span class="latin mobile-menu__num">0{{ index + 1 }}</span>
            <span>{{ link.label }}</span>
            <AppIcon name="arrow-up-right" :size="20" />
          </a>
        </nav>
        <div class="mobile-menu__foot">
          <a class="btn btn--primary" :href="REPO_URL" target="_blank" rel="noopener noreferrer" @click="closeMenu">
            <AppIcon name="github" :size="18" />
            查看源码
          </a>
          <p>仅发布源码，不提供安装包、订阅或代理服务。</p>
        </div>
      </div>
    </Transition>
  </header>
</template>

<style scoped>
.site-nav {
  position: fixed;
  inset: 0 0 auto;
  z-index: 100;
}

.site-nav::before {
  content: '';
  position: absolute;
  inset: 0;
  background: rgba(241, 245, 252, 0.84);
  border-bottom: 1px solid rgba(15, 40, 92, 0.08);
  backdrop-filter: blur(20px) saturate(1.5);
  -webkit-backdrop-filter: blur(20px) saturate(1.5);
  opacity: 0;
  transition: opacity 0.35s ease;
}

.site-nav.is-scrolled::before,
.site-nav.is-open::before {
  opacity: 1;
}

.site-nav__progress {
  position: absolute;
  inset: 0 0 auto;
  z-index: 5;
  height: 2px;
  background: linear-gradient(90deg, var(--blue), var(--mint));
  transform-origin: 0 50%;
  will-change: transform;
}

.site-nav__inner {
  position: relative;
  z-index: 2;
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 20px;
  height: 80px;
}

.brand {
  display: inline-flex;
  align-items: center;
  gap: 11px;
  flex-shrink: 0;
}

.brand__mark {
  display: grid;
  place-items: center;
  width: 42px;
  height: 42px;
  overflow: hidden;
  border: 1px solid rgba(255, 255, 255, 0.95);
  border-radius: 14px;
  background: #fff;
  box-shadow: 0 10px 24px -12px rgba(24, 58, 150, 0.45);
  transition: transform 0.35s var(--ease-out);
}

.brand:hover .brand__mark {
  transform: rotate(-7deg) scale(1.04);
}

.brand__mark img {
  width: 38px;
  height: 38px;
  object-fit: contain;
}

.brand__name {
  font-size: 21px;
  font-weight: 800;
  letter-spacing: -0.035em;
}

.site-nav__links {
  display: flex;
  align-items: center;
  gap: 2px;
  padding: 5px;
  border: 1px solid rgba(255, 255, 255, 0.85);
  border-radius: 999px;
  background: rgba(255, 255, 255, 0.56);
  box-shadow: 0 12px 30px -22px rgba(15, 42, 102, 0.4);
}

.site-nav__link {
  padding: 8px 17px;
  border-radius: 999px;
  color: var(--ink-2);
  font-size: 14px;
  font-weight: 600;
  line-height: 1.4;
  white-space: nowrap;
  transition:
    background-color 0.25s ease,
    color 0.25s ease;
}

.site-nav__link:hover {
  background: rgba(255, 255, 255, 0.8);
  color: var(--ink);
}

.site-nav__link.is-active {
  background: var(--ink);
  color: #fff;
}

.site-nav__actions {
  display: flex;
  align-items: center;
  gap: 10px;
  flex-shrink: 0;
}

.nav-github {
  display: inline-flex;
  align-items: center;
  gap: 8px;
  padding: 9px 16px;
  border: 1px solid var(--line-strong);
  border-radius: 999px;
  background: rgba(255, 255, 255, 0.72);
  font-size: 14px;
  font-weight: 700;
  transition:
    background-color 0.25s ease,
    color 0.25s ease,
    border-color 0.25s ease;
}

.nav-github:hover {
  border-color: var(--ink);
  background: var(--ink);
  color: #fff;
}

.menu-toggle {
  display: none;
  place-items: center;
  width: 42px;
  height: 42px;
  border: 1px solid var(--line-strong);
  border-radius: 50%;
  background: rgba(255, 255, 255, 0.78);
}

.mobile-menu {
  position: fixed;
  inset: 0;
  z-index: 1;
  display: flex;
  flex-direction: column;
  justify-content: space-between;
  padding: 104px 22px 28px;
  background:
    radial-gradient(70% 46% at 100% 0%, rgba(127, 170, 255, 0.35), transparent 70%),
    var(--mist);
}

.mobile-menu__links {
  display: flex;
  flex-direction: column;
}

.mobile-menu__link {
  display: flex;
  align-items: center;
  gap: 16px;
  padding: 16px 4px;
  border-bottom: 1px solid var(--line);
  font-size: clamp(1.35rem, 6vw, 1.8rem);
  font-weight: 800;
  letter-spacing: -0.02em;
}

.mobile-menu__num {
  width: 28px;
  color: var(--blue);
  font-size: 12px;
  font-weight: 700;
  letter-spacing: 0.04em;
}

.mobile-menu__link span:nth-child(2) {
  flex: 1;
}

.mobile-menu__link svg {
  color: var(--muted);
}

.mobile-menu__link.is-active {
  color: var(--blue);
}

.mobile-menu__foot {
  display: flex;
  flex-direction: column;
  align-items: flex-start;
  gap: 14px;
  padding-top: 24px;
}

.mobile-menu__foot p {
  color: var(--muted);
  font-size: 12.5px;
}

.menu-enter-active,
.menu-leave-active {
  transition:
    opacity 0.28s ease,
    transform 0.32s var(--ease-out);
}

.menu-enter-from,
.menu-leave-to {
  opacity: 0;
  transform: translateY(-10px);
}

@media (max-width: 940px) {
  .site-nav__links,
  .nav-github {
    display: none;
  }

  .menu-toggle {
    display: grid;
  }
}

@media (max-width: 480px) {
  .site-nav__inner {
    height: 72px;
  }

  .brand__mark {
    width: 38px;
    height: 38px;
    border-radius: 12px;
  }

  .brand__mark img {
    width: 34px;
    height: 34px;
  }

  .brand__name {
    font-size: 20px;
  }

  .mobile-menu {
    padding-top: 92px;
  }
}
</style>
