<template>
  <div class="flex flex-col h-[100dvh] w-full overflow-hidden" style="background:#111827;">
    <!-- Slim header -->
    <header class="flex items-center gap-3 px-3 sm:px-4 h-14 shrink-0 border-b border-gov-700" style="background:#1f2937;">
      <Link
        :href="route('admin.inbox')"
        class="w-9 h-9 grid place-items-center rounded-full text-gov-200 hover:bg-gov-700 shrink-0"
        title="Back to Inbox"
      >
        <svg viewBox="0 0 24 24" width="20" height="20" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M19 12H5"/><path d="M12 19l-7-7 7-7"/></svg>
      </Link>

      <div class="min-w-0 flex-1">
        <h1 class="text-sm font-semibold text-white truncate leading-tight">{{ document.title }}</h1>
        <p class="text-[11px] text-gov-400 font-mono truncate">
          {{ document.document_number }}
          <span v-if="document.department"> · {{ document.department.name }}</span>
          <span v-if="document.category"> · {{ document.category.name }}</span>
        </p>
      </div>

      <span
        v-if="readOnly"
        class="hidden sm:inline text-[11px] text-gov-300 bg-white/5 border border-gov-600 rounded-full px-2.5 py-1"
      >Reviewed — read only</span>
      <span
        v-else-if="isDirty"
        class="hidden sm:inline text-[11px] text-amber-300 bg-amber-500/10 border border-amber-500/30 rounded-full px-2.5 py-1"
      >Unsaved annotations</span>

      <button
        v-if="!readOnly"
        @click="saveReview"
        :disabled="saving"
        class="shrink-0 inline-flex items-center gap-2 h-9 px-4 rounded-md bg-primary-600 hover:bg-primary-500 disabled:opacity-50 text-white text-sm font-semibold transition-colors"
      >
        <svg viewBox="0 0 24 24" width="16" height="16" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M19 21H5a2 2 0 01-2-2V5a2 2 0 012-2h11l5 5v11a2 2 0 01-2 2z"/><path d="M17 21v-8H7v8M7 3v5h8"/></svg>
        {{ saving ? 'Saving…' : 'Save Review' }}
      </button>
      <a
        v-else
        :href="route('files.view-reviewed', { document: props.document.public_id })"
        target="_blank"
        class="shrink-0 inline-flex items-center gap-2 h-9 px-4 rounded-md bg-white/10 hover:bg-white/20 text-gov-100 text-sm font-semibold transition-colors"
      >
        <svg viewBox="0 0 24 24" width="16" height="16" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M21 15v4a2 2 0 01-2 2H5a2 2 0 01-2-2v-4"/><path d="M7 10l5 5 5-5"/><path d="M12 15V3"/></svg>
        Reviewed PDF
      </a>
    </header>

    <!-- Viewer fills everything else -->
    <div class="flex-1 min-h-0">
      <PdfAnnotationViewer
        ref="viewerRef"
        :pdf-url="pdfUrl"
        :initial-annotations="savedAnnotations"
        :editable="!readOnly"
        @dirty="isDirty = true"
      />
    </div>
  </div>
</template>

<script setup lang="ts">
import { Link, router } from '@inertiajs/vue3';
import { route } from 'ziggy-js';
import { ref, onMounted } from 'vue';
import PdfAnnotationViewer from '@/Components/PDF/PdfAnnotationViewer.vue';
import type { Document as Doc, Annotation } from '@/Types';

const props = defineProps<{
  document: Doc;
  readOnly?: boolean;
}>();

const viewerRef = ref<InstanceType<typeof PdfAnnotationViewer>>();
const saving = ref(false);
const isDirty = ref(false);

const pdfUrl = route('files.view-original', {
  document: props.document.public_id,
  version: props.document.current_version?.id,
});

const savedAnnotations = ref<Annotation[]>([]);

onMounted(async () => {
  try {
    const res = await fetch(route('api.annotations', { document: props.document.public_id }), {
      headers: { Accept: 'application/json' },
    });
    if (res.ok) {
      const data = await res.json();
      if (Array.isArray(data) && data.length) savedAnnotations.value = data;
    }
  } catch {
    /* previous annotations are optional */
  }
});

async function saveReview() {
  if (!viewerRef.value) return;
  saving.value = true;
  try {
    router.post(route('admin.reviews.store', props.document.public_id), {
      // eslint-disable-next-line @typescript-eslint/no-explicit-any
      annotations: viewerRef.value.getAnnotations() as any,
    }, {
      onFinish: () => {
        saving.value = false;
      },
    });
  } catch {
    saving.value = false;
  }
}
</script>
