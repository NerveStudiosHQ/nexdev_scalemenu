<script setup>
import { ref, computed, onMounted, onBeforeUnmount, watch } from 'vue';
import { callNui, onNui } from '../utils/FiveM.js';

const BASE_INCHES = 72;
const BASE_CM = 183;
const BASE_LBS = 180;
const BASE_KG = 82;

function formatHeight(totalInches) {
  const safe = Math.max(0, totalInches);
  const ft = Math.floor(safe / 12);
  const inch = Math.round(safe - ft * 12);
  if (inch === 12) return `${ft + 1}'0"`;
  return `${ft}'${inch}"`;
}

// Returns a locale key suffix; displayed via t('build_' + key).
function bodyDescriptor(b) {
  if (b < 0.80) return 'skinny';
  if (b < 0.93) return 'lean';
  if (b < 1.07) return 'average';
  if (b < 1.16) return 'solid';
  if (b < 1.24) return 'stocky';
  return 'heavy';
}

const BUILD_FALLBACK = {
  skinny: 'Skinny',
  lean: 'Lean',
  average: 'Average',
  solid: 'Solid',
  stocky: 'Stocky',
  heavy: 'Heavy',
};

function clamp(v, lo, hi) {
  return Math.max(lo, Math.min(hi, v));
}

// Presets are height-only; clicking a preset never touches the body slider.
const DEFAULT_PRESETS = [
  { name: 'Child',    height: 0.65 },
  { name: 'Petite',   height: 0.88 },
  { name: 'Default',  height: 1.00 },
  { name: 'Tall',     height: 1.12 },
  { name: 'Towering', height: 1.25 },
  { name: 'Giant',    height: 1.40 },
];

const DEFAULT_BRAND_RGB = '255, 255, 255';
function hexToRgb(hex) {
  if (typeof hex !== 'string') return DEFAULT_BRAND_RGB;
  const h = hex.replace('#', '').trim();
  if (!/^[0-9a-fA-F]{3}([0-9a-fA-F]{3})?$/.test(h)) return DEFAULT_BRAND_RGB;
  const full = h.length === 3 ? h.split('').map((c) => c + c).join('') : h;
  const r = parseInt(full.slice(0, 2), 16);
  const g = parseInt(full.slice(2, 4), 16);
  const b = parseInt(full.slice(4, 6), 16);
  return `${r}, ${g}, ${b}`;
}

const visible = ref(false);
const loading = ref(false);
const panelVisible = ref(false);

const currentHeight = ref(1.0);
const minHeight = ref(0.25);
const maxHeight = ref(2.0);

const currentBody = ref(1.0);
const minBody = ref(0.75);
const maxBody = ref(1.3);

const dragging = ref(false);

// Config ui.title / ui.subtitle are optional overrides; when unset the
// locale strings drive these (keys: title / subtitle).
const configTitle = ref(null);
const configSubtitle = ref(null);
const brandColor = ref('#ffffff');
const panelBg = ref('#0B0E13');
const surfaceBg = ref('#10141B');
const presets = ref(DEFAULT_PRESETS);

const locale = ref({});

// Locale lookup with English fallback so a missing/partial locale file
// never renders raw keys or blanks.
function t(key, fallback) {
  const v = locale.value ? locale.value[key] : undefined;
  return typeof v === 'string' && v !== '' ? v : fallback;
}

// Preset names resolve through the locale first (key: preset_<name>),
// so the default presets translate while custom names display as written.
function presetLabel(p) {
  return t(`preset_${String(p.name).toLowerCase().replace(/\s+/g, '_')}`, p.name);
}

const title = computed(() => configTitle.value || t('title', 'Character Scale'));
const subtitle = computed(() => configSubtitle.value || t('subtitle', "Adjust your character's height and build"));

const heightLabel = computed(() => formatHeight(currentHeight.value * BASE_INCHES));
const currentCm = computed(() => Math.round(currentHeight.value * BASE_CM));
const heightScaleFactor = computed(() => `${currentHeight.value.toFixed(2)}×`);

