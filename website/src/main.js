import { createApp } from 'vue';
import './styles/site.css';
import HomePage from './pages/HomePage.vue';

const pages = {
  home: HomePage,
};

const pageName = document.documentElement.dataset.page || 'home';
const Page = pages[pageName];

if (!Page) {
  throw new Error(`未知官网页面：${pageName}`);
}

createApp(Page).mount('#app');
