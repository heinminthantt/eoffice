<template>
  <div
    ref="wrapperRef"
    class="relative flex flex-col h-full w-full overflow-hidden"
    :class="[isImmersive ? 'fixed inset-0 z-50' : '', activeTool !== 'texthl' ? 'select-none' : '']"
    style="background:#1f2937; touch-action:none;"
  >
    <div v-if="loading" class="absolute inset-0 z-30 flex items-center justify-center">
      <div class="flex flex-col items-center gap-3 text-gov-200">
        <svg class="animate-spin h-8 w-8" viewBox="0 0 24 24" fill="none">
          <circle class="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" stroke-width="4"/>
          <path class="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8v4a4 4 0 00-4 4H4z"/>
        </svg>
        <span class="text-sm">Loading document…</span>
      </div>
    </div>

    <div v-else-if="loadError" class="absolute inset-0 z-30 flex items-center justify-center p-6">
      <div class="bg-white border border-gov-300 px-6 py-5 text-center max-w-sm">
        <p class="font-semibold text-gov-800 mb-1">Could not open PDF</p>
        <p class="text-sm text-gov-500">{{ loadError }}</p>
      </div>
    </div>

    <div ref="scrollerRef" class="flex-1 min-h-0 overflow-auto overscroll-contain" style="touch-action:none; overscroll-behavior: contain;" @scroll="onScroll" @wheel="onWheel">
      <div class="mx-auto flex flex-col items-center py-4" :style="{ width: contentWidth }">
        <div
          v-for="p in pages"
          :key="p.num"
          :data-page="p.num"
          :style="{ width: p.baseW * zoom + 'px', height: p.baseH * zoom + 'px' }"
          class="relative mb-4 shadow-lg bg-white overflow-hidden"
        >
          <canvas
            :ref="(el) => registerPdfCanvas(p.num, el)"
            class="absolute inset-0 w-full h-full block"
          />
          <!-- Text layer for Xodo-style text selection highlighting -->
          <div
            :ref="(el) => registerTextLayer(p.num, el)"
            class="textLayer absolute inset-0"
            :style="{
              pointerEvents: activeTool === 'texthl' && editable !== false ? 'auto' : 'none',
              userSelect: activeTool === 'texthl' && editable !== false ? 'text' : 'none',
              zIndex: activeTool === 'texthl' ? 2 : 0,
            }"
            @pointerup="onTextLayerPointerUp($event, p.num)"
          ></div>
          <!-- High-performance ink overlay: all pen/highlighter strokes live here -->
          <canvas
            :ref="(el) => registerInkCanvas(p.num, el)"
            class="absolute inset-0 w-full h-full block"
            :style="{ pointerEvents: activeTool === 'texthl' ? 'none' : 'auto', mixBlendMode: 'multiply' }"
            style="touch-action:none; will-change: transform;"
          />
          <!-- Eraser feedback: HTML circle, no SVG reflow -->
          <div
            v-if="eraserFeedback && eraserFeedback.page === p.num"
            class="absolute pointer-events-none rounded-full border will-change-transform"
            :style="eraserFeedbackStyle"
          ></div>
        </div>
        <div class="h-24"></div>
      </div>
    </div>

    <!-- Page navigator -->
    <div
      class="absolute right-3 top-3 z-20 flex items-center gap-1 rounded-full bg-gov-800/95 text-white text-xs pl-3 pr-1 py-1 shadow-lg transition-opacity"
      :class="toolbarVisible ? 'opacity-100' : 'opacity-0 pointer-events-none'"
    >
      <button @click="goToPage(currentPage - 1)" :disabled="currentPage <= 1"
        class="w-8 h-8 grid place-items-center rounded-full hover:bg-gov-700 disabled:opacity-30">‹</button>
      <span class="tabular-nums min-w-16 text-center">{{ currentPage }} / {{ pages.length }}</span>
      <button @click="goToPage(currentPage + 1)" :disabled="currentPage >= pages.length"
        class="w-8 h-8 grid place-items-center rounded-full hover:bg-gov-700 disabled:opacity-30">›</button>
    </div>

    <!-- Floating tool bar -->
    <div class="pointer-events-none absolute inset-x-0 bottom-4 z-20 flex justify-center">
      <transition name="tb-fade">
        <div
          v-show="toolbarVisible"
          class="pointer-events-auto relative flex items-center gap-1 rounded-full bg-gov-800/95 backdrop-blur px-2 py-1.5 shadow-2xl"
        >
          <template v-if="editable !== false">
          <button
            v-for="t in tools"
            :key="t.id"
            @click="onToolClick(t.id)"
            :title="t.label"
            class="relative w-11 h-11 grid place-items-center rounded-full transition-colors"
            :class="activeTool === t.id ? 'bg-primary-600 text-white' : 'text-gov-100 hover:bg-gov-700'"
          >
            <span class="text-base leading-none" v-html="t.icon"></span>
            <span v-if="activeTool === t.id" class="absolute -bottom-0.5 left-1/2 -translate-x-1/2 w-1.5 h-1.5 rounded-full bg-white"></span>
          </button>

          <span class="w-px h-7 bg-gov-600 mx-1"></span>

          <button @click="undo()" :disabled="!canUndo" title="Undo"
            class="w-11 h-11 grid place-items-center rounded-full text-gov-100 hover:bg-gov-700 disabled:opacity-30">
            <span class="text-base leading-none" v-html="icons.undo"></span>
          </button>
          <button @click="redo()" :disabled="!canRedo" title="Redo"
            class="w-11 h-11 grid place-items-center rounded-full text-gov-100 hover:bg-gov-700 disabled:opacity-30">
            <span class="text-base leading-none" v-html="icons.redo"></span>
          </button>

          <span class="w-px h-7 bg-gov-600 mx-1"></span>
          </template>

          <button @click="zoomOut()" title="Zoom out"
            class="w-11 h-11 grid place-items-center rounded-full text-gov-100 hover:bg-gov-700">
            <span class="text-lg leading-none">−</span>
          </button>
          <button @click="resetFit()" :title="'Fit width'"
            class="min-w-12 h-9 px-2 grid place-items-center rounded-full text-xs tabular-nums text-gov-100 hover:bg-gov-700">
            {{ Math.round(zoom * 100) }}%
          </button>
          <button @click="zoomIn()" title="Zoom in"
            class="w-11 h-11 grid place-items-center rounded-full text-gov-100 hover:bg-gov-700">
            <span class="text-lg leading-none">+</span>
          </button>

          <span class="w-px h-7 bg-gov-600 mx-1 hidden sm:block"></span>

          <button @click="toggleFullscreen()" :title="isFullscreen ? 'Exit fullscreen' : 'Fullscreen'"
            class="hidden sm:grid w-11 h-11 place-items-center rounded-full text-gov-100 hover:bg-gov-700">
            <span class="text-base leading-none" v-html="isFullscreen ? icons.exitFs : icons.fs"></span>
          </button>
        </div>
      </transition>
    </div>

    <!-- Tool options popover -->
    <transition name="pop">
      <div
        v-if="popoverFor"
        class="absolute z-30 bottom-20 left-1/2 -translate-x-1/2 bg-white rounded-xl border border-gov-200 shadow-2xl p-3 w-64"
      >
        <p class="text-[11px] font-semibold uppercase tracking-wide text-gov-500 mb-2">Color</p>
        <div class="flex items-center gap-2 mb-3">
          <button
            v-for="c in paletteFor(popoverFor)"
            :key="c.value"
            @click="selectColor(c.value)"
            class="w-8 h-8 rounded-full border-2 grid place-items-center"
            :class="currentColor === c.value ? 'border-primary-600 ring-2 ring-primary-200' : 'border-gov-200'"
            :style="{ backgroundColor: c.preview }"
            :title="c.label"
          >
            <svg v-if="currentColor === c.value" class="w-4 h-4 text-white drop-shadow" viewBox="0 0 20 20" fill="currentColor"><path fill-rule="evenodd" d="M16.7 5.3a1 1 0 010 1.4l-7.5 7.5a1 1 0 01-1.4 0l-3.5-3.5a1 1 0 111.4-1.4l2.8 2.79 6.8-6.8a1 1 0 011.4 0z" clip-rule="evenodd"/></svg>
          </button>
        </div>
        <p class="text-[11px] font-semibold uppercase tracking-wide text-gov-500 mb-2">
          {{ popoverFor === 'highlighter' ? 'Width' : 'Stroke size' }}
        </p>
        <div class="flex items-center gap-2">
          <button
            v-for="s in sizeOptionsFor(popoverFor)"
            :key="s"
            @click="selectSize(s)"
            class="flex-1 h-10 rounded-lg border grid place-items-center"
            :class="currentSize === s ? 'border-primary-600 bg-primary-50' : 'border-gov-200 hover:bg-gov-50'"
          >
            <span class="rounded-full bg-gov-800" :style="{ width: Math.min(s, 22) + 'px', height: Math.max(3, Math.min(s, 14)) + 'px' }"></span>
          </button>
        </div>
        <div class="mt-1 text-center text-[10px] text-gov-400 tabular-nums">{{ currentSize }} pt</div>
      </div>
    </transition>

    <!-- Exit immersive (fallback fullscreen) -->
    <button
      v-if="isImmersive"
      @click="toggleFullscreen()"
      class="absolute right-3 top-3 z-40 mt-10 w-9 h-9 grid place-items-center rounded-full bg-gov-800/95 text-white hover:bg-gov-700"
      title="Exit fullscreen"
    >✕</button>
  </div>
</template>

<script setup lang="ts">
import {
  ref, computed, onMounted, onBeforeUnmount, watch, nextTick,
} from 'vue';
import * as pdfjsLib from 'pdfjs-dist';
import { TextLayer } from 'pdfjs-dist';
import type { PDFDocumentProxy } from 'pdfjs-dist';
import type { Annotation } from '@/Types';

pdfjsLib.GlobalWorkerOptions.workerSrc =
  `https://cdnjs.cloudflare.com/ajax/libs/pdf.js/${pdfjsLib.version}/pdf.worker.min.mjs`;

type ToolId = 'pen' | 'highlighter' | 'eraser' | 'hand' | 'line' | 'texthl';
interface Pt { x: number; y: number }
interface PageEntry { num: number; baseW: number; baseH: number; rendered: boolean; rendering: boolean }
interface Stroke { page: number; pts: Pt[]; pressures: number[] }
type Ann = Annotation & { __k?: string };
type Action =
  | { kind: 'add'; ann: Ann }
  | { kind: 'remove'; anns: Ann[] }
  | { kind: 'replace'; pairs: { index: number; before: Ann; after: Ann[] }[] };