const bodyKey = computed(() => bodyDescriptor(currentBody.value));
const bodyLabel = computed(() => t(`build_${bodyKey.value}`, BUILD_FALLBACK[bodyKey.value]));
const bodyScaleFactor = computed(() => `${currentBody.value.toFixed(2)}×`);
const weightLbs = computed(() => Math.round(BASE_LBS * currentHeight.value ** 3 * currentBody.value ** 2));
const weightKg = computed(() => Math.round(BASE_KG * currentHeight.value ** 3 * currentBody.value ** 2));

function progress(value, min, max) {
  const span = max - min;
  if (span <= 0) return 0;
  return Math.max(0, Math.min(100, ((value - min) / span) * 100));
}
const heightProgress = computed(() => progress(currentHeight.value, minHeight.value, maxHeight.value));
const heightAvgProgress = computed(() => progress(1.0, minHeight.value, maxHeight.value));
const bodyProgress = computed(() => progress(currentBody.value, minBody.value, maxBody.value));
const bodyAvgProgress = computed(() => progress(1.0, minBody.value, maxBody.value));

const panelStyle = computed(() => ({
  '--brand': brandColor.value,
  '--brand-rgb': hexToRgb(brandColor.value),
  '--panel-bg': panelBg.value,
  '--surface-bg': surfaceBg.value,
}));

function pushUpdate() {
  callNui('slider_updated', { height: currentHeight.value, body: currentBody.value });
}

function onHeightSlide(e) {
  currentHeight.value = parseFloat(e.target.value);
  pushUpdate();
}
function onBodySlide(e) {
  currentBody.value = parseFloat(e.target.value);
  pushUpdate();
}
function reset() {
  currentHeight.value = 1.0;
  currentBody.value = 1.0;
  pushUpdate();
}
function applyPreset(preset) {
  // Height only — body slider stays at whatever the user set it to.
  currentHeight.value = clamp(preset.height, minHeight.value, maxHeight.value);
  pushUpdate();
}
function confirm() {
  callNui('save_scale', { height: currentHeight.value, body: currentBody.value });
}
function close() {
  callNui('close_menu');
}

const activePresetName = computed(() => {
  // Match on height only — body is independent of presets now.
  const found = presets.value.find(
    (p) => Math.abs(p.height - currentHeight.value) < 0.015
  );
  return found ? found.name : null;
});

// Drag-to-rotate
const DRAG_SENSITIVITY = 0.4;
let dragHeading = 0;
let lastDragX = 0;

function onDragMove(e) {
  if (!dragging.value) return;
  const deltaX = e.clientX - lastDragX;
  lastDragX = e.clientX;
  dragHeading = (((dragHeading + deltaX * DRAG_SENSITIVITY) % 360) + 360) % 360;
  callNui('rotate_ped', { heading: dragHeading });
}
function onDragEnd() {
  if (!dragging.value) return;
  dragging.value = false;
  document.removeEventListener('mousemove', onDragMove);
  document.removeEventListener('mouseup', onDragEnd);
}
function onDragStart(e) {
  if (e.button !== 0) return;
  dragging.value = true;
  lastDragX = e.clientX;
  document.addEventListener('mousemove', onDragMove);
  document.addEventListener('mouseup', onDragEnd);
  e.preventDefault();
}

function handleMessage(msg) {
  if (msg.action === 'visible') {
    visible.value = !!msg.data;
    return;
  }
  if (msg.action !== 'config_data' || !msg.data) return;

  // Locale rides along with config_data so translated strings are in place
  // before the panel becomes visible (no flash of English).
  const loc = msg.data.locale;
  if (loc && typeof loc === 'object' && !Array.isArray(loc)) {
    locale.value = loc;
  }

  const s = msg.data.scaling;
  if (s) {
    if (s.height) {
      if (typeof s.height.min === 'number') minHeight.value = s.height.min;
      if (typeof s.height.max === 'number') maxHeight.value = s.height.max;
    }
    if (s.body) {
      if (typeof s.body.min === 'number') minBody.value = s.body.min;
      if (typeof s.body.max === 'number') maxBody.value = s.body.max;
    }
  }
  const c = msg.data.current;
  if (c) {
    if (typeof c.height === 'number') currentHeight.value = c.height;
    if (typeof c.body === 'number') currentBody.value = c.body;
  }
  if (typeof msg.data.heading === 'number') {
    dragHeading = ((msg.data.heading % 360) + 360) % 360;
  }
  const ui = msg.data.ui;
  if (ui) {
    if (typeof ui.title === 'string' && ui.title !== '') configTitle.value = ui.title;
    if (typeof ui.subtitle === 'string' && ui.subtitle !== '') configSubtitle.value = ui.subtitle;
    if (typeof ui.brand === 'string') brandColor.value = ui.brand;
    if (typeof ui.panelBg === 'string') panelBg.value = ui.panelBg;
    if (typeof ui.surfaceBg === 'string') surfaceBg.value = ui.surfaceBg;
    if (Array.isArray(ui.presets) && ui.presets.length) {
      presets.value = ui.presets.map((p) => ({
        name: String(p.name),
        height: Number(p.height) || 1,
      }));
    }
  }
}

