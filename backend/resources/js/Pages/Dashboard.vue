<template>
  <AuthenticatedLayout>
    <!-- Work-first header -->
    <div class="mb-6">
      <h1 class="text-2xl font-bold text-gov-800">
        {{ greeting }}, {{ firstName }}
      </h1>
      <p class="text-gov-500 mt-1">{{ today }} — here is where your documents stand.</p>
    </div>

    <!-- Primary action + attention chips -->
    <div class="grid grid-cols-1 lg:grid-cols-3 gap-4 mb-6">
      <Link
        :href="route('documents.create')"
        class="card card-hover p-5 flex items-center gap-4 border-primary-200 bg-primary-50/50 hover:border-primary-300"
      >
        <span class="w-12 h-12 rounded-lg bg-primary-600 text-white grid place-items-center shrink-0">
          <svg viewBox="0 0 24 24" width="24" height="24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round"><path d="M12 5v14M5 12h14"/></svg>
        </span>
        <span>
          <span class="block font-semibold text-gov-800">Upload new document</span>
          <span class="block text-sm text-gov-500">PDF up to 50 MB</span>
        </span>
      </Link>

      <Link
        v-for="chip in attentionChips"
        :key="chip.label"
        :href="chip.href"
        class="card card-hover p-5 flex items-center justify-between"
      >
        <span>
          <span class="block text-sm text-gov-500">{{ chip.label }}</span>
          <span class="block text-2xl font-bold" :class="chip.count > 0 ? 'text-gov-800' : 'text-gov-400'">{{ chip.count }}</span>
        </span>
        <svg viewBox="0 0 24 24" width="20" height="20" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" class="text-gov-300"><path d="M9 18l6-6-6-6"/></svg>
      </Link>
    </div>

    <!-- Recent documents -->
    <div class="flex items-center justify-between mb-3">
      <h2 class="section-label !text-gov-500">Recent documents</h2>
      <Link :href="route('documents.index')" class="text-sm text-primary-600 hover:underline">
        View all →
      </Link>
    </div>

    <!-- Mobile / tablet: cards -->
    <div class="md:hidden space-y-3">
      <div v-for="doc in recentDocuments ?? []" :key="doc.id" class="card p-4">
        <div class="flex items-start justify-between gap-3 mb-1">
          <Link :href="route('documents.show', doc.public_id)" class="text-primary-600 hover:underline font-semibold leading-snug">
            {{ doc.title }}
          </Link>
          <span :class="`status-badge status-${(doc.status || '').toLowerCase().replace('_', '-')} shrink-0`">
            {{ (doc.status || '').replace('_', ' ') }}
          </span>
        </div>
        <p class="font-mono text-xs text-gov-500 mb-2">{{ doc.document_number }}</p>
        <div class="flex flex-wrap gap-x-4 gap-y-1 text-xs text-gov-600">
          <span>{{ doc.category?.name }}</span>
          <span>v{{ doc.current_version?.version_number }}</span>
        </div>
      </div>
      <div v-if="!recentDocuments || recentDocuments.length === 0" class="card p-8 text-center text-gov-500 text-sm">
        No documents yet. Start with “Upload new document” above.
      </div>
    </div>

    <!-- Desktop: table -->
    <div class="hidden md:block bg-white border border-gov-200 rounded-lg overflow-hidden shadow-sm">
      <table class="gov-table">
        <thead>
          <tr>
            <th>Document #</th>
            <th>Title</th>
            <th>Category</th>
            <th>Status</th>
            <th>Version</th>
          </tr>
        </thead>
        <tbody>
          <tr v-for="doc in recentDocuments ?? []" :key="doc.id" class="hover:bg-gov-50/70">
            <td class="font-mono text-xs">{{ doc.document_number }}</td>
            <td>
              <Link :href="route('documents.show', doc.public_id)" class="text-primary-600 hover:underline font-medium">
                {{ doc.title }}
              </Link>
            </td>
            <td>{{ doc.category?.name }}</td>
            <td>
              <span :class="`status-badge status-${(doc.status || '').toLowerCase().replace('_', '-')}`">
                {{ (doc.status || '').replace('_', ' ') }}
              </span>
            </td>
            <td>v{{ doc.current_version?.version_number }}</td>
          </tr>
          <tr v-if="!recentDocuments || recentDocuments.length === 0">
            <td colspan="5" class="text-center text-gov-500 py-10">
              No documents yet. Start with “Upload new document” above.
            </td>
          </tr>
        </tbody>
      </table>
    </div>

    <!-- Unread notifications strip -->
    <div
      v-if="stats.unread_notifications > 0"
      class="mt-6 flex items-center justify-between bg-white border border-gov-200 rounded-lg px-5 py-4"
    >
      <p class="text-sm text-gov-700">
        You have <strong>{{ stats.unread_notifications }}</strong> unread notification{{ stats.unread_notifications !== 1 ? 's' : '' }}.
      </p>
      <Link :href="route('notifications.index')" class="btn btn-secondary text-sm">
        Open notifications
      </Link>
    </div>
  </AuthenticatedLayout>
</template>

<script setup lang="ts">
import AuthenticatedLayout from '@/Layouts/AuthenticatedLayout.vue';
import { Link, usePage } from '@inertiajs/vue3';
import { route } from 'ziggy-js';
import { computed } from 'vue';
import type { Document } from '@/Types';

const props = defineProps<{
  stats: {
    my_documents: number;
    drafts: number;
    under_review: number;
    reviewed: number;
    unread_notifications: number;
  };
  recentDocuments?: Document[];
}>();

const page = usePage<{ auth: { user?: { name?: string } | null } }>();
const firstName = computed(() => (page.props.auth.user?.name ?? '').split(' ')[0]);

const greeting = computed(() => {
  const hour = new Date().getHours();
  if (hour < 12) return 'Good morning';
  if (hour < 17) return 'Good afternoon';
  return 'Good evening';
});

const today = new Date().toLocaleDateString(undefined, {
  weekday: 'long', year: 'numeric', month: 'long', day: 'numeric',
});

const attentionChips = computed(() => [
  { label: 'Drafts to finish', count: props.stats.drafts, href: route('documents.index', { status: 'DRAFT' }) },
  { label: 'With the reviewer', count: props.stats.under_review, href: route('documents.index', { status: 'UNDER_REVIEW' }) },
  { label: 'Reviewed & returned', count: props.stats.reviewed, href: route('documents.index', { status: 'REVIEWED' }) },
]);
</script>
