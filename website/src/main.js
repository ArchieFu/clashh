import { createApp } from 'vue';
import '@fontsource-variable/noto-sans-sc';
import '@fontsource-variable/manrope';
import './styles/site.css';
import HomePage from './pages/HomePage.vue';

const reduceMotion = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
const revealObserver =
  'IntersectionObserver' in window
    ? new IntersectionObserver(
        (entries, observer) => {
          entries.forEach((entry) => {
            if (!entry.isIntersecting) return;
            entry.target.classList.add('is-revealed');
            observer.unobserve(entry.target);
          });
        },
        { threshold: 0.12, rootMargin: '0px 0px -6% 0px' },
      )
    : null;

const app = createApp(HomePage);

app.directive('reveal', {
  mounted(el, binding) {
    el.classList.add('reveal');
    if (binding.value) el.style.setProperty('--reveal-delay', `${binding.value}ms`);
    if (!revealObserver || reduceMotion) {
      el.classList.add('is-revealed');
      return;
    }
    revealObserver.observe(el);
  },
  unmounted(el) {
    revealObserver?.unobserve(el);
  },
});

app.mount('#app');
