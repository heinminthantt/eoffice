<template>
  <AuthenticatedLayout>
    <div class="flex justify-between items-center mb-6">
      <h1 class="text-2xl font-bold text-gov-800">{{ isAdmin ? 'All Documents' : 'My Documents' }}</h1>
      <Link v-if="!isAdmin" :href="route('documents.create')" class="btn btn-primary">
        + New Document
      </Link>
    </div>

    <!-- Status quick-tabs -->
    <div class="flex flex-wrap gap-1.5 mb-4">
      <button
        v-for="tab in statusTabs"
        :key="tab.value"
        @click="setStatus(tab.value)"
        class="px-3.5 py-1.5 text-sm font-medium rounded-full border transition-colors"
        :class="form.status === tab.value
          ? 'bg-gov-800 text-white border-gov-800 shadow-sm'
          : 'bg-white text-gov-600 border-gov-300 hover:border-gov-400 hover:text-gov-800'"
      >
        {{ tab.label }}
      </button>
    </div>

    <!-- Search & filters -->
    <div class="bg-white border border-gov-300 p-4 mb-5">
      <div class="flex flex-wrap items-end gap-3">
        <div class="flex-1 min-w-52">
          <label for="doc-search" class="block text-xs font-medium text-gov-500 uppercase mb-1">Search</label>
          <input
            id="doc-search"
            v-model="form.search"
            type="search"
            placeholder="Title or document number…"
            class="w-full border border-gov-300 rounded px-3 py-2 text-sm"
            @input="debouncedApply"
          />
        </div>

        <div>
          <label for="f-category" class="block text-xs font-medium text-gov-500 uppercase mb-1">Category</label>
          <select id="f-category" v-model="form.category_id" @change="apply" class="border border-gov-300 rounded px-3 py-2 text-sm">
            <option value="">All categories</option>
            <option v-for="c in categories" :key="c.id" :value="String(c.id)">{{ c.name }}</option>
          </select>
        </div>

        <div v-if="isAdmin">
          <label for="f-department" class="block text-xs font-medium text-gov-500 uppercase mb-1">Department</label>
          <select id="f-department" v-model="form.department_id" @change="apply" class="border border-gov-300 rounded px-3 py-2 text-sm">
            <option value="">All departments</option>
            <option v-for="d in departments ?? []" :key="d.id" :value="String(d.id)">{{ d.name }}</option>
          </select>
        </div>

        <button
          v-if="hasActiveFilters"
          @click="reset"
          class="text-sm text-primary-600 hover:text-primary-800 underline underline-offset-2 mb-2"
        >
          Reset filters
        </button>
      </div>
    </div>

    <p class="text-sm text-gov-500 mb-3">
      {{ documents.total }} document{{ documents.total !== 1 ? 's' : '' }} found
    </p>

    <!-- Mobile / tablet: card list -->
    <div class="md:hidden space-y-3">
      <div v-for="doc in documents.data" :key="doc.id" class="card p-4">
        <div class="flex items-start justify-between gap-3 mb-1.5">
          <Link :href="route('documents.show', doc.public_id)" class="text-primary-600 hover:underline font-semibold leading-snug">
            {{ doc.title }}
          </Link>
          <span :class="`status-badge status-${(doc.status || '').toLowerCase().replace('_', '-')} shrink-0`">
            {{ (doc.status || '').replace('_', ' ') }}
          </span>
        </div>
        <p class="font-mono text-xs text-gov-500 mb-2">{{ doc.document_number }}</p>
        <div class="flex flex-wrap gap-x-4 gap-y-1 text-xs text-gov-600 mb-3" v-if="form.status !== 'TRASH'">
          <span>{{ doc.department?.name }}</span>
          <span>{{ doc.category?.name }}</span>
          <span>v{{ doc.current_version?.version_number }}</span>
          <span v-if="doc.submitted_at" class="text-gov-400">{{ formatDate(doc.submitted_at) }}</span>
        </div>
        <p v-if="doc.deleted_at" class="text-xs text-gov-400 italic mb-3">Trashed</p>

        <!-- Trash actions -->
        <div v-if="form.status === 'TRASH'" class="flex gap-2">
          <button @click="askRestore(doc)" class="flex-1 py-2 rounded-md border border-gov-300 text-sm font-medium text-gov-700 hover:bg-gov-50">
            Restore
          </button>
          <button
            v-if="isAdmin"
            @click="askDeleteForever(doc)"
            class="flex-1 py-2 rounded-md border border-red-300 text-sm font-medium text-red-600 hover:bg-red-50"
          >
            Delete forever
          </button>
        </div>
      </div>
      <div v-if="documents.data.length === 0" class="card p-8 text-center text-gov-500 text-sm">
        {{ form.status === 'TRASH' ? 'Trash is empty.' : 'No documents match your search.' }}
      </div>
    </div>

    <!-- Desktop: full table -->
    <div class="hidden md:block bg-white border border-gov-300 rounded-lg overflow-hidden">
      <table class="gov-table">
        <thead>
          <tr>
            <th>Document #</th>
            <th>Title</th>
            <th>Department</th>
            <th>Category</th>
            <th v-if="form.status !== 'TRASH'">Status</th>
            <th>Version</th>
            <th>{{ form.status === 'TRASH' ? 'State' : 'Submitted' }}</th>
            <th v-if="form.status === 'TRASH'">Actions</th>
          </tr>
        </thead>
        <tbody>
          <tr v-for="doc in documents.data" :key="doc.id">
            <td class="font-mono text-xs">{{ doc.document_number }}</td>
            <td>
              <Link :href="route('documents.show', doc.public_id)" class="text-primary-600 hover:underline font-medium">
                {{ doc.title }}
              </Link>
            </td>
            <td>{{ doc.department?.name }}</td>
            <td>{{ doc.category?.name }}</td>
            <td v-if="form.status !== 'TRASH'">
              <span :class="`status-badge status-${(doc.status || '').toLowerCase().replace('_', '-')}`">
                {{ (doc.status || '').replace('_', ' ') }}
              </span>
            </td>
            <td>v{{ doc.current_version?.version_number }}</td>
            <td class="text-gov-500 text-xs">{{ form.status === 'TRASH' ? 'Trashed' : (doc.submitted_at ? formatDate(doc.submitted_at) : '-') }}</td>
            <td v-if="form.status === 'TRASH'" class="whitespace-nowrap">
              <button @click="askRestore(doc)" class="text-sm text-primary-600 hover:underline mr-3">Restore</button>
              <button v-if="isAdmin" @click="askDeleteForever(doc)" class="text-sm text-red-600 hover:underline">Delete forever</button>
            </td>
          </tr>
          <tr v-if="documents.data.length === 0">
            <td colspan="7" class="text-center text-gov-500 py-8">
              {{ form.status === 'TRASH' ? 'Trash is empty.' : 'No documents match your search.' }}
            </td>
          </tr>
        </tbody>
      </table>
    </div>

    <!-- Pagination -->
    <nav v-if="documents.last_page > 1" class="flex items-center justify-between mt-4">
      <p class="text-sm text-gov-500">
        Page {{ documents.current_page }} of {{ documents.last_page }}
      </p>
      <div class="flex gap-2">
        <component
          :is="documents.prev_page_url ? Link : 'button'"
          :href="documents.prev_page_url ?? '#'"
          :disabled="!documents.prev_page_url"
          class="px-3 py-1.5 border border-gov-300 rounded text-sm bg-white hover:bg-gov-50 disabled:opacity-40"
          :preserve-state="true"
        >
          ← Previous
        </component>
        <component
          :is="documents.next_page_url ? Link : 'button'"
          :href="documents.next_page_url ?? '#'"
          :disabled="!documents.next_page_url"
          class="px-3 py-1.5 border border-gov-300 rounded text-sm bg-white hover:bg-gov-50 disabled:opacity-40"
          :preserve-state="true"
        >
          Next →
        </component>
      </div>
    </nav>
    <ConfirmModal
      :show="confirmState.show"
      :title="confirmState.title"
      :message="confirmState.message"
      :confirm-label="confirmState.confirmLabel"
      :danger="confirmState.danger"
      @confirm="confirmState.action?.(); confirmState.show = false"
      @cancel="confirmState.show = false"
    />
  </AuthenticatedLayout>