const props = defineProps<{
  pdfUrl: string;
  initialAnnotations?: Annotation[];
  /** false = read-only viewer: zoom/pan/nav only, no ink tools */
  editable?: boolean;
}>();

const emit = defineEmits<{ (e: 'dirty'): void }>();

const wrapperRef = ref<HTMLDivElement>();
const scrollerRef = ref<HTMLDivElement>();

const loading = ref(true);
const loadError = ref<string | null>(null);

const pages = ref<PageEntry[]>([]);
const zoom = ref(1);
const userZoomed = ref(false);

const activeTool = ref<ToolId>('pen');
const toolbarVisible = ref(true);
const popoverFor = ref<ToolId | null>(null);

const penColor = ref('#dc2626');
const penSize = ref(3);
const hlColor = ref('#ffd60a');
const hlSize = ref(16);

const annotations = ref<Ann[]>([]);
const undoStack = ref<Action[]>([]);
const redoStack = ref<Action[]>([]);

const eraserFeedback = ref<{ page: number; pt: Pt } | null>(null);

const currentPage = ref(1);
const isFullscreen = ref(false);
const isImmersive = ref(false);

let pdfDoc: PDFDocumentProxy | null = null;
let observer: IntersectionObserver | null = null;
let pdfCanvasMap = new Map<number, HTMLCanvasElement>();
let inkCanvasMap = new Map<number, HTMLCanvasElement>();
let inkCtxCache = new Map<number, CanvasRenderingContext2D>();
let keyCounter = 0;
// Track the zoom level at which each page's ink canvas was last drawn
const lastInkZoom = new Map<number, number>();

// --- Page-keyed annotation index: O(1) lookup instead of O(n) filter per redraw ---
const annByPage = new Map<number, Ann[]>();
function rebuildAnnIndex() {
  annByPage.clear();
  for (const a of annotations.value) {
    let arr = annByPage.get(a.page_number);
    if (!arr) { arr = []; annByPage.set(a.page_number, arr); }
    arr.push(a);
  }
}
function getAnnsForPage(pageNum: number): Ann[] {
  if (annByPage.size === 0 && annotations.value.length > 0) {
    rebuildAnnIndex();
  }
  const cached = annByPage.get(pageNum);
  if (cached) return cached;
  return annotations.value.filter(a => a.page_number === pageNum);
}

// --- Visible pages helper: only redraw/resize pages in or near viewport ---
function getVisiblePages(): Set<number> {
  const scroller = scrollerRef.value;
  if (!scroller) return new Set(pages.value.map(p => p.num));
  const viewTop = scroller.scrollTop - 400;
  const viewBottom = scroller.scrollTop + scroller.clientHeight + 400;
  const visible = new Set<number>();
  for (const p of pages.value) {
    const el = scroller.querySelector(`[data-page="${p.num}"]`) as HTMLElement | null;
    if (!el) continue;
    const top = el.offsetTop;
    const bottom = top + el.offsetHeight;
    if (bottom >= viewTop && top <= viewBottom) visible.add(p.num);
  }
  return visible;
}
function redrawVisibleInk() {
  const visible = getVisiblePages();
  for (const num of visible) redrawInkPage(num);
}

const ZOOM_MIN = 0.4;
const ZOOM_MAX = 2;

// Adaptive DPR: cap at 1 on low-end or high zoom to prevent 30M-pixel canvases that stall low-res GPUs
let _isLowEndCached: boolean | null = null;
function isLowEndDevice(): boolean {
  if (_isLowEndCached !== null) return _isLowEndCached;
  try {
    const mem = (navigator as unknown as { deviceMemory?: number }).deviceMemory;
    const cores = navigator.hardwareConcurrency;
    if (mem !== undefined && mem <= 4) { _isLowEndCached = true; return true; }
    if (cores !== undefined && cores <= 4) { _isLowEndCached = true; return true; }
    if (window.screen.width * window.screen.height < 1000000) { _isLowEndCached = true; return true; }
  } catch {}
  _isLowEndCached = false;
  return false;
}
const MAX_CANVAS_PX = () => isLowEndDevice() ? 2048 : 2600;
function effectiveDpr(): number {
  const raw = window.devicePixelRatio || 1;
  if (zoom.value > 2.0) return 1;
  if (isLowEndDevice()) return Math.min(1, raw);
  if (raw > 1.5) return 1.5;
  return Math.min(raw, 2);
}
function effectivePdfDpr(): number {
  const dpr = window.devicePixelRatio || 1;
  return Math.min(dpr, 2);
}

const canUndo = computed(() => undoStack.value.length > 0);
const canRedo = computed(() => redoStack.value.length > 0);
const contentWidth = computed(() => 'max-content');

const currentColor = computed(() => (activeTool.value === 'highlighter' ? hlColor.value : penColor.value));
const currentSize = computed(() => (activeTool.value === 'highlighter' ? hlSize.value : penSize.value));

const eraserRadius = computed(() => 14 / zoom.value);
const eraserFeedbackStyle = computed(() => {
  const fb = eraserFeedback.value;
  if (!fb) return {};
  const rScreen = 14; // fixed screen radius 14px
  return {
    left: `${fb.pt.x * zoom.value - rScreen}px`,
    top: `${fb.pt.y * zoom.value - rScreen}px`,
    width: `${rScreen * 2}px`,
    height: `${rScreen * 2}px`,
    backgroundColor: 'rgba(239,68,68,0.15)',
    borderColor: '#ef4444',
    borderWidth: '1px',
  } as Record<string, string>;
});

const icons = {
  pen: '<svg viewBox="0 0 24 24" width="20" height="20" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M12 19l7-7 3 3-7 7-3-3z"/><path d="M18 13l-1.5-7.5L2 2l3.5 14.5L13 18l5-5z"/></svg>',
  highlighter: '<svg viewBox="0 0 24 24" width="20" height="20" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M9 11l-6 6v3h9l3-3"/><path d="M22 12L12 2 5 9l8 8"/><path d="M2 22h20" opacity=".5"/></svg>',
  line: '<svg viewBox="0 0 24 24" width="20" height="20" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M3 21L21 3"/></svg>',
  eraser: '<svg viewBox="0 0 24 24" width="20" height="20" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M20 20H8.5L3 14.5a2 2 0 010-2.8L13.7 1a2 2 0 012.8 0l4.5 4.5a2 2 0 010 2.8L12 17.5"/></svg>',
  hand: '<svg viewBox="0 0 24 24" width="20" height="20" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M18 11V6a2 2 0 00-2-2 2 2 0 00-2 2v5"/><path d="M14 10V4a2 2 0 00-2-2 2 2 0 00-2 2v8"/><path d="M10 13V7a2 2 0 00-2-2 2 2 0 00-2 2v8a2 2 0 002 2h8"/><path d="M6 14a2 2 0 002 2h.01"/></svg>',
  undo: '<svg viewBox="0 0 24 24" width="20" height="20" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M3 7v6h6"/><path d="M21 17a9 9 0 00-15-6.7L3 13"/></svg>',
  redo: '<svg viewBox="0 0 24 24" width="20" height="20" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M21 7v6h-6"/><path d="M3 17a9 9 0 0115-6.7L21 13"/></svg>',
  fs: '<svg viewBox="0 0 24 24" width="20" height="20" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M8 3H5a2 2 0 00-2 2v3m18 0V5a2 2 0 00-2-2h-3m0 18h3a2 2 0 002-2v-3M3 16v3a2 2 0 002 2h3"/></svg>',
  exitFs: '<svg viewBox="0 0 24 24" width="20" height="20" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M8 3v3a2 2 0 01-2 2H3m18 0h-3a2 2 0 01-2-2V3m0 18v-3a2 2 0 012-2h3M3 16h3a2 2 0 012 2v3"/></svg>',
};

const tools = [
  { id: 'hand' as ToolId, label: 'Pan', icon: icons.hand },
  { id: 'pen' as ToolId, label: 'Pen', icon: icons.pen },
  { id: 'highlighter' as ToolId, label: 'Highlighter', icon: icons.highlighter },
  { id: 'line' as ToolId, label: 'Line', icon: icons.line },
  { id: 'eraser' as ToolId, label: 'Eraser', icon: icons.eraser },
];

const palettes: Record<'pen' | 'highlighter', Array<{ value: string; preview: string; label: string }>> = {
  pen: [
    { value: '#dc2626', preview: '#dc2626', label: 'Red' },
    { value: '#111827', preview: '#111827', label: 'Black' },
    { value: '#2563eb', preview: '#2563eb', label: 'Blue' },
    { value: '#059669', preview: '#059669', label: 'Green' },
  ],
  highlighter: [
    { value: '#ffd60a', preview: '#ffd60a', label: 'Yellow' },
    { value: '#ff4d4d', preview: '#ff4d4d', label: 'Red' },
    { value: '#2fd15c', preview: '#2fd15c', label: 'Green' },
    { value: '#1e9bff', preview: '#1e9bff', label: 'Blue' },
  ],
};

function paletteFor(t: ToolId) {
  if (t === 'hand') return [] as typeof palettes.pen;
  if (t === 'line') return palettes.pen;
  return t === 'eraser' ? palettes.pen : palettes[t as 'pen' | 'highlighter'];
}

function sizeOptionsFor(t: ToolId): number[] {
  if (t === 'highlighter') return [10, 16, 24];
  if (t === 'hand') return [];
  if (t === 'line') return [2, 4, 7];
  return [2, 4, 7];
}

function selectColor(v: string) {
  if (popoverFor.value === 'highlighter') hlColor.value = v;
  else penColor.value = v;
}

function selectSize(s: number) {
  if (popoverFor.value === 'highlighter') hlSize.value = s;
  else penSize.value = s;
}

const isStraightTool = (t: ToolId) => t === 'line';

function onToolClick(t: ToolId) {
  if (activeTool.value === t && popoverFor.value === t) {
    popoverFor.value = null;
    return;
  }
  const switchingTool = activeTool.value !== t;
  activeTool.value = t;
  if (t === 'hand' || t === 'eraser') {
    popoverFor.value = null;
    return;
  }
  if (switchingTool || !toolbarVisible.value) {
    popoverFor.value = t;
  } else {
    popoverFor.value = popoverFor.value === t ? null : t;
  }
}

/* ---------------- Canvas registration & ink engine ---------------- */

