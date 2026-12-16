<script setup>
import SiteNav from '../components/SiteNav.vue';
import HeroSection from '../components/HeroSection.vue';
import HighlightsSection from '../components/HighlightsSection.vue';
import FeatureSection from '../components/FeatureSection.vue';
import ArchitectureSection from '../components/ArchitectureSection.vue';
import BoundariesSection from '../components/BoundariesSection.vue';
import QuickstartSection from '../components/QuickstartSection.vue';
import SiteFooter from '../components/SiteFooter.vue';
</script>

<template>
  <a class="skip-link" href="#main">跳到主要内容</a>
  <SiteNav />
  <main id="main">
    <HeroSection />
    <HighlightsSection />
    <FeatureSection />
    <ArchitectureSection />
    <BoundariesSection />
    <QuickstartSection />
  </main>
  <SiteFooter />
</template>

<style scoped>
.skip-link {
  position: fixed;
  top: 10px;
  left: 12px;
  z-index: 200;
  padding: 10px 16px;
  border-radius: 999px;
  background: var(--ink);
  color: #fff;
  font-size: 13px;
  font-weight: 700;
  transform: translateY(-160%);
  transition: transform 0.2s ease;
}

.skip-link:focus {
  transform: none;
}
</style>
