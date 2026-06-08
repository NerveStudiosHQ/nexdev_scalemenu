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

function bodyDescriptor(b) {
  if (b < 0.80) return 'Skinny';
  if (b < 0.93) return 'Lean';
  if (b < 1.07) return 'Average';
  if (b < 1.16) return 'Solid';
  if (b < 1.24) return 'Stocky';
  return 'Heavy';
}

function clamp(v, lo, hi) {
  return Math.max(lo, Math.min(hi, v));
}

const DEFAULT_PRESETS = [
  { name: 'Child',       height: 0.65, body: 0.90 },
  { name: 'Petite',      height: 0.88, body: 0.92 },
  { name: 'Default',     height: 1.00, body: 1.00 },
  { name: 'Athletic',    height: 1.05, body: 1.10 },
  { name: 'Bodybuilder', height: 1.05, body: 1.25 },
  { name: 'Giant',       height: 1.40, body: 1.15 },
];

const DEFAULT_BRAND_RGB = '62, 203, 255';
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

const title = ref('Character Scale');
const subtitle = ref("Adjust your character's height and build");
const brandColor = ref('#3ECBFF');
const panelBg = ref('#0B0E13');
const surfaceBg = ref('#10141B');
const presets = ref(DEFAULT_PRESETS);

const locale = ref({});

const heightLabel = computed(() => formatHeight(currentHeight.value * BASE_INCHES));
const minHeightLabel = computed(() => formatHeight(minHeight.value * BASE_INCHES));
const maxHeightLabel = computed(() => formatHeight(maxHeight.value * BASE_INCHES));
const heightRangeLabel = computed(() => `${minHeightLabel.value} — ${maxHeightLabel.value}`);
const currentCm = computed(() => Math.round(currentHeight.value * BASE_CM));

const bodyLabel = computed(() => bodyDescriptor(currentBody.value));
const minBodyLabel = computed(() => bodyDescriptor(minBody.value));
const maxBodyLabel = computed(() => bodyDescriptor(maxBody.value));
const bodyRangeLabel = computed(() => `${minBodyLabel.value} — ${maxBodyLabel.value}`);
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
// Drag-to-rotate the ped. Pixels of horizontal mouse movement → degrees.
const DRAG_SENSITIVITY = 0.4;
let dragHeading = 0;
let lastDragX = 0;