let textLayerMap = new Map<number, HTMLDivElement>();
let textLayerInstances = new Map<number, TextLayer>();

function registerTextLayer(num: number, el: unknown) {
  if (el instanceof HTMLDivElement) textLayerMap.set(num, el);
  else textLayerMap.delete(num);
}

async function renderTextLayer(pageNum: number) {
  if (!pdfDoc) return;
  const container = textLayerMap.get(pageNum);
  if (!container) return;
  // Cancel previous text layer for this page
  const prev = textLayerInstances.get(pageNum);
  if (prev) { prev.cancel(); textLayerInstances.delete(pageNum); }
  container.innerHTML = '';
  try {
    const page = await pdfDoc.getPage(pageNum);
    const textContent = await page.getTextContent();
    const vp = page.getViewport({ scale: zoom.value });
    const tl = new TextLayer({
      textContentSource: textContent,
      container,
      viewport: vp,
    });
    textLayerInstances.set(pageNum, tl);
    await tl.render();
  } catch {
    // silently fail – text layer is best-effort
  }
}

function updateTextLayersForZoom() {
  const visible = getVisiblePages();
  for (const num of visible) {
    const tl = textLayerInstances.get(num);
    const container = textLayerMap.get(num);
    if (tl && container && pdfDoc) {
      // Re-render text layer at new zoom
      void renderTextLayer(num);
    }
  }
}

/** Handle text selection for Xodo-style text highlighting */
function onTextLayerPointerUp(_e: PointerEvent, pageNum: number) {
  if (activeTool.value !== 'texthl' || props.editable === false) return;
  const sel = window.getSelection();
  if (!sel || sel.isCollapsed || !sel.rangeCount) return;

  const container = textLayerMap.get(pageNum);
  if (!container) return;
  const pageEl = container.closest('[data-page]') as HTMLElement | null;
  if (!pageEl) return;
  const pageRect = pageEl.getBoundingClientRect();

  // Get all client rects of the selection
  const range = sel.getRangeAt(0);
  const rects = range.getClientRects();
  if (!rects.length) { sel.removeAllRanges(); return; }

  // Convert client rects to PDF coordinates, merge rects on the same line
  const thickness = hlSize.value;
  const color = hlColor.value;
  const lineRects: { left: number; right: number; y: number }[] = [];

  for (let i = 0; i < rects.length; i++) {
    const r = rects[i];
    if (r.width < 1) continue; // skip zero-width rects
    const left = (r.left - pageRect.left) / zoom.value;
    const right = (r.right - pageRect.left) / zoom.value;
    const midY = (r.top + r.height / 2 - pageRect.top) / zoom.value;

    // Merge with existing line if y is close enough
    let merged = false;
    for (const lr of lineRects) {
      if (Math.abs(lr.y - midY) < thickness * 0.6) {
        lr.left = Math.min(lr.left, left);
        lr.right = Math.max(lr.right, right);
        merged = true;
        break;
      }
    }
    if (!merged) {
      lineRects.push({ left, right, y: midY });
    }
  }

  // Create highlight annotations from merged line rects
  for (const lr of lineRects) {
    if (lr.right - lr.left < 1) continue;
    const ann: Ann = {
      __k: `k${keyCounter++}`,
      page_number: pageNum,
      x: Math.round(lr.left * 100) / 100,
      y: Math.round(lr.y * 100) / 100,
      width: null,
      height: null,
      stroke_points: [
        { x: Math.round(lr.left * 100) / 100, y: Math.round(lr.y * 100) / 100 },
        { x: Math.round(lr.right * 100) / 100, y: Math.round(lr.y * 100) / 100 },
      ],
      pressure: null,
      color,
      thickness,
      annotation_type: 'highlighter',
    };
    annotations.value.push(ann);
    undoStack.value.push({ kind: 'add', ann });
  }

  if (lineRects.length > 0) {
    redoStack.value = [];
    rebuildAnnIndex();
    redrawInkPage(pageNum);
    emit('dirty');
  }

  sel.removeAllRanges();
}

function registerPdfCanvas(num: number, el: unknown) {
  if (el instanceof HTMLCanvasElement) pdfCanvasMap.set(num, el);
  else pdfCanvasMap.delete(num);
}
function registerInkCanvas(num: number, el: unknown) {
  if (el instanceof HTMLCanvasElement) {
    inkCanvasMap.set(num, el);
    // prepare size immediately if pages already known
    const entry = pages.value.find(p => p.num === num);
    if (entry) setupInkCanvas(num);
  } else inkCanvasMap.delete(num);
}

function getInkContext(pageNum: number): CanvasRenderingContext2D | null {
  const cached = inkCtxCache.get(pageNum);
  if (cached) return cached;
  const c = inkCanvasMap.get(pageNum);
  if (!c) return null;
  const ctx = (c.getContext('2d', { alpha: true, desynchronized: true } as CanvasRenderingContext2DSettings) as CanvasRenderingContext2D | null)
    ?? (c.getContext('2d') as CanvasRenderingContext2D | null);
  if (ctx) {
    // Cheap setup once; disable costly smoothing for ink (vector, not image)
    ctx.imageSmoothingEnabled = false;
    inkCtxCache.set(pageNum, ctx);
  }
  return ctx;
}

function setupInkCanvas(pageNum: number) {
  const entry = pages.value.find(p => p.num === pageNum);
  const canvas = inkCanvasMap.get(pageNum);
  if (!entry || !canvas) return;
  let dpr = effectiveDpr();
  const maxPx = MAX_CANVAS_PX();
  let w = Math.floor(entry.baseW * zoom.value * dpr);
  let h = Math.floor(entry.baseH * zoom.value * dpr);
  if (w > maxPx || h > maxPx) {
    const scale = Math.min(maxPx / w, maxPx / h);
    dpr *= scale;
    w = Math.floor(entry.baseW * zoom.value * dpr);
    h = Math.floor(entry.baseH * zoom.value * dpr);
  }
  if (canvas.width !== w || canvas.height !== h) {
    canvas.width = w;
    canvas.height = h;
    // Width/height change resets context state, clear cache so transform is reapplied
    inkCtxCache.delete(pageNum);
  }
  canvas.style.width = `${entry.baseW * zoom.value}px`;
  canvas.style.height = `${entry.baseH * zoom.value}px`;
  const ctx = getInkContext(pageNum);
  if (!ctx) return;
  // PDF points -> device pixels: scale by zoom * dpr
  const curDpr = dpr; // use capped dpr
  ctx.setTransform(curDpr * zoom.value, 0, 0, curDpr * zoom.value, 0, 0);
  ctx.lineCap = 'round';
  ctx.lineJoin = 'round';
}

function resizeAllInkCanvases() {
  const visible = getVisiblePages();
  for (const p of pages.value) {
    if (visible.has(p.num)) setupInkCanvas(p.num);
  }
}

// Offscreen canvas pool for highlight compositing (avoids creating new canvas each redraw)
let _hlOffscreen: OffscreenCanvas | HTMLCanvasElement | null = null;
let _hlOffscreenCtx: CanvasRenderingContext2D | OffscreenCanvasRenderingContext2D | null = null;
function getHlOffscreen(w: number, h: number) {
  if (_hlOffscreen && _hlOffscreen.width >= w && _hlOffscreen.height >= h) {
    _hlOffscreenCtx!.clearRect(0, 0, _hlOffscreen.width, _hlOffscreen.height);
    return { canvas: _hlOffscreen, ctx: _hlOffscreenCtx! };
  }
  try {
    _hlOffscreen = new OffscreenCanvas(w, h);
    _hlOffscreenCtx = _hlOffscreen.getContext('2d')!;
  } catch {
    _hlOffscreen = document.createElement('canvas');
    _hlOffscreen.width = w;
    _hlOffscreen.height = h;
    _hlOffscreenCtx = (_hlOffscreen as HTMLCanvasElement).getContext('2d')!;
  }
  return { canvas: _hlOffscreen, ctx: _hlOffscreenCtx! };
}

function redrawInkPage(pageNum: number) {
  const canvas = inkCanvasMap.get(pageNum);
  const entry = pages.value.find(p => p.num === pageNum);
  if (!canvas || !entry) return;
  setupInkCanvas(pageNum);
  const ctx = getInkContext(pageNum);
  if (!ctx) return;
  // Track zoom so scroll handler knows if ink is stale
  lastInkZoom.set(pageNum, zoom.value);
  const dpr = effectiveDpr();
  ctx.setTransform(1, 0, 0, 1, 0, 0);
  ctx.clearRect(0, 0, canvas.width, canvas.height);
  let cappedDpr = dpr;
  const maxPxR = MAX_CANVAS_PX();
  let w = entry.baseW * zoom.value * dpr;
  if (w > maxPxR) cappedDpr *= maxPxR / w;
  const pdfScale = cappedDpr * zoom.value;
  ctx.setTransform(pdfScale, 0, 0, pdfScale, 0, 0);
  ctx.lineCap = 'round';
  ctx.lineJoin = 'round';

  const anns = getAnnsForPage(pageNum);
  const hlAnns = anns.filter(a => a.annotation_type === 'highlighter');
  const otherAnns = anns.filter(a => a.annotation_type !== 'highlighter');

  // --- Highlight compositing: draw to offscreen canvas, then blit once ---
  // This prevents stacking (overlapping highlights don't get darker)
  // and uses source-over so text underneath stays readable.
  if (hlAnns.length > 0) {
    const { canvas: offCanvas, ctx: offCtx } = getHlOffscreen(canvas.width, canvas.height);
    if (offCanvas.width < canvas.width || offCanvas.height < canvas.height) {
      offCanvas.width = canvas.width;
      offCanvas.height = canvas.height;
    }
    offCtx.setTransform(pdfScale, 0, 0, pdfScale, 0, 0);
    offCtx.clearRect(0, 0, offCanvas.width / pdfScale + 1, offCanvas.height / pdfScale + 1);

    // Draw each highlight with full opacity on the offscreen canvas.
    // "Last one wins": later highlights paint over earlier ones completely.
    for (const a of hlAnns) {
      drawHighlightFlat(offCtx, a);
    }

    // Blit the offscreen highlight layer onto the main ink canvas at 0.42 opacity
    ctx.setTransform(1, 0, 0, 1, 0, 0);
    ctx.globalAlpha = 0.42;
    ctx.globalCompositeOperation = 'source-over';
    ctx.drawImage(offCanvas as any, 0, 0);
    ctx.globalAlpha = 1;
    ctx.globalCompositeOperation = 'source-over';
    // Restore PDF transform for pen strokes
    ctx.setTransform(pdfScale, 0, 0, pdfScale, 0, 0);
  }

  // --- Pen / line strokes on top ---
  for (const a of otherAnns) drawStroke(ctx, a);
}