function handleKeydown(e) {
  if (!visible.value) return;
  if (e.key === 'Escape') callNui('close_menu');
}

let removeNui = null;
let loadingTimer = null;

watch(visible, (v) => {
  if (loadingTimer) {
    clearTimeout(loadingTimer);
    loadingTimer = null;
  }
  if (v) {
    // Re-fetch on every open: the mount-time fetch can race the Lua side
    // registering its NUI callbacks (page loads at resource start), and this
    // also refreshes current scale/heading/locale for the new session.
    callNui('get_config');
    loading.value = true;
    panelVisible.value = false;
    loadingTimer = setTimeout(() => {
      loading.value = false;
      panelVisible.value = true;
    }, 500);
  } else {
    loading.value = false;
    panelVisible.value = false;
  }
});

onMounted(() => {
  removeNui = onNui(handleMessage);
  window.addEventListener('keydown', handleKeydown);
  callNui('get_config');
  callNui('getLocale', {}, (data) => {
    // An empty Lua table json-encodes as [] — only accept a real object.
    if (data && typeof data === 'object' && !Array.isArray(data) && Object.keys(data).length) {
      locale.value = data;
    }
  });
});

onBeforeUnmount(() => {
  if (removeNui) removeNui();
  window.removeEventListener('keydown', handleKeydown);
  if (loadingTimer) clearTimeout(loadingTimer);
  document.removeEventListener('mousemove', onDragMove);
  document.removeEventListener('mouseup', onDragEnd);
});
</script>

