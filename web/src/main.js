import { createApp } from 'vue';
import App from './App.vue';
import { isNui } from './utils/FiveM.js';
import './style.css';

createApp(App).mount('#app');

if (!isNui()) {
  document.body.style.background = '#1a1d22';
  queueMicrotask(() => {
    window.postMessage({ action: 'visible', data: true }, '*');
  });
}