/** Draw a single highlight annotation as a flat opaque fill (no alpha, no blending tricks) */
function drawHighlightFlat(ctx: CanvasRenderingContext2D | OffscreenCanvasRenderingContext2D, ann: Ann) {
  const pts = ann.stroke_points;
  if (!pts.length) return;
  const color = ann.color;
  const thickness = ann.thickness;

  ctx.fillStyle = color;
  ctx.strokeStyle = color;
  ctx.globalAlpha = 1;
  ctx.globalCompositeOperation = 'source-over';

  if (pts.length === 1) {
    ctx.fillRect(pts[0].x - thickness * 0.3, pts[0].y - thickness / 2, thickness * 0.6, thickness);
    return;
  }
  if (pts.length === 2) {
    const a = pts[0], b = pts[1];
    const dy = Math.abs(b.y - a.y);
    if (dy < 2) {
      // Horizontal straight highlight band (e.g. text selection highlight)
      const left = Math.min(a.x, b.x);
      const w = Math.abs(b.x - a.x);
      ctx.fillRect(left, a.y - thickness / 2, Math.max(w, thickness * 0.6), thickness);
      return;
    }
  }

  // Freehand multi-point highlight stroke (wavy, diagonal, freeform drawing)
  ctx.lineWidth = thickness;
  ctx.lineCap = 'round';
  ctx.lineJoin = 'round';
  ctx.beginPath();
  ctx.moveTo(pts[0].x, pts[0].y);
  for (let i = 1; i < pts.length; i++) {
    ctx.lineTo(pts[i].x, pts[i].y);
  }
  ctx.stroke();
}

function redrawAllInk() {
  for (const p of pages.value) redrawInkPage(p.num);
}

function drawStroke(ctx: CanvasRenderingContext2D, ann: Ann) {
  const pts = ann.stroke_points;
  if (!pts.length) return;
  // Highlights are now composited separately in redrawInkPage via drawHighlightFlat
  if (ann.annotation_type === 'highlighter') return;
  const color = ann.color;
  const thickness = ann.thickness;

  // pen: fast path without per-stroke save/restore overhead
  if (pts.length === 1) {
    ctx.fillStyle = color;
    ctx.globalAlpha = 1;
    ctx.globalCompositeOperation = 'source-over';
    ctx.beginPath();
    ctx.arc(pts[0].x, pts[0].y, thickness / 2, 0, Math.PI * 2);
    ctx.fill();
    return;
  }

  const pressures: number[] | null = ann.pressure && ann.pressure.length === pts.length ? ann.pressure as number[] : null;
  const useVariable = pressures !== null;

  if (useVariable && pressures) {
    ctx.strokeStyle = color;
    ctx.lineCap = 'round';
    ctx.lineJoin = 'round';
    ctx.globalCompositeOperation = 'source-over';
    ctx.globalAlpha = 1;
    for (let i = 1; i < pts.length; i++) {
      const a = pts[i - 1];
      const b = pts[i];
      const pa = pressures[i - 1];
      const pb = pressures[i];
      const wa = thickness * (0.35 + pa * 0.95);
      const wb = thickness * (0.35 + pb * 0.95);
      const w = (wa + wb) * 0.5;
      if (w < 0.35) continue;
      ctx.lineWidth = w;
      ctx.beginPath();
      ctx.moveTo(a.x, a.y);
      ctx.lineTo(b.x, b.y);
      ctx.stroke();
    }
    return;
  }

  ctx.strokeStyle = color;
  ctx.lineWidth = thickness;
  ctx.lineCap = 'round';
  ctx.lineJoin = 'round';
  ctx.globalAlpha = 1;
  ctx.globalCompositeOperation = 'source-over';
  if (pts.length === 2) {
    ctx.beginPath();
    ctx.moveTo(pts[0].x, pts[0].y);
    ctx.lineTo(pts[1].x, pts[1].y);
    ctx.stroke();
  } else {
    // Quadratic smoothing – same as PDF flattener, but draw single path (fast) on high-end,
    // on low-end downsample points to halve path complexity
    let src = pts;
    if (isLowEndDevice() && pts.length > 80) {
      // Downsample 2x for low-end to keep <80 segments; preserves shape, halves draw calls
      src = pts.filter((_, idx) => idx % 2 === 0 || idx === pts.length - 1);
    }
    ctx.beginPath();
    ctx.moveTo(src[0].x, src[0].y);
    for (let i = 1; i < src.length - 1; i++) {
      const mx = (src[i].x + src[i + 1].x) / 2;
      const my = (src[i].y + src[i + 1].y) / 2;
      ctx.quadraticCurveTo(src[i].x, src[i].y, mx, my);
    }
    const last = src[src.length - 1];
    ctx.lineTo(last.x, last.y);
    ctx.stroke();
  }
}

// live helpers – batched, no save/restore per segment (critical for 120Hz low-end)
function drawLiveSegment(ctx: CanvasRenderingContext2D, a: Pt, b: Pt, pa: number, pb: number, color: string, thickness: number) {
  const wa = thickness * (0.35 + pa * 0.95);
  const wb = thickness * (0.35 + pb * 0.95);
  const w = (wa + wb) * 0.5;
  if (w < 0.35) return;
  ctx.strokeStyle = color;
  ctx.lineCap = 'round';
  ctx.lineJoin = 'round';
  ctx.globalAlpha = 1;
  ctx.globalCompositeOperation = 'source-over';
  ctx.lineWidth = w;
  ctx.beginPath();
  ctx.moveTo(a.x, a.y);
  ctx.lineTo(b.x, b.y);
  ctx.stroke();
}

function drawLiveHlSegment(ctx: CanvasRenderingContext2D, last: Pt, cur: Pt, lockedY: number, color: string, thickness: number) {
  const left = Math.min(last.x, cur.x);
  const w = Math.abs(cur.x - last.x);
  if (w < 0.2) return;
  ctx.fillStyle = color;
  ctx.globalAlpha = 0.38;
  ctx.globalCompositeOperation = 'source-over';
  ctx.fillRect(left, lockedY - thickness / 2, w, thickness);
}

function drawLiveDot(ctx: CanvasRenderingContext2D, pt: Pt, pressure: number, color: string, thickness: number, hl: boolean) {
  ctx.fillStyle = color;
  if (hl) {
    ctx.globalAlpha = 0.38;
    ctx.globalCompositeOperation = 'source-over';
    ctx.fillRect(pt.x - thickness * 0.3, pt.y - thickness / 2, thickness * 0.6, thickness);
  } else {
    ctx.globalAlpha = 1;
    ctx.globalCompositeOperation = 'source-over';
    const r = (thickness * (0.35 + pressure * 0.95)) / 2;
    ctx.beginPath();
    ctx.arc(pt.x, pt.y, r, 0, Math.PI * 2);
    ctx.fill();
  }
  // reset for next caller
  ctx.globalAlpha = 1;
  ctx.globalCompositeOperation = 'source-over';
}

// RAF-batched queues: pen & highlighter both batched to <1ms/frame, no jank on low-res
type PenSeg = { page: number; a: Pt; b: Pt; pa: number; pb: number; color: string; thickness: number };
let penPending: PenSeg[] = [];
let penRaf = 0;
let hlPending: Array<{ page: number; y: number; x1: number; x2: number; color: string; thickness: number }> = [];
let hlRaf = 0;
function flushPenPending() {
  penRaf = 0;
  if (!penPending.length) return;
  // Group by page to set transform once; draw all segments for that page in one batch
  const byPage = new Map<number, PenSeg[]>();
  for (const s of penPending) {
    if (!byPage.has(s.page)) byPage.set(s.page, []);
    byPage.get(s.page)!.push(s);
  }
  penPending = [];
  for (const [page, segs] of byPage) {
    const ctx = getInkContext(page);
    if (!ctx) continue;
    // single state setup for batch
    ctx.lineCap = 'round';
    ctx.lineJoin = 'round';
    ctx.globalCompositeOperation = 'source-over';
    for (const seg of segs) {
      const wa = seg.thickness * (0.35 + seg.pa * 0.95);
      const wb = seg.thickness * (0.35 + seg.pb * 0.95);
      const w = (wa + wb) * 0.5;
      if (w < 0.35) continue;
      ctx.strokeStyle = seg.color;
      ctx.globalAlpha = 1;
      ctx.lineWidth = w;
      ctx.beginPath();
      ctx.moveTo(seg.a.x, seg.a.y);
      ctx.lineTo(seg.b.x, seg.b.y);
      ctx.stroke();
    }
  }
}
function queuePenSegment(page: number, a: Pt, b: Pt, pa: number, pb: number, color: string, thickness: number) {
  penPending.push({ page, a, b, pa, pb, color, thickness });
  if (!penRaf) penRaf = requestAnimationFrame(flushPenPending);
}
function flushHlPending() {
  hlRaf = 0;
  if (!hlPending.length) return;
  const byPage = new Map<number, typeof hlPending>();
  for (const it of hlPending) {
    if (!byPage.has(it.page)) byPage.set(it.page, []);
    byPage.get(it.page)!.push(it);
  }
  hlPending = [];
  for (const [page, segs] of byPage) {
    const ctx = getInkContext(page);
    if (!ctx) continue;
    // batch fillStyle if all same (typical: single color/thickness per stroke)
    let lastColor = '';
    let lastThickness = -1;
    for (const it of segs) {
      if (it.color !== lastColor || it.thickness !== lastThickness) {
        ctx.fillStyle = it.color;
        ctx.globalAlpha = 0.38;
        ctx.globalCompositeOperation = 'source-over';
        lastColor = it.color;
        lastThickness = it.thickness;
      }
      const left = Math.min(it.x1, it.x2);
      const w = Math.abs(it.x2 - it.x1);
      if (w >= 0.2) ctx.fillRect(left, it.y - it.thickness / 2, w, it.thickness);
    }
  }
  // reset global state after batch
  for (const ctx of inkCtxCache.values()) {
    ctx.globalAlpha = 1;
    ctx.globalCompositeOperation = 'source-over';
  }
}
function queueHlSegment(page: number, y: number, x1: number, x2: number, color: string, thickness: number) {
  hlPending.push({ page, y, x1, x2, color, thickness });
  if (!hlRaf) hlRaf = requestAnimationFrame(flushHlPending);
}
function flushAllPendingSync() {
  if (penRaf) { cancelAnimationFrame(penRaf); penRaf = 0; flushPenPending(); }
  if (hlRaf) { cancelAnimationFrame(hlRaf); hlRaf = 0; flushHlPending(); }
}