</template>

<script setup lang="ts">
import AuthenticatedLayout from '@/Layouts/AuthenticatedLayout.vue';
import { Link, router, usePage } from '@inertiajs/vue3';
import { route } from 'ziggy-js';
import { computed, reactive, ref } from 'vue';
import ConfirmModal from '@/Components/UI/ConfirmModal.vue';
import type { Document, Category, Department } from '@/Types';

const props = defineProps<{
  documents: {
    data: Document[];
    total: number;
    current_page: number;
    last_page: number;
    prev_page_url: string | null;
    next_page_url: string | null;
  };
  filters: {
    search: string;
    status: string;
    category_id: string;
    department_id: string;
  };
  categories: Category[];
  departments?: Department[] | null;
}>();

const page = usePage<{ auth: { user?: { role?: string } | null } }>();
const isAdmin = computed(() => page.props.auth.user?.role === 'admin');

const form = reactive({
  search: props.filters.search,
  status: props.filters.status,
  category_id: props.filters.category_id,
  department_id: props.filters.department_id,
});

const statusTabs = isAdmin.value
  ? [
      { value: '', label: 'All' },
      { value: 'SUBMITTED', label: 'Submitted' },
      { value: 'UNDER_REVIEW', label: 'Under review' },
      { value: 'REVIEWED', label: 'Reviewed' },
      { value: 'TRASH', label: 'Trash' },
    ]
  : [
      { value: '', label: 'All' },
      { value: 'DRAFT', label: 'Drafts' },
      { value: 'SUBMITTED', label: 'Submitted' },
      { value: 'UNDER_REVIEW', label: 'Under review' },
      { value: 'REVIEWED', label: 'Reviewed' },
      { value: 'TRASH', label: 'Trash' },
    ];