function onDragMove(e) {
  if (!dragging.value) return;
  const deltaX = e.clientX - lastDragX;
  lastDragX = e.clientX;
  // Drag right → ped's right side rotates into view (CCW from above in
  // GTA = heading INCREASES). Camera-orbit feel: user virtually moves
  // around the ped in the direction they drag.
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
function reset() {
  currentHeight.value = 1.0;
  currentBody.value = 1.0;
  pushUpdate();
}
function applyPreset(preset) {
  currentHeight.value = clamp(preset.height, minHeight.value, maxHeight.value);
  currentBody.value = clamp(preset.body, minBody.value, maxBody.value);
  pushUpdate();
}
function confirm() {
  callNui('save_scale', { height: currentHeight.value, body: currentBody.value });
}

const activePresetName = computed(() => {
  const found = presets.value.find(
    (p) => Math.abs(p.height - currentHeight.value) < 0.015 && Math.abs(p.body - currentBody.value) < 0.015
  );
  return found ? found.name : null;
});

function handleMessage(msg) {
  if (msg.action === 'visible') {
    visible.value = !!msg.data;
    return;
  }
  if (msg.action !== 'config_data' || !msg.data) return;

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
    if (typeof ui.title === 'string') title.value = ui.title;
    if (typeof ui.subtitle === 'string') subtitle.value = ui.subtitle;
    if (typeof ui.brand === 'string') brandColor.value = ui.brand;
    if (typeof ui.panelBg === 'string') panelBg.value = ui.panelBg;
    if (typeof ui.surfaceBg === 'string') surfaceBg.value = ui.surfaceBg;
    if (Array.isArray(ui.presets) && ui.presets.length) {
      presets.value = ui.presets.map((p) => ({
        name: String(p.name),
        height: Number(p.height) || 1,
        body: Number(p.body) || 1,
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
    // Loading circle first, then the panel fades in.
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
  callNui('getLocale', {}, (data) => { if (data) locale.value = data; });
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
  <!-- Loading screen: shows FIRST, full-screen, before anything else -->
  <Transition name="loader">
    <div v-if="loading" class="fixed inset-0 flex items-center justify-center pointer-events-none font-sans loader-screen" :style="panelStyle">
      <div class="loading-spinner"></div>
    </div>
  </Transition>

  <!-- In-menu vignette: appears AFTER loading, with the menu -->
  <Transition name="vignette-menu">
    <div v-if="panelVisible" class="vignette vignette-menu-bg" :style="panelStyle"></div>
  </Transition>

  <!-- Drag-to-rotate overlay: full screen, captures mouse drags outside the
       panel. Panel is later in DOM so its clicks win over the overlay. -->
  <div
    v-if="panelVisible"
    class="fixed inset-0 rotate-overlay"
    :class="{ 'is-dragging': dragging }"
    @mousedown="onDragStart"
  ></div>

  <!-- Panel -->
  <Transition name="panel">
    <div v-if="panelVisible" class="fixed inset-0 flex items-center justify-end py-6 pr-12 pointer-events-none font-sans panel-layer" :style="panelStyle">
      <div class="relative pointer-events-auto w-[392px] rounded-2xl px-7 pt-7 pb-6 shadow-panel"
        :style="{ backgroundColor: 'var(--panel-bg)' }">

        <button
          type="button"
          @click="callNui('close_menu')"
          class="absolute top-3.5 right-3.5 w-7 h-7 flex items-center justify-center text-zinc-400 hover:text-white text-[18px] leading-none font-medium rounded-md transition hover:bg-white/[0.08] active:scale-[0.92]"
          aria-label="Close"
        >×</button>

        <h2 class="text-[17px] font-semibold tracking-tight" :style="{ color: 'var(--brand)' }">
          {{ title }}
        </h2>
        <p class="mt-1 text-[13px] font-normal text-zinc-500">{{ subtitle }}</p>

        <div class="mt-5 grid grid-cols-2 gap-3">
          <div class="rounded-xl py-6 text-center ring-1 ring-inset ring-white/5"
            :style="{ backgroundColor: 'var(--surface-bg)' }">
            <div class="tnum text-[34px] leading-none font-extrabold tracking-[-0.02em]" :style="{ color: 'var(--brand)' }">
              {{ heightLabel }}
            </div>
            <div class="tnum mt-2 text-[12px] font-normal text-zinc-500">{{ currentCm }} cm</div>
          </div>
          <div class="rounded-xl py-6 text-center ring-1 ring-inset ring-white/5"
            :style="{ backgroundColor: 'var(--surface-bg)' }">
            <div class="text-[28px] leading-none font-extrabold tracking-[-0.015em]" :style="{ color: 'var(--brand)' }">
              {{ bodyLabel }}
            </div>
            <div class="tnum mt-2 text-[12px] font-normal text-zinc-500">{{ weightLbs }} lbs · {{ weightKg }} kg</div>
          </div>
        </div>

        <div class="mt-5">
          <div class="grid grid-cols-3 gap-2">
            <button
              v-for="p in presets"
              :key="p.name"
              type="button"
              @click="applyPreset(p)"
              :class="[
                'rounded-md py-2 text-[12px] font-semibold tracking-tight transition active:scale-[0.97]',
                activePresetName === p.name
                  ? 'preset-active'
                  : 'bg-white/[0.02] text-zinc-300 ring-1 ring-inset ring-white/10 hover:bg-white/[0.06] hover:text-zinc-100'
              ]"
            >
              {{ p.name }}
            </button>
          </div>
        </div>

        <div class="mt-6 space-y-5">
          <!-- Height slider -->
          <div>
            <div class="flex items-baseline justify-between">
              <span class="text-[13px] font-semibold text-zinc-200">Height</span>
              <span class="tnum text-[12px] font-medium text-zinc-500">{{ heightRangeLabel }}</span>
            </div>
            <div class="relative mt-3 h-5">
              <div class="absolute left-0 right-0 top-1/2 -translate-y-1/2 h-[3px] rounded-full bg-white/10"></div>
              <div class="absolute left-0 top-1/2 -translate-y-1/2 h-[3px] rounded-full"
                :style="{ width: heightProgress + '%', backgroundColor: 'var(--brand)' }"></div>
              <div class="pointer-events-none absolute top-1/2 -translate-x-1/2 -translate-y-1/2 h-2.5 w-[2px] rounded-full bg-white/30"
                :style="{ left: heightAvgProgress + '%' }"></div>
              <input type="range" class="scale-input absolute inset-0 w-full h-5 cursor-pointer"
                :min="minHeight" :max="maxHeight" step="0.01" :value="currentHeight" @input="onHeightSlide" />
            </div>
            <div class="relative mt-3 h-4 text-[11px] font-medium text-zinc-500 tnum">
              <span class="absolute left-0">{{ minHeightLabel }}</span>
              <span class="absolute -translate-x-1/2 whitespace-nowrap" :style="{ left: heightAvgProgress + '%' }">6'0" avg</span>
              <span class="absolute right-0">{{ maxHeightLabel }}</span>
            </div>
          </div>

          <!-- Body slider -->
          <div>
            <div class="flex items-baseline justify-between">
              <span class="text-[13px] font-semibold text-zinc-200">Body</span>
              <span class="text-[12px] font-medium text-zinc-500">{{ bodyRangeLabel }}</span>
            </div>
            <div class="relative mt-3 h-5">
              <div class="absolute left-0 right-0 top-1/2 -translate-y-1/2 h-[3px] rounded-full bg-white/10"></div>
              <div class="absolute left-0 top-1/2 -translate-y-1/2 h-[3px] rounded-full"
                :style="{ width: bodyProgress + '%', backgroundColor: 'var(--brand)' }"></div>
              <div class="pointer-events-none absolute top-1/2 -translate-x-1/2 -translate-y-1/2 h-2.5 w-[2px] rounded-full bg-white/30"
                :style="{ left: bodyAvgProgress + '%' }"></div>
              <input type="range" class="scale-input absolute inset-0 w-full h-5 cursor-pointer"
                :min="minBody" :max="maxBody" step="0.01" :value="currentBody" @input="onBodySlide" />
            </div>
            <div class="relative mt-3 h-4 text-[11px] font-medium text-zinc-500">
              <span class="absolute left-0">{{ minBodyLabel }}</span>
              <span class="absolute -translate-x-1/2 whitespace-nowrap" :style="{ left: bodyAvgProgress + '%' }">Average</span>
              <span class="absolute right-0">{{ maxBodyLabel }}</span>
            </div>
          </div>

        </div>

        <div class="mt-7 grid grid-cols-2 gap-3">
          <button type="button" @click="reset"
            class="rounded-lg border border-white/15 bg-white/[0.02] py-3 text-[14px] font-semibold tracking-tight text-zinc-100 transition hover:bg-white/[0.06] hover:border-white/25 active:scale-[0.985]">
            Reset
          </button>
          <button type="button" @click="confirm"
            class="rounded-lg py-3 text-[14px] font-bold tracking-tight text-black transition active:scale-[0.985] confirm-button"
            :style="{ backgroundColor: 'var(--brand)' }">
            Confirm
          </button>
        </div>
      </div>
    </div>
  </Transition>
</template>

<style scoped>
.preset-active {
  background-color: rgba(var(--brand-rgb), 0.15);
  color: var(--brand);
  box-shadow: inset 0 0 0 1px rgba(var(--brand-rgb), 0.4);
}
.confirm-button {
  box-shadow: 0 4px 18px -4px rgba(var(--brand-rgb), 0.55);
}
.confirm-button:hover {
  filter: brightness(1.08);
}

.scale-input { -webkit-appearance: none; appearance: none; background: transparent; }
.scale-input::-webkit-slider-runnable-track { height: 3px; background: transparent; }
.scale-input::-webkit-slider-thumb {
  -webkit-appearance: none; appearance: none;
  width: 20px; height: 20px; border-radius: 9999px;
  background: #ffffff; border: 0; cursor: pointer;
  box-shadow: 0 4px 14px rgba(0, 0, 0, 0.55), 0 0 0 4px rgba(255, 255, 255, 0.04);
  margin-top: -8.5px;
  transition: transform 0.12s ease;
}
.scale-input:hover::-webkit-slider-thumb { transform: scale(1.06); }
.scale-input:active::-webkit-slider-thumb { transform: scale(1.1); }
.scale-input::-moz-range-track { height: 3px; background: transparent; border: 0; }
.scale-input::-moz-range-thumb {
  width: 20px; height: 20px; border-radius: 9999px;
  background: #ffffff; border: 0; cursor: pointer;
  box-shadow: 0 4px 14px rgba(0, 0, 0, 0.55), 0 0 0 4px rgba(255, 255, 255, 0.04);
  transition: transform 0.12s ease;
}
.scale-input:hover::-moz-range-thumb { transform: scale(1.06); }
.scale-input:active::-moz-range-thumb { transform: scale(1.1); }
.scale-input:focus { outline: none; }

/* Vignettes — pure radial gradient overlays, no backdrop-filter */
.vignette {
  position: fixed;
  inset: 0;
  pointer-events: none;
  z-index: 10;
}
.vignette-menu-bg {
  background: radial-gradient(ellipse 85% 70% at center, rgba(0,0,0,0) 35%, rgba(0,0,0,0.78) 100%);
  z-index: 5;
}

/* Loading screen */
.loader-screen {
  background: rgba(0, 0, 0, 0.55);
  z-index: 30;
}

/* Drag-to-rotate overlay — invisible, captures mouse outside the panel */
.rotate-overlay {
  z-index: 6;
  pointer-events: auto;
  cursor: grab;
  background: transparent;
}
.rotate-overlay.is-dragging {
  cursor: grabbing;
}

/* Panel must sit ABOVE the drag overlay so its sliders/buttons win clicks. */
.panel-layer {
  z-index: 7;
}
.loading-spinner {
  width: 72px;
  height: 72px;
  border-radius: 50%;
  border: 4px solid rgba(255, 255, 255, 0.10);
  border-top-color: var(--brand);
  animation: spinner-rotate 0.85s linear infinite;
  box-shadow: 0 6px 24px -6px rgba(var(--brand-rgb), 0.55);
}
@keyframes spinner-rotate {
  to { transform: rotate(360deg); }
}

/* Vue Transitions */
.panel-enter-active {
  transition: opacity 0.25s cubic-bezier(0.16, 1, 0.3, 1), transform 0.25s cubic-bezier(0.16, 1, 0.3, 1);
}
.panel-leave-active {
  transition: opacity 0.18s cubic-bezier(0.4, 0, 0.2, 1), transform 0.18s cubic-bezier(0.4, 0, 0.2, 1);
}
.panel-enter-from {
  opacity: 0;
  transform: translateY(10px) scale(0.97);
}
.panel-leave-to {
  opacity: 0;
  transform: translateY(6px) scale(0.985);
}

.vignette-menu-enter-active { transition: opacity 0.3s ease-out; }
.vignette-menu-leave-active { transition: opacity 0.22s ease-in; }
.vignette-menu-enter-from, .vignette-menu-leave-to { opacity: 0; }

.loader-enter-active { transition: opacity 0.15s ease-out; }
.loader-leave-active { transition: opacity 0.2s ease-in; }
.loader-enter-from, .loader-leave-to { opacity: 0; }
</style>