async function loadDocument() {
  loading.value = true;
  loadError.value = null;
  try {
    const task = pdfjsLib.getDocument(props.pdfUrl);
    pdfDoc = await task.promise;

    const entries: PageEntry[] = [];
    for (let i = 1; i <= pdfDoc.numPages; i++) {
      const page = await pdfDoc.getPage(i);
      const vp = page.getViewport({ scale: 1 });
      entries.push({ num: i, baseW: vp.width, baseH: vp.height, rendered: false, rendering: false });
    }
    pages.value = entries;

    await nextTick();
    setupObserver();
    fitWidth();
    // must size ink canvases after zoom determined
    await nextTick();
    resizeAllInkCanvases();
    loading.value = false;
    scrollToPage(1, 'instant');

    if (props.initialAnnotations?.length) {
      annotations.value = props.initialAnnotations.map((a) => ({ ...a, __k: `k${keyCounter++}` }));
      rebuildAnnIndex();
      await nextTick();
      redrawAllInk();
    }
  } catch (err) {
    loading.value = false;
    loadError.value = err instanceof Error ? err.message : 'Failed to load document.';
  }
}

function setupObserver() {
  observer?.disconnect();
  observer = new IntersectionObserver(
    (entriesObs) => {
      for (const o of entriesObs) {
        if (o.isIntersecting) {
          const num = Number((o.target as HTMLElement).dataset.page);
          const entry = pages.value.find((p) => p.num === num);
          if (entry) void renderPage(entry);
        }
      }
    },
    { root: scrollerRef.value, rootMargin: '600px 0px' }
  );
  scrollerRef.value?.querySelectorAll('[data-page]').forEach((el) => observer!.observe(el));
}

async function renderPage(p: PageEntry) {
  if (!pdfDoc || p.rendered || p.rendering) return;
  p.rendering = true;
  try {
    const page = await pdfDoc.getPage(p.num);
    const vp = page.getViewport({ scale: zoom.value });
    const canvas = pdfCanvasMap.get(p.num);
    if (!canvas) {
      p.rendering = false;
      return;
    }
    const ctx = canvas.getContext('2d', { alpha: false, desynchronized: true } as CanvasRenderingContext2DSettings) ?? canvas.getContext('2d');
    if (!ctx) {
      p.rendering = false;
      return;
    }
    const dpr = effectivePdfDpr();
    canvas.width = Math.floor(vp.width * dpr);
    canvas.height = Math.floor(vp.height * dpr);
    canvas.style.aspectRatio = `${vp.width} / ${vp.height}`;
    await page.render({
      canvasContext: ctx as CanvasRenderingContext2D,
      viewport: vp,
      transform: dpr !== 1 ? [dpr, 0, 0, dpr, 0, 0] : undefined,
    }).promise;
    p.rendered = true;
    setupInkCanvas(p.num);
    redrawInkPage(p.num);
    // Render text layer for Xodo-style text selection
    void renderTextLayer(p.num);
  } finally {
    p.rendering = false;
  }
}

let rerenderTimer: ReturnType<typeof setTimeout> | undefined;
let zoomRaf = 0;
let _isPinching = false;
watch(zoom, () => {
  if (_isPinching) {
    // Cheap CSS-only update during pinch: only update visible canvases
    const visible = getVisiblePages();
    for (const p of pages.value) {
      if (!visible.has(p.num)) continue;
      const c = inkCanvasMap.get(p.num);
      const pc = pdfCanvasMap.get(p.num);
      if (c) { c.style.width = `${p.baseW * zoom.value}px`; c.style.height = `${p.baseH * zoom.value}px`; }
      if (pc) { pc.style.width = `${p.baseW * zoom.value}px`; pc.style.height = `${p.baseH * zoom.value}px`; }
    }
    return;
  }
  // Invalidate rendered state immediately so scrolling / observer knows pages need crisp re-render at new zoom
  for (const p of pages.value) p.rendered = false;

  // Throttle ink resize+redraw to next frame – only visible pages
  if (zoomRaf) cancelAnimationFrame(zoomRaf);
  zoomRaf = requestAnimationFrame(() => {
    zoomRaf = 0;
    resizeAllInkCanvases();
    redrawVisibleInk();
  });
  clearTimeout(rerenderTimer);
  rerenderTimer = setTimeout(() => {
    const visible = getVisiblePages();
    for (const p of pages.value) {
      if (visible.has(p.num)) void renderPage(p);
    }
    resizeAllInkCanvases();
    redrawVisibleInk();
    // Re-render text layers at new zoom for correct text positioning
    updateTextLayersForZoom();
  }, 60);
});

// Deep watcher removed – was causing full redrawAllInk() on every nested property change.
// Instead, rebuildAnnIndex() + targeted redraws are called at each mutation point.

// Support async fetch of saved annotations after PDF already loaded (Review.vue fetches after mount)
watch(() => props.initialAnnotations, async (val) => {
  if (!val || !val.length) return;
  // avoid overwriting unsaved local work – only hydrate if we have no local strokes yet
  if (annotations.value.length === 0) {
    annotations.value = val.map((a) => ({ ...a, __k: `k${keyCounter++}` }));
    rebuildAnnIndex();
    await nextTick();
    redrawAllInk();
  }
}, { deep: true });

function fitWidth() {
  const scroller = scrollerRef.value;
  if (!scroller || !pages.value.length) return;
  const maxBase = Math.max(...pages.value.map((p) => p.baseW));
  const target = scroller.clientWidth - 32;
  zoom.value = Math.min(ZOOM_MAX, Math.max(ZOOM_MIN, +(target / maxBase).toFixed(3)));
  userZoomed.value = false;
  nextTick(() => {
    resizeAllInkCanvases();
    redrawVisibleInk();
  });
}

function resetFit() {
  fitWidth();
  userZoomed.value = false;
}

function zoomIn() {
  userZoomed.value = true;
  popoverFor.value = null;
  setZoom(zoom.value * 1.2, null);
}

function zoomOut() {
  userZoomed.value = true;
  popoverFor.value = null;
  setZoom(zoom.value / 1.2, null);
}

function setZoom(next: number, focal: Pt | null) {
  const clamped = Math.min(ZOOM_MAX, Math.max(ZOOM_MIN, next));
  const scroller = scrollerRef.value;
  if (!scroller) {
    zoom.value = clamped;
    return;
  }
  const f = focal ?? {
    x: scroller.clientWidth / 2,
    y: scroller.clientHeight / 2,
  };
  const cx = scroller.scrollLeft + f.x;
  const cy = scroller.scrollTop + f.y;
  const k = clamped / zoom.value;
  zoom.value = clamped;
  nextTick(() => {
    scroller.scrollLeft = cx * k - f.x;
    scroller.scrollTop = cy * k - f.y;
    resizeAllInkCanvases();
    redrawVisibleInk();
  });
}

function onWheel(e: WheelEvent) {
  cancelFling();
  if (e.ctrlKey || e.metaKey) {
    e.preventDefault();
    userZoomed.value = true;
    const rect = scrollerRef.value!.getBoundingClientRect();
    setZoom(
      zoom.value * (e.deltaY < 0 ? 1.08 : 1 / 1.08),
      { x: e.clientX - rect.left, y: e.clientY - rect.top }
    );
  }
}

function goToPage(n: number) {
  if (n < 1 || n > pages.value.length) return;
  scrollToPage(n);
}

function scrollToPage(n: number, behavior: ScrollBehavior = 'smooth') {
  cancelFling();
  const el = scrollerRef.value?.querySelector(`[data-page="${n}"]`) as HTMLElement | null;
  if (el && scrollerRef.value) {
    scrollerRef.value.scrollTo({ top: el.offsetTop - 12, behavior });
  }
}

let scrollRaf = 0;
function onScroll() {
  if (scrollRaf) return;
  scrollRaf = requestAnimationFrame(() => {
    scrollRaf = 0;
    const scroller = scrollerRef.value;
    if (!scroller) return;
    const mid = scroller.scrollTop + scroller.clientHeight * 0.35;
    let cur = 1;
    for (const p of pages.value) {
      const el = scroller.querySelector(`[data-page="${p.num}"]`) as HTMLElement | null;
      if (el && el.offsetTop <= mid) cur = p.num;
    }
    currentPage.value = cur;
    // Redraw ink on pages that scrolled into view but have stale ink (wrong zoom)
    const visible = getVisiblePages();
    for (const num of visible) {
      const prevZoom = lastInkZoom.get(num);
      if (prevZoom === undefined || Math.abs(prevZoom - zoom.value) > 0.001) {
        setupInkCanvas(num);
        redrawInkPage(num);
      }
    }
  });
}

/* ---------------- Pointer input: pen/mouse draw, touch pan & pinch ---------------- */

const activePointers = new Map<number, { x: number; y: number; type: string }>();
let panLast: { x: number; y: number } | null = null;
let pinchStart: { dist: number; zoom: number; scrollLeft: number; scrollTop: number; fx: number; fy: number } | null = null;
let tapCandidate: { x: number; y: number; t: number } | null = null;
let eraseActive = false;
let pageRectCache = new Map<number, DOMRect>();
let flingRaf = 0;
const flingVelocity = { x: 0, y: 0 };
let lastPanTime = 0;
const FLING_STOP = 0.02;

// live stroke – plain variables (no Vue reactivity) for zero-overhead ink
let liveStroke: Stroke | null = null;
let liveStrokeCtx: CanvasRenderingContext2D | null = null;
let liveStrokeColor = '#000';
let liveStrokeThickness = 3;
let liveStrokeIsHl = false;

function cancelFling() {
  if (flingRaf) {
    cancelAnimationFrame(flingRaf);
    flingRaf = 0;
  }
  flingVelocity.x = 0;
  flingVelocity.y = 0;
}