<template>
  <!-- Loading -->
  <Transition name="loader">
    <div v-if="loading" class="fixed inset-0 flex items-center justify-center pointer-events-none font-sans loader-screen" :style="panelStyle">
      <div class="loading-spinner"></div>
    </div>
  </Transition>

  <!-- Vignette -->
  <Transition name="vignette-menu">
    <div v-if="panelVisible" class="vignette vignette-menu-bg" :style="panelStyle"></div>
  </Transition>

  <!-- Drag-to-rotate overlay -->
  <div
    v-if="panelVisible"
    class="fixed inset-0 rotate-overlay"
    :class="{ 'is-dragging': dragging }"
    @mousedown="onDragStart"
  ></div>

  <!-- TOP CENTER — title chip -->
  <Transition name="top-bar">
    <div v-if="panelVisible" class="fixed top-12 left-1/2 -translate-x-1/2 pointer-events-none font-sans z-10" :style="panelStyle">
      <div class="pointer-events-auto top-shell px-8 py-3.5 text-center">
        <h2 class="text-[18px] font-semibold tracking-tight" :style="{ color: 'var(--brand)' }">{{ title }}</h2>
        <p class="text-[14px] font-medium text-zinc-300 mt-1">{{ subtitle }}</p>
      </div>
    </div>
  </Transition>

  <!-- TOP RIGHT — close X (independent floating chip) -->
  <Transition name="top-bar">
    <button
      v-if="panelVisible"
      type="button"
      @click="close"
      class="fixed top-12 right-12 pointer-events-auto top-shell w-12 h-12 flex items-center justify-center text-zinc-300 hover:text-white text-[22px] leading-none transition hover:bg-white/[0.06] active:scale-[0.94] font-sans z-10"
      :style="panelStyle"
      :aria-label="t('close', 'Close')"
    >×</button>
  </Transition>

  <!-- LEFT — compact stats card, vertically centered -->
  <Transition name="left">
    <div v-if="panelVisible" class="fixed left-12 top-1/2 -translate-y-1/2 w-[300px] pointer-events-none font-sans z-10" :style="panelStyle">
      <div class="pointer-events-auto side-shell p-7">
        <div class="text-[14px] font-semibold text-zinc-300">{{ t('height', 'Height') }}</div>
        <div class="tnum mt-2.5 text-[46px] leading-none font-extrabold tracking-[-0.02em]" :style="{ color: 'var(--brand)' }">{{ heightLabel }}</div>
        <div class="tnum mt-2 text-[15px] font-semibold" :style="{ color: 'var(--brand)' }">{{ currentCm }} {{ t('unit_cm', 'cm') }}</div>

        <div class="my-6 h-px bg-white/[0.06]"></div>

        <div class="text-[14px] font-semibold text-zinc-300">{{ t('build', 'Build') }}</div>
        <div class="mt-2.5 text-[30px] leading-none font-extrabold tracking-[-0.015em]" :style="{ color: 'var(--brand)' }">{{ bodyLabel }}</div>
        <div class="tnum mt-2 text-[15px] font-semibold" :style="{ color: 'var(--brand)' }">{{ weightLbs }} {{ t('unit_lbs', 'lbs') }} <span class="text-zinc-500">·</span> {{ weightKg }} {{ t('unit_kg', 'kg') }}</div>

        <div class="my-6 h-px bg-white/[0.06]"></div>

        <div class="text-[14px] font-semibold text-zinc-300">{{ t('scale', 'Scale') }}</div>
        <div class="mt-2.5 flex items-center justify-between">
          <span class="text-[14px] font-medium text-zinc-200">{{ t('height', 'Height') }}</span>
          <span class="tnum text-[15px] font-bold" :style="{ color: 'var(--brand)' }">{{ heightScaleFactor }}</span>
        </div>
        <div class="mt-2 flex items-center justify-between">
          <span class="text-[14px] font-medium text-zinc-200">{{ t('body', 'Body') }}</span>
          <span class="tnum text-[15px] font-bold" :style="{ color: 'var(--brand)' }">{{ bodyScaleFactor }}</span>
        </div>
      </div>
    </div>
  </Transition>

  <!-- RIGHT — compact controls card, vertically centered -->
  <Transition name="right">
    <div v-if="panelVisible" class="fixed right-12 top-1/2 -translate-y-1/2 w-[380px] pointer-events-none font-sans z-10" :style="panelStyle">
      <div class="pointer-events-auto side-shell p-7">

        <!-- Height slider -->
        <div>
          <div class="flex items-baseline justify-between">
            <span class="text-[14px] font-semibold text-zinc-200">{{ t('height', 'Height') }}</span>
            <span class="tnum text-[14px] font-semibold" :style="{ color: 'var(--brand)' }">{{ heightLabel }}</span>
          </div>
          <div class="relative mt-3.5 h-6">
            <div class="absolute left-0 right-0 top-1/2 -translate-y-1/2 h-[3px] rounded-full bg-white/10"></div>
            <div class="absolute left-0 top-1/2 -translate-y-1/2 h-[3px] rounded-full"
              :style="{ width: heightProgress + '%', backgroundColor: 'var(--brand)' }"></div>
            <div class="pointer-events-none absolute top-1/2 -translate-x-1/2 -translate-y-1/2 h-3 w-[2px] rounded-full bg-white/25"
              :style="{ left: heightAvgProgress + '%' }"></div>
            <input type="range" class="scale-input absolute inset-0 w-full h-6 cursor-pointer"
              :min="minHeight" :max="maxHeight" step="0.01" :value="currentHeight" @input="onHeightSlide" />
          </div>
        </div>

        <!-- Body slider -->
        <div class="mt-5">
          <div class="flex items-baseline justify-between">
            <span class="text-[14px] font-semibold text-zinc-200">{{ t('build', 'Build') }}</span>
            <span class="text-[14px] font-semibold" :style="{ color: 'var(--brand)' }">{{ bodyLabel }}</span>
          </div>
          <div class="relative mt-3.5 h-6">
            <div class="absolute left-0 right-0 top-1/2 -translate-y-1/2 h-[3px] rounded-full bg-white/10"></div>
            <div class="absolute left-0 top-1/2 -translate-y-1/2 h-[3px] rounded-full"
              :style="{ width: bodyProgress + '%', backgroundColor: 'var(--brand)' }"></div>
            <div class="pointer-events-none absolute top-1/2 -translate-x-1/2 -translate-y-1/2 h-3 w-[2px] rounded-full bg-white/25"
              :style="{ left: bodyAvgProgress + '%' }"></div>
            <input type="range" class="scale-input absolute inset-0 w-full h-6 cursor-pointer"
              :min="minBody" :max="maxBody" step="0.01" :value="currentBody" @input="onBodySlide" />
          </div>
        </div>

        <div class="my-6 h-px bg-white/[0.06]"></div>

        <!-- Presets — 2 columns -->
        <div class="text-[14px] font-semibold text-zinc-300">{{ t('presets', 'Presets') }}</div>
        <div class="mt-3.5 grid grid-cols-2 gap-2.5">
          <button
            v-for="p in presets"
            :key="p.name"
            type="button"
            @click="applyPreset(p)"
            :class="[
              'rounded-full py-2.5 text-[13px] font-semibold tracking-tight transition active:scale-[0.96]',
              activePresetName === p.name ? 'preset-active' : 'preset-idle'
            ]"
          >
            {{ presetLabel(p) }}
          </button>
        </div>

        <div class="my-6 h-px bg-white/[0.06]"></div>

        <!-- Actions -->
        <div class="grid grid-cols-2 gap-2.5">
          <button type="button" @click="reset"
            class="rounded-full py-3 text-[14px] font-semibold text-zinc-200 border border-white/15 bg-white/[0.02] transition hover:bg-white/[0.07] hover:border-white/25 active:scale-[0.985]">
            {{ t('reset', 'Reset') }}
          </button>
          <button type="button" @click="confirm"
            class="rounded-full py-3 text-[14px] font-bold tracking-tight text-black transition active:scale-[0.985] confirm-button"
            :style="{ backgroundColor: 'var(--brand)' }">
            {{ t('confirm', 'Confirm') }}
          </button>
        </div>
      </div>
    </div>
  </Transition>
