<template>
  <div class="inline-flex items-center rounded-md border border-current/20 overflow-hidden" role="group" aria-label="Text size">
    <button
      v-for="option in options"
      :key="option.value"
      @click="setTextSize(option.value)"
      :title="option.title"
      :aria-pressed="current === option.value"
      class="px-2 py-1 text-xs font-bold transition-colors"
      :class="current === option.value ? 'bg-primary-600 text-white' : 'hover:bg-black/10'"
    >
      {{ option.label }}
    </button>
  </div>
</template>

<script setup lang="ts">
import { onMounted, ref } from 'vue';

type Size = 'md' | 'lg' | 'xl';

const options = [
  { value: 'md' as Size, label: 'A', title: 'Normal text size' },
  { value: 'lg' as Size, label: 'A+', title: 'Large text' },
  { value: 'xl' as Size, label: 'A++', title: 'Extra large text' },
];

const current = ref<Size>('md');

function apply(size: Size) {
  const root = document.documentElement;
  root.classList.remove('text-size-lg', 'text-size-xl');
  if (size === 'lg') root.classList.add('text-size-lg');
  if (size === 'xl') root.classList.add('text-size-xl');
}

function setTextSize(size: Size) {
  current.value = size;
  apply(size);
  try {
    localStorage.setItem('sdr-text-size', size);
  } catch {
    /* private mode */
  }
}

onMounted(() => {
  let stored: string | null = null;
  try {
    stored = localStorage.getItem('sdr-text-size');
  } catch {
    stored = null;
  }
  if (stored === 'lg' || stored === 'xl') {
    current.value = stored;
    apply(stored);
  }
});
</script>