const hasActiveFilters = computed(() =>
  Boolean(form.search || form.status || form.category_id || form.department_id)
);

function apply() {
  router.get(route('documents.index'), {
    search: form.search || undefined,
    status: form.status || undefined,
    category_id: form.category_id || undefined,
    department_id: isAdmin.value ? (form.department_id || undefined) : undefined,
  }, { preserveState: true });
}

const setStatus = (value: string) => {
  form.status = value;
  apply();
};

/* ---- Trash actions ---- */
const confirmState = ref<{
  show: boolean;
  title: string;
  message: string;
  confirmLabel: string;
  danger: boolean;
  action: null | (() => void);
}>({ show: false, title: '', message: '', confirmLabel: 'Confirm', danger: false, action: null });

function askRestore(doc: Document) {
  confirmState.value = {
    show: true,
    title: 'Restore document?',
    message: `“${doc.title}” will be moved back to your documents with its previous status.`,
    confirmLabel: 'Restore',
    danger: false,
    action: () => router.post(route('documents.restore', doc.public_id), {}, { preserveScroll: false }),
  };
}

function askDeleteForever(doc: Document) {
  confirmState.value = {
    show: true,
    title: 'Delete permanently?',
    message: `“${doc.title}” and all of its files will be destroyed. This cannot be undone.`,
    confirmLabel: 'Delete forever',
    danger: true,
    action: () => router.delete(route('documents.forceDelete', doc.public_id)),
  };
}


let debounceTimer: ReturnType<typeof setTimeout> | undefined;
const debouncedApply = () => {
  clearTimeout(debounceTimer);
  debounceTimer = setTimeout(apply, 350);
};

function reset() {
  form.search = '';
  form.status = '';
  form.category_id = '';
  form.department_id = '';
  apply();
}

const formatDate = (date: string) => new Date(date).toLocaleDateString();
</script>