</template>

<style scoped>
/* Top bar shell (title chip + close button) */
.top-shell {
  background: var(--panel-bg);
  border-radius: 14px;
  box-shadow:
    0 12px 30px -10px rgba(0,0,0,0.55),
    0 0 0 1px rgba(255,255,255,0.05) inset;
}

/* Side panels (left stats + right controls) */
.side-shell {
  background: var(--panel-bg);
  border-radius: 18px;
  box-shadow:
    0 24px 60px -14px rgba(0,0,0,0.65),
    0 0 0 1px rgba(255,255,255,0.04) inset,
    0 1px 0 rgba(255,255,255,0.05) inset;
}

/* Presets */
.preset-idle {
  background-color: rgba(255,255,255,0.02);
  color: rgb(212, 212, 216);
  box-shadow: inset 0 0 0 1px rgba(255,255,255,0.08);
}
.preset-idle:hover {
  background-color: rgba(255,255,255,0.06);
  color: white;
}
.preset-active {
  background-color: rgba(var(--brand-rgb), 0.18);
  color: var(--brand);
  box-shadow: inset 0 0 0 1px rgba(var(--brand-rgb), 0.45);
}
.confirm-button {
  box-shadow: 0 6px 20px -6px rgba(var(--brand-rgb), 0.55);
}
.confirm-button:hover {
  filter: brightness(1.08);
}

