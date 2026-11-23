<template>
  <Teleport to="body">
    <div v-if="show" class="fixed inset-0 z-[60] flex items-center justify-center p-4" role="dialog" aria-modal="true">
      <div class="absolute inset-0 bg-black/50" @click="$emit('cancel')"></div>
      <div class="relative bg-white rounded-lg shadow-2xl w-full max-w-md p-6">
        <div class="flex items-start gap-4">
          <span
            class="w-11 h-11 shrink-0 rounded-full grid place-items-center"
            :class="danger ? 'bg-red-100 text-red-600' : 'bg-primary-100 text-primary-600'"
          >
            <svg viewBox="0 0 24 24" width="22" height="22" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M12 9v4M12 17h.01"/><path d="M10.29 3.86L1.82 18a2 2 0 001.71 3h16.94a2 2 0 001.71-3L13.71 3.86a2 2 0 00-3.42 0z"/></svg>
          </span>
          <div class="min-w-0">
            <h2 class="text-base font-bold text-gov-800">{{ title }}</h2>
            <p class="text-sm text-gov-600 mt-1 leading-relaxed">{{ message }}</p>
          </div>
        </div>

        <div class="flex justify-end gap-3 mt-6">
          <button @click="$emit('cancel')" class="px-4 py-2 text-sm font-medium text-gov-700 hover:bg-gov-100 rounded-md" :disabled="busy">
            {{ cancelLabel }}
          </button>
          <button
            @click="$emit('confirm')"
            :disabled="busy"
            class="px-4 py-2 text-sm font-semibold text-white rounded-md disabled:opacity-50"
            :class="danger ? 'bg-red-600 hover:bg-red-700' : 'bg-primary-600 hover:bg-primary-700'"
          >
            {{ busy ? 'Working…' : confirmLabel }}
          </button>
        </div>
      </div>
    </div>
  </Teleport>
</template>

<script setup lang="ts">
const props = withDefaults(
  defineProps<{
    show: boolean;
    title: string;
    message: string;
    confirmLabel?: string;
    cancelLabel?: string;
    danger?: boolean;
    busy?: boolean;
  }>(),
  {
    confirmLabel: 'Confirm',
    cancelLabel: 'Cancel',
    danger: false,
    busy: false,
  }
);

defineEmits(['confirm', 'cancel']);

void props;
</script>