function startFling() {
  cancelFling();
  if (Math.abs(flingVelocity.x) < FLING_STOP && Math.abs(flingVelocity.y) < FLING_STOP) return;
  const scroller = scrollerRef.value;
  if (!scroller) return;
  let last = performance.now();
  const step = (now: number) => {
    const dt = Math.min(64, Math.max(1, now - last));
    last = now;
    const sc = scrollerRef.value;
    if (!sc) return;
    const maxTop = sc.scrollHeight - sc.clientHeight;
    const maxLeft = sc.scrollWidth - sc.clientWidth;
    if ((sc.scrollTop <= 0 && flingVelocity.y > 0) || (sc.scrollTop >= maxTop && flingVelocity.y < 0)) flingVelocity.y = 0;
    if ((sc.scrollLeft <= 0 && flingVelocity.x > 0) || (sc.scrollLeft >= maxLeft && flingVelocity.x < 0)) flingVelocity.x = 0;
    if (flingVelocity.y !== 0) sc.scrollTop += flingVelocity.y * dt;
    if (flingVelocity.x !== 0) sc.scrollLeft += flingVelocity.x * dt;
    const decay = Math.pow(0.94, dt / 16.7);
    flingVelocity.x *= decay;
    flingVelocity.y *= decay;
    if (Math.abs(flingVelocity.x) < FLING_STOP && Math.abs(flingVelocity.y) < FLING_STOP) {
      flingRaf = 0;
      return;
    }
    flingRaf = requestAnimationFrame(step);
  };
  flingRaf = requestAnimationFrame(step);
}

function cachePageRects() {
  pageRectCache.clear();
  const scroller = scrollerRef.value;
  if (!scroller) return;
  for (const p of pages.value) {
    const el = scroller.querySelector(`[data-page="${p.num}"]`) as HTMLElement | null;
    if (el) pageRectCache.set(p.num, el.getBoundingClientRect());
  }
}
function toPdfPoint(e: PointerEvent): { page: number; pt: Pt } | null {
  const scroller = scrollerRef.value;
  // fast path via closest if target is inside a page (covers canvas)
  const pageEl = (e.target as HTMLElement)?.closest?.('[data-page]') as HTMLElement | null;
  if (pageEl) {
    const rect = pageEl.getBoundingClientRect();
    const num = Number(pageEl.dataset.page);
    if (!Number.isNaN(num)) {
      return {
        page: num,
        pt: {
          x: (e.clientX - rect.left) / zoom.value,
          y: (e.clientY - rect.top) / zoom.value,
        },
      };
    }
  }
  // fallback: hit-test by coordinates (handles pointer capture)
  if (scroller) {
    if (pageRectCache.size) {
      for (const [num, rect] of pageRectCache) {
        if (e.clientX >= rect.left && e.clientX <= rect.right && e.clientY >= rect.top && e.clientY <= rect.bottom) {
          return { page: num, pt: { x: (e.clientX - rect.left) / zoom.value, y: (e.clientY - rect.top) / zoom.value } };
        }
      }
    } else {
      for (const p of pages.value) {
        const el = scroller.querySelector(`[data-page="${p.num}"]`) as HTMLElement | null;
        if (!el) continue;
        const rect = el.getBoundingClientRect();
        if (e.clientX >= rect.left && e.clientX <= rect.right && e.clientY >= rect.top && e.clientY <= rect.bottom) {
          return {
            page: p.num,
            pt: {
              x: (e.clientX - rect.left) / zoom.value,
              y: (e.clientY - rect.top) / zoom.value,
            },
          };
        }
      }
    }
  }
  return null;
}

function onPointerDown(e: PointerEvent) {
  if (loading.value || loadError.value) return;
  closePopoverIfOutside(e);
  cancelFling();
  activePointers.set(e.pointerId, { x: e.clientX, y: e.clientY, type: e.pointerType });

  if (props.editable === false) {
    if (activePointers.size === 2) startPinch();
    else if (e.pointerType === 'touch') {
      tapCandidate = { x: e.clientX, y: e.clientY, t: performance.now() };
      panLast = { x: e.clientX, y: e.clientY };
      lastPanTime = performance.now();
      flingVelocity.x = 0;
      flingVelocity.y = 0;
    }
    return;
  }

  if (activePointers.size === 2) {
    cancelCurrentStroke();
    startPinch();
    return;
  }

  // texthl mode: let native text selection work, don't capture pointer for ink
  if (activeTool.value === 'texthl') return;

  const isTouch = e.pointerType === 'touch';

  if (activeTool.value === 'hand') {
    if (activePointers.size === 2) { startPinch(); return; }
    tapCandidate = { x: e.clientX, y: e.clientY, t: performance.now() };
    panLast = { x: e.clientX, y: e.clientY };
    lastPanTime = performance.now();
    flingVelocity.x = 0;
    flingVelocity.y = 0;
    return;
  }

  if (activeTool.value === 'eraser') {
    const hit = toPdfPoint(e);
    if (hit) {
      eraseActive = true;
      eraseTouched.clear();
      eraseTouchedPages.clear();
      descendantToRoot.clear();
      eraseAt(hit.page, hit.pt);
      eraserFeedback.value = hit;
      redrawInkPage(hit.page);
      tapCandidate = null;
      panLast = null;
      cachePageRects();
      try { (e.target as Element)?.setPointerCapture?.(e.pointerId); } catch {}
      e.preventDefault?.();
    } else if (isTouch) {
      tapCandidate = { x: e.clientX, y: e.clientY, t: performance.now() };
      panLast = { x: e.clientX, y: e.clientY };
      lastPanTime = performance.now();
      flingVelocity.x = 0;
      flingVelocity.y = 0;
    }
    return;
  }

  // pen / highlighter / line: finger, stylus and mouse all draw
  const hit = toPdfPoint(e);
  if (!hit) return;

  tapCandidate = null;
  panLast = null;
  cachePageRects();
  try { (e.currentTarget as Element)?.setPointerCapture?.(e.pointerId); } catch {}
  // pointer capture on scroller so we keep getting moves even if leaving page
  try { scrollerRef.value?.setPointerCapture?.(e.pointerId); } catch {}
  try { (e.target as Element)?.setPointerCapture?.(e.pointerId); } catch {}

  const pressure = e.pressure && e.pressure > 0 ? e.pressure : 0.5;
  liveStrokeColor = activeTool.value === 'highlighter' ? hlColor.value : penColor.value;
  liveStrokeThickness = activeTool.value === 'highlighter' ? hlSize.value : penSize.value;
  liveStrokeIsHl = activeTool.value === 'highlighter';
  liveStroke = {
    page: hit.page,
    pts: [hit.pt],
    pressures: [pressure],
  };
  const ctx = getInkContext(hit.page);
  liveStrokeCtx = ctx;
  if (ctx) {
    setupInkCanvas(hit.page);
    // pen gets immediate dot feedback for real writing feel; highlighter defers to rectangular band on move
    // (highlighter tap without move will be drawn on pointerUp as small band to avoid double multiply)
    if (!liveStrokeIsHl) {
      const c = getInkContext(hit.page);
      if (c) drawLiveDot(c, hit.pt, pressure, liveStrokeColor, liveStrokeThickness, false);
    }
  }
  e.preventDefault?.();
}

function onPointerMove(e: PointerEvent) {
  if (!activePointers.has(e.pointerId)) return;
  activePointers.set(e.pointerId, { x: e.clientX, y: e.clientY, type: e.pointerType });

  if (pinchStart && activePointers.size >= 2) {
    e.preventDefault?.();
    updatePinch();
    return;
  }

  if (activeTool.value === 'eraser' && eraseActive) {
    e.preventDefault?.();
    const hit = toPdfPoint(e);
    if (hit) {
      eraseAt(hit.page, hit.pt);
      eraserFeedback.value = hit;
      redrawInkPage(hit.page);
    }
    return;
  }

  const s = liveStroke;
  if (s && liveStrokeCtx) {
    e.preventDefault?.();
    const coalesced: PointerEvent[] = (e as unknown as { getCoalescedEvents?: () => PointerEvent[] }).getCoalescedEvents?.() ?? [e];
    // also use predicted events for ultra-low latency (draw translucent trail that gets overwritten)
    // we ignore predicted for now to avoid ghosting; coalesced is enough for 120Hz
    for (const ce of coalesced) {
      const hit = toPdfPoint(ce as unknown as PointerEvent);
      if (!hit || hit.page !== s.page) continue;

      if (liveStrokeIsHl) {
        const last = s.pts[s.pts.length - 1];
        const minDistScreen = isLowEndDevice() ? 1.4 : 0.85;
        const minDist = minDistScreen / zoom.value;
        const dx = hit.pt.x - last.x;
        const dy = hit.pt.y - last.y;
        if (dx * dx + dy * dy < minDist * minDist) continue;
        queueHlSegment(s.page, hit.pt.y, last.x, hit.pt.x, liveStrokeColor, liveStrokeThickness);
        s.pts.push(hit.pt);
        s.pressures.push(0.5);
        continue;
      }

      if (isStraightTool(activeTool.value)) {
        let pt = hit.pt;
        if (activeTool.value === 'line' && (ce as PointerEvent).shiftKey) {
          const start = s.pts[0];
          const dx = pt.x - start.x;
          const dy = pt.y - start.y;
          const dist = Math.hypot(dx, dy);
          if (dist > 1) {
            let angle = Math.atan2(dy, dx);
            const snap = Math.PI / 4;
            angle = Math.round(angle / snap) * snap;
            pt = { x: start.x + Math.cos(angle) * dist, y: start.y + Math.sin(angle) * dist };
          }
        }
        const pressure = (ce as PointerEvent).pressure && (ce as PointerEvent).pressure > 0 ? (ce as PointerEvent).pressure : 0.5;
        if (s.pts.length === 1) { s.pts.push(pt); s.pressures.push(pressure); }
        else { s.pts[1] = pt; s.pressures[1] = pressure; }
        // line preview: redraw page + draw rubber band
        const ctx = getInkContext(s.page);
        if (!ctx) continue;
        redrawInkPage(s.page);
        ctx.save();
        ctx.strokeStyle = liveStrokeColor;
        ctx.lineWidth = liveStrokeThickness;
        ctx.lineCap = 'round';
        ctx.lineJoin = 'round';
        ctx.globalAlpha = 1;
        ctx.beginPath();
        ctx.moveTo(s.pts[0].x, s.pts[0].y);
        ctx.lineTo(s.pts[1].x, s.pts[1].y);
        ctx.stroke();
        ctx.restore();
        continue;
      }

      const last = s.pts[s.pts.length - 1];
      // Adaptive screen-pixel threshold: keep ~0.8-1.4px on screen, not PDF. Prevents 300+ draws/sec at zoom=4
      const minDistScreen = isLowEndDevice() ? 1.4 : 0.85;
      const minDist = minDistScreen / zoom.value;
      const dx = hit.pt.x - last.x;
      const dy = hit.pt.y - last.y;
      if (dx * dx + dy * dy < minDist * minDist) continue;
      const pressure = (ce as PointerEvent).pressure && (ce as PointerEvent).pressure > 0 ? (ce as PointerEvent).pressure : 0.5;
      // Queue for RAF batch – <1ms enqueue, no full redraw, smooth on low-res
      queuePenSegment(s.page, last, hit.pt, s.pressures[s.pressures.length - 1], pressure, liveStrokeColor, liveStrokeThickness);
      s.pts.push(hit.pt);
      s.pressures.push(pressure);
    }
    return;
  }

  if (panLast) {
    if (activeTool.value !== 'hand' && e.pointerType !== 'touch') return;
    e.preventDefault?.();
    const scroller = scrollerRef.value;
    if (scroller) {
      scroller.scrollLeft -= e.clientX - panLast.x;
      scroller.scrollTop -= e.clientY - panLast.y;
    }
    const now = performance.now();
    const dt = Math.max(1, now - lastPanTime);
    const instantVx = -(e.clientX - panLast.x) / dt;
    const instantVy = -(e.clientY - panLast.y) / dt;
    flingVelocity.x = 0.6 * instantVx + 0.4 * flingVelocity.x;
    flingVelocity.y = 0.6 * instantVy + 0.4 * flingVelocity.y;
    lastPanTime = now;
    panLast = { x: e.clientX, y: e.clientY };
    if (tapCandidate) {
      const dx = e.clientX - tapCandidate.x;
      const dy = e.clientY - tapCandidate.y;
      if (dx * dx + dy * dy > 36) tapCandidate = null;
    }
    return;
  }
}