/* Slider */
.scale-input { -webkit-appearance: none; appearance: none; background: transparent; }
.scale-input::-webkit-slider-runnable-track { height: 3px; background: transparent; }
.scale-input::-webkit-slider-thumb {
  -webkit-appearance: none; appearance: none;
  width: 20px; height: 20px; border-radius: 9999px;
  background: #ffffff; border: 0; cursor: pointer;
  box-shadow: 0 4px 14px rgba(0,0,0,0.55), 0 0 0 4px rgba(255,255,255,0.04);
  margin-top: -8.5px;
  transition: transform 0.12s ease;
}
.scale-input:hover::-webkit-slider-thumb { transform: scale(1.08); }
.scale-input:active::-webkit-slider-thumb { transform: scale(1.14); }
.scale-input::-moz-range-track { height: 3px; background: transparent; border: 0; }
.scale-input::-moz-range-thumb {
  width: 20px; height: 20px; border-radius: 9999px;
  background: #ffffff; border: 0; cursor: pointer;
  box-shadow: 0 4px 14px rgba(0,0,0,0.55), 0 0 0 4px rgba(255,255,255,0.04);
  transition: transform 0.12s ease;
}
.scale-input:hover::-moz-range-thumb { transform: scale(1.08); }
.scale-input:active::-moz-range-thumb { transform: scale(1.14); }
.scale-input:focus { outline: none; }

/* Vignettes / loader / drag overlay (unchanged from before) */
.vignette { position: fixed; inset: 0; pointer-events: none; z-index: 10; }
.vignette-menu-bg {
  background: radial-gradient(ellipse 85% 70% at center, rgba(0,0,0,0) 35%, rgba(0,0,0,0.78) 100%);
  z-index: 5;
}

.loader-screen { background: rgba(0,0,0,0.55); z-index: 30; }
.loading-spinner {
  width: 72px; height: 72px; border-radius: 50%;
  border: 4px solid rgba(255,255,255,0.10);
  border-top-color: var(--brand);
  animation: spinner-rotate 0.85s linear infinite;
  box-shadow: 0 6px 24px -6px rgba(var(--brand-rgb), 0.55);
}
@keyframes spinner-rotate { to { transform: rotate(360deg); } }

.rotate-overlay {
  z-index: 6;
  pointer-events: auto;
  background: transparent;
}
.rotate-overlay.is-dragging { cursor: grabbing; }

/* Transitions — top slides down, left/right slide in from their edges */
.top-bar-enter-active {
  transition: opacity 0.3s cubic-bezier(0.16,1,0.3,1), transform 0.3s cubic-bezier(0.16,1,0.3,1);
}
.top-bar-leave-active {
  transition: opacity 0.18s cubic-bezier(0.4,0,0.2,1), transform 0.18s cubic-bezier(0.4,0,0.2,1);
}
.top-bar-enter-from { opacity: 0; transform: translateY(-18px); }
.top-bar-leave-to   { opacity: 0; transform: translateY(-12px); }

.left-enter-active {
  transition: opacity 0.32s cubic-bezier(0.16,1,0.3,1), transform 0.32s cubic-bezier(0.16,1,0.3,1);
}
.left-leave-active {
  transition: opacity 0.2s cubic-bezier(0.4,0,0.2,1), transform 0.2s cubic-bezier(0.4,0,0.2,1);
}
.left-enter-from { opacity: 0; transform: translateX(-28px); }
.left-leave-to   { opacity: 0; transform: translateX(-18px); }

.right-enter-active {
  transition: opacity 0.32s cubic-bezier(0.16,1,0.3,1), transform 0.32s cubic-bezier(0.16,1,0.3,1);
}
.right-leave-active {
  transition: opacity 0.2s cubic-bezier(0.4,0,0.2,1), transform 0.2s cubic-bezier(0.4,0,0.2,1);
}
.right-enter-from { opacity: 0; transform: translateX(28px); }
.right-leave-to   { opacity: 0; transform: translateX(18px); }

.vignette-menu-enter-active { transition: opacity 0.3s ease-out; }
.vignette-menu-leave-active { transition: opacity 0.22s ease-in; }
.vignette-menu-enter-from, .vignette-menu-leave-to { opacity: 0; }

.loader-enter-active { transition: opacity 0.15s ease-out; }
.loader-leave-active { transition: opacity 0.2s ease-in; }
.loader-enter-from, .loader-leave-to { opacity: 0; }
</style>