function onPointerUp(e: PointerEvent) {
  activePointers.delete(e.pointerId);
  try { (e.target as Element)?.releasePointerCapture?.(e.pointerId); } catch {}
  try { scrollerRef.value?.releasePointerCapture?.(e.pointerId); } catch {}

  if (pinchStart && activePointers.size < 2) {
    pinchStart = null;
    _isPinching = false;
    pageRectCache.clear();
    // Pinch ended – now do proper backing-store resize that was skipped during pinch
    resizeAllInkCanvases();
    redrawVisibleInk();
    if (activePointers.size === 0) panLast = null;
    else if (activePointers.size === 1) {
      const remaining = [...activePointers.values()][0];
      const keepPan = remaining.type === 'touch' || activeTool.value === 'hand';
      panLast = keepPan ? { x: remaining.x, y: remaining.y } : null;
      lastPanTime = performance.now();
    }
    return;
  }

  if (eraseActive) {
    if (eraseTouched.size > 0) {
      const pairs = [...eraseTouched.values()].map(({ index, before, after }) => ({
        index,
        before,
        after: after.filter((a) => a !== before),
      }));
      undoStack.value.push({ kind: 'replace', pairs });
      redoStack.value = [];
      emit('dirty');
      // Redraw only pages that were touched during erase
      for (const pg of eraseTouchedPages) redrawInkPage(pg);
    }
    eraseActive = false;
    eraseTouched.clear();
    descendantToRoot.clear();
    eraserFeedback.value = null;
    pageRectCache.clear();
    return;
  }

  const s = liveStroke;
  if (s) {
    const page = s.page;
    const isLine = activeTool.value === 'line';
    const isHl = activeTool.value === 'highlighter';
    // Flush batched ink synchronously so canvas is complete before commit (critical for low-res)
    if (penRaf) { cancelAnimationFrame(penRaf); penRaf = 0; flushPenPending(); }
    if (isHl && hlRaf) {
      cancelAnimationFrame(hlRaf);
      hlRaf = 0;
      flushHlPending();
    } else if (hlRaf) { cancelAnimationFrame(hlRaf); hlRaf = 0; flushHlPending(); }
    liveStroke = null;
    liveStrokeCtx = null;
    pageRectCache.clear();

    if (s.pts.length > 1) {
      // snap very small strokes (tap) are dots, not lines
      if (isLine && s.pts.length === 2) {
        const dx = s.pts[1].x - s.pts[0].x;
        const dy = s.pts[1].y - s.pts[0].y;
        if (dx * dx + dy * dy < 0.5) {
          redrawInkPage(page);
          panLast = null;
          tapCandidate = null;
          return;
        }
      }
      const ptsForStore: Pt[] = s.pts;
      const ann: Ann = {
        __k: `k${keyCounter++}`,
        page_number: s.page,
        x: Math.round(ptsForStore[0].x * 100) / 100,
        y: Math.round(ptsForStore[0].y * 100) / 100,
        width: null,
        height: null,
        stroke_points: ptsForStore.map((p) => ({ x: Math.round(p.x * 100) / 100, y: Math.round(p.y * 100) / 100 })),
        pressure: isHl ? null : (s.pressures.some((p) => p !== 0.5) ? s.pressures.map((p) => Math.round(p * 100) / 100) : null),
        color: isHl ? hlColor.value : penColor.value,
        thickness: isHl ? hlSize.value : penSize.value,
        annotation_type: isLine ? 'pen' : (activeTool.value as 'pen' | 'highlighter'),
      };
      annotations.value.push(ann);
      rebuildAnnIndex();
      undoStack.value.push({ kind: 'add', ann });
      redoStack.value = [];
      emit('dirty');
      // Full redraw so the annotation is rendered through the offscreen HL compositing path
      redrawInkPage(page);
    } else {
      // single-point: pen tap already drawn on down; highlighter tap needs deferred rectangular band
      if (s.pts.length === 1) {
        const isHlInner = activeTool.value === 'highlighter';
        if (isHlInner) {
          // Drawing handled by redrawInkPage after push below
        }
        const ann: Ann = {
          __k: `k${keyCounter++}`,
          page_number: s.page,
          x: Math.round(s.pts[0].x * 100) / 100,
          y: Math.round(s.pts[0].y * 100) / 100,
          width: null,
          height: null,
          stroke_points: isHl ? [
            { x: Math.round((s.pts[0].x - hlSize.value * 0.3) * 100) / 100, y: Math.round(s.pts[0].y * 100) / 100 },
            { x: Math.round((s.pts[0].x + hlSize.value * 0.3) * 100) / 100, y: Math.round(s.pts[0].y * 100) / 100 },
          ] : [{ x: Math.round(s.pts[0].x * 100) / 100, y: Math.round(s.pts[0].y * 100) / 100 }],
          pressure: null,
          color: isHl ? hlColor.value : penColor.value,
          thickness: isHl ? hlSize.value : penSize.value,
          annotation_type: activeTool.value as 'pen' | 'highlighter',
        };


        annotations.value.push(ann);
        rebuildAnnIndex();
        undoStack.value.push({ kind: 'add', ann });
        redoStack.value = [];
        emit('dirty');
        redrawInkPage(page);
      } else {
        redrawInkPage(page);
      }
    }
    panLast = null;
    tapCandidate = null;
    return;
  }

  // touch tap toggles toolbar, pan end triggers fling; also allow hand tool drag end
  const isPanPointer = e.pointerType === 'touch' || activeTool.value === 'hand';
  if (isPanPointer) {
    if (tapCandidate) {
      const dt = performance.now() - tapCandidate.t;
      if (dt < 300) toggleToolbar();
      tapCandidate = null;
      panLast = null;
      return;
    }
    if (panLast) {
      panLast = null;
      startFling();
      return;
    }
  }

  panLast = null;
  pageRectCache.clear();
}

function onPointerCancel(e: PointerEvent) {
  activePointers.delete(e.pointerId);
  cancelCurrentStroke();
  if (pinchStart && activePointers.size < 2) { pinchStart = null; _isPinching = false; resizeAllInkCanvases(); redrawVisibleInk(); }
  eraseActive = false;
  eraseTouched.clear();
  descendantToRoot.clear();
  eraserFeedback.value = null;
  panLast = null;
  tapCandidate = null;
  pageRectCache.clear();
}

function startPinch() {
  cancelFling();
  const scroller = scrollerRef.value;
  const pts = [...activePointers.values()];
  if (!scroller || pts.length < 2) return;
  const rect = scroller.getBoundingClientRect();
  const [a, b] = pts;
  const fx = (a.x + b.x) / 2 - rect.left;
  const fy = (a.y + b.y) / 2 - rect.top;
  pinchStart = {
    dist: Math.hypot(a.x - b.x, a.y - b.y),
    zoom: zoom.value,
    scrollLeft: scroller.scrollLeft,
    scrollTop: scroller.scrollTop,
    fx,
    fy,
  };
  _isPinching = true;
  userZoomed.value = true;
  popoverFor.value = null;
}

function updatePinch() {
  const pts = [...activePointers.values()];
  if (!pinchStart || pts.length < 2) return;
  const [a, b] = pts;
  const dist = Math.hypot(a.x - b.x, a.y - b.y);
  if (pinchStart.dist <= 0) return;
  const scroller = scrollerRef.value;
  if (!scroller) return;
  const rect = scroller.getBoundingClientRect();
  const fx = (a.x + b.x) / 2 - rect.left;
  const fy = (a.y + b.y) / 2 - rect.top;
  const nextZoom = Math.min(ZOOM_MAX, Math.max(ZOOM_MIN, pinchStart.zoom * (dist / pinchStart.dist)));
  const k = nextZoom / pinchStart.zoom;
  zoom.value = nextZoom;
  nextTick(() => {
    scroller.scrollLeft = (pinchStart!.scrollLeft + pinchStart!.fx) * k - fx;
    scroller.scrollTop = (pinchStart!.scrollTop + pinchStart!.fy) * k - fy;
  });
}

function cancelCurrentStroke() {
  if (penRaf) { cancelAnimationFrame(penRaf); penRaf = 0; penPending = []; }
  if (hlRaf) { cancelAnimationFrame(hlRaf); hlRaf = 0; hlPending = []; }
  if (liveStroke) {
    const pg = liveStroke.page;
    liveStroke = null;
    liveStrokeCtx = null;
    redrawInkPage(pg);
  }
}

function eraseAt(page: number, pt: Pt) {
  const r = eraserRadius.value;
  const next: Ann[] = [];
  for (let i = 0; i < annotations.value.length; i++) {
    const ann = annotations.value[i];
    if (ann.page_number !== page || !strokeIntersectsCircle(ann.stroke_points, pt, r)) {
      next.push(ann);
      continue;
    }

    eraseTouchedPages.add(page);

    let entry = eraseTouched.get(ann);
    if (!entry) {
      const rootEntry = findRootEntry(ann);
      if (rootEntry) {
        entry = rootEntry;
      } else {
        entry = { index: i, before: ann, after: [ann] };
        eraseTouched.set(ann, entry);
      }
    }
    eraseTouched.set(ann, entry);

    const subs = splitStroke(ann.stroke_points, pt, r);
    entry.after = entry.after.filter((a) => a !== ann);

    if (subs.length === 0) {
      continue;
    }

    const newSubs: Ann[] = subs.map((s) => ({
      ...ann,
      __k: `k${keyCounter++}`,
      stroke_points: s,
      x: Math.round(s[0].x * 100) / 100,
      y: Math.round(s[0].y * 100) / 100,
    }));
    for (const s of newSubs) {
      descendantToRoot.set(s, entry);
      entry.after.push(s);
      next.push(s);
    }
  }
  annotations.value = next;
  rebuildAnnIndex();
}

function splitStroke(pts: Pt[], c: Pt, r: number): Pt[][] {
  const inside = (p: Pt) => dist2(p, c) <= r * r;
  if (pts.length === 0) return [];

  const runs: Pt[][] = [];
  let cur: Pt[] = [];
  const flush = () => {
    if (cur.length >= 2) runs.push(cur);
    cur = [];
  };

  let prevInside = inside(pts[0]);
  if (!prevInside) cur.push(pts[0]);

  for (let i = 1; i < pts.length; i++) {
    const a = pts[i - 1];
    const b = pts[i];
    const bInside = inside(b);

    if (bInside !== prevInside) {
      let lo = 0;
      let hi = 1;
      for (let k = 0; k < 14; k++) {
        const m = (lo + hi) / 2;
        const pm = { x: a.x + (b.x - a.x) * m, y: a.y + (b.y - a.y) * m };
        if (inside(pm) === prevInside) lo = m;
        else hi = m;
      }
      const tm = (lo + hi) / 2;
      const pm = { x: a.x + (b.x - a.x) * tm, y: a.y + (b.y - a.y) * tm };

      if (prevInside) {
        flush();
        cur.push(pm);
      } else {
        cur.push(pm);
        flush();
      }
      prevInside = bInside;
    }

    if (!inside(b)) cur.push(b);
  }
  flush();

  return runs;
}

const eraseTouched = new Map<Ann, { index: number; before: Ann; after: Ann[] }>();
const descendantToRoot = new Map<Ann, { index: number; before: Ann; after: Ann[] }>();
const eraseTouchedPages = new Set<number>();

function findRootEntry(obj: Ann) {
  return descendantToRoot.get(obj) ?? null;
}

function strokeIntersectsCircle(pts: Pt[], c: Pt, r: number): boolean {
  if (pts.length === 1) return dist2(pts[0], c) <= r * r;
  for (let i = 1; i < pts.length; i++) {
    if (segDist2(pts[i - 1], pts[i], c) <= r * r) return true;
  }
  return false;
}

function dist2(a: Pt, b: Pt) {
  return (a.x - b.x) ** 2 + (a.y - b.y) ** 2;
}

function segDist2(a: Pt, b: Pt, p: Pt) {
  const abx = b.x - a.x;
  const aby = b.y - a.y;
  const apx = p.x - a.x;
  const apy = p.y - a.y;
  const lenSq = abx * abx + aby * aby;
  let t = lenSq > 0 ? (apx * abx + apy * aby) / lenSq : 0;
  t = Math.max(0, Math.min(1, t));
  return dist2({ x: a.x + t * abx, y: a.y + t * aby }, p);
}

/* ---------------- History ---------------- */

function undo() {
  const action = undoStack.value.pop();

  if (!action) return;
  const affectedPages = new Set<number>();
  if (action.kind === 'add') {
    affectedPages.add(action.ann.page_number);
    annotations.value = annotations.value.filter((a) => a !== action.ann);
  } else if (action.kind === 'remove') {
    for (const a of action.anns) affectedPages.add(a.page_number);
    annotations.value.push(...action.anns);
  } else {
    for (const p of action.pairs) {
      affectedPages.add(p.before.page_number);
      for (const a of p.after) affectedPages.add(a.page_number);
    }
    const afterSet = new Set(action.pairs.flatMap((p) => p.after));
    let arr = annotations.value.filter((a) => !afterSet.has(a));
    for (const { index, before } of [...action.pairs].sort((x, y) => x.index - y.index)) {
      arr.splice(Math.min(index, arr.length), 0, before);
    }
    annotations.value = arr;
  }
  rebuildAnnIndex();
  redoStack.value.push(action);
  nextTick(() => {
    for (const pg of affectedPages) redrawInkPage(pg);
  });
  emit('dirty');
}

function redo() {
  const action = redoStack.value.pop();
  if (!action) return;
  const affectedPages = new Set<number>();
  if (action.kind === 'add') {
    affectedPages.add(action.ann.page_number);
    annotations.value.push(action.ann);
  } else if (action.kind === 'remove') {
    for (const a of action.anns) affectedPages.add(a.page_number);
    const keys = new Set(action.anns.map((a) => a.__k));
    annotations.value = annotations.value.filter((a) => !keys.has(a.__k));
  } else {
    for (const p of action.pairs) {
      affectedPages.add(p.before.page_number);
      for (const a of p.after) affectedPages.add(a.page_number);
    }
    const beforeSet = new Set(action.pairs.map((p) => p.before));
    let arr = annotations.value.filter((a) => !beforeSet.has(a));
    const inserts: { index: number; ann: Ann }[] = [];
    for (const p of action.pairs) {
      p.after.forEach((ann, j) => inserts.push({ index: p.index + j, ann }));
    }
    inserts.sort((m, n) => m.index - n.index);
    for (const it of inserts) {
      arr.splice(Math.min(it.index, arr.length), 0, it.ann);
    }
    annotations.value = arr;
  }
  rebuildAnnIndex();
  undoStack.value.push(action);
  nextTick(() => {
    for (const pg of affectedPages) redrawInkPage(pg);
  });
  emit('dirty');
}

function onKeydown(e: KeyboardEvent) {
  if ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === 'z') {
    e.preventDefault();
    if (e.shiftKey) redo();
    else undo();
  }
}

/* ---------------- Toolbar / fullscreen ---------------- */

function toggleToolbar() {
  toolbarVisible.value = !toolbarVisible.value;
  if (!toolbarVisible.value) popoverFor.value = null;
}

function closePopoverIfOutside(e: Event) {
  if (!popoverFor.value) return;
  const target = e.target as HTMLElement;
  if (!target.closest('.pointer-events-auto')) popoverFor.value = null;
}

function toggleFullscreen() {
  const el = wrapperRef.value;
  if (!el) return;
  if (document.fullscreenElement) {
    void document.exitFullscreen();
  } else if (el.requestFullscreen) {
    void el.requestFullscreen().catch(() => enterImmersiveFallback());
  } else {
    enterImmersiveFallback();
  }
}

function enterImmersiveFallback() {
  isImmersive.value = true;
}

function onFullscreenChange() {
  isFullscreen.value = Boolean(document.fullscreenElement);
  if (!isFullscreen.value) isImmersive.value = false;
  setTimeout(() => { fitWidth(); resizeAllInkCanvases(); redrawVisibleInk(); }, 120);
}

const resizeObserver = new ResizeObserver(() => {
  if (!userZoomed.value) fitWidth();
});

onMounted(async () => {
  const sc = scrollerRef.value;
  sc?.addEventListener('pointerdown', onPointerDown, { passive: false });
  window.addEventListener('pointermove', onPointerMove, { passive: false } as AddEventListenerOptions);
  window.addEventListener('pointerup', onPointerUp);
  window.addEventListener('pointercancel', onPointerCancel);
  window.addEventListener('keydown', onKeydown);
  document.addEventListener('fullscreenchange', onFullscreenChange);
  if (wrapperRef.value) resizeObserver.observe(wrapperRef.value);
  await loadDocument();
});

onBeforeUnmount(() => {
  const sc = scrollerRef.value;
  sc?.removeEventListener('pointerdown', onPointerDown);
  window.removeEventListener('pointermove', onPointerMove);
  window.removeEventListener('pointerup', onPointerUp);
  window.removeEventListener('pointercancel', onPointerCancel);
  window.removeEventListener('keydown', onKeydown);
  document.removeEventListener('fullscreenchange', onFullscreenChange);
  if (penRaf) cancelAnimationFrame(penRaf);
  if (hlRaf) cancelAnimationFrame(hlRaf);
  if (zoomRaf) cancelAnimationFrame(zoomRaf);
  resizeObserver.disconnect();
  observer?.disconnect();
  cancelFling();
  // Clean up text layers
  for (const tl of textLayerInstances.values()) tl.cancel();
  textLayerInstances = new Map();
  textLayerMap = new Map();
  void pdfDoc?.destroy();
  pdfCanvasMap = new Map();
  inkCanvasMap = new Map();
  inkCtxCache = new Map();
});

defineExpose({
  getAnnotations(): Annotation[] {
    return annotations.value.map((a) => {
      const copy: Record<string, unknown> = { ...a };
      delete copy.__k;
      return copy as unknown as Annotation;
    });
  },
  hasAnnotations(): boolean {
    return annotations.value.length > 0;
  },
});
</script>

<style scoped>
.tb-fade-enter-active,
.tb-fade-leave-active {
  transition: opacity 0.15s ease, transform 0.15s ease;
}
.tb-fade-enter-from,
.tb-fade-leave-to {
  opacity: 0;
  transform: translateY(8px);
}
.pop-enter-active,
.pop-leave-active {
  transition: opacity 0.12s ease, transform 0.12s ease;
}
.pop-enter-from,
.pop-leave-to {
  opacity: 0;
  transform: translate(-50%, 6px);
}
canvas {
  image-rendering: auto;
}
/* pdf.js textLayer: make text invisible but selectable */
.textLayer {
  position: absolute;
  text-align: initial;
  inset: 0;
  overflow: clip;
  opacity: 1;
  line-height: 1;
  -webkit-text-size-adjust: none;
     -moz-text-size-adjust: none;
          text-size-adjust: none;
}
.textLayer :is(span, br) {
  color: transparent;
  position: absolute;
  white-space: pre;
  cursor: text;
  transform-origin: 0% 0%;
}
.textLayer ::selection {
  background: rgba(0, 100, 255, 0.3);
}
</style>
