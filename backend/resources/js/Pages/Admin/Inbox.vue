<template>
  <AuthenticatedLayout>
    <div class="flex items-center justify-between mb-6">
      <h1 class="text-2xl font-bold text-gov-800">Inbox</h1>
      <div class="flex items-center gap-3">
        <button
          v-if="unreadNotificationsCount > 0"
          @click="markAllRead"
          class="text-xs font-semibold text-primary-600 hover:text-primary-800 hover:underline"
        >
          Mark all notifications read ({{ unreadNotificationsCount }})
        </button>
        <span class="text-sm text-gov-500">{{ totalVisible }} document{{ totalVisible !== 1 ? 's' : '' }}</span>
      </div>
    </div>

    <!-- View switch: work vs finished -->
    <div class="inline-flex rounded-lg border border-gov-300 bg-white p-1 mb-4" role="tablist">
      <button
        @click="setView('action')"
        role="tab"
        :aria-selected="filterView === 'action'"
        class="px-4 py-2 text-sm font-semibold rounded-md transition-colors"
        :class="filterView === 'action' ? 'bg-gov-800 text-white shadow-sm' : 'text-gov-600 hover:bg-gov-50'"
      >
        Action needed
        <span
          class="ml-1.5 inline-grid place-items-center min-w-5 h-5 px-1.5 rounded-full text-[11px] font-bold"
          :class="filterView === 'action' ? 'bg-primary-500 text-white' : 'bg-gov-200 text-gov-700'"
        >{{ viewCounts.action }}</span>
      </button>
      <button
        @click="setView('archive')"
        role="tab"
        :aria-selected="filterView === 'archive'"
        class="px-4 py-2 text-sm font-semibold rounded-md transition-colors"
        :class="filterView === 'archive' ? 'bg-gov-800 text-white shadow-sm' : 'text-gov-600 hover:bg-gov-50'"
      >
        Archive
        <span
          class="ml-1.5 inline-grid place-items-center min-w-5 h-5 px-1.5 rounded-full text-[11px] font-bold"
          :class="filterView === 'archive' ? 'bg-gov-600 text-white' : 'bg-gov-200 text-gov-700'"
        >{{ viewCounts.archive }}</span>
      </button>
    </div>

    <!-- Category tabs -->
    <div class="border-b border-gov-300 mb-3 overflow-x-auto">
      <div class="flex gap-1 min-w-max">
        <button
          @click="setCategory('')"
          class="tab-btn"
          :class="filterCategory === '' ? 'tab-active' : 'tab-idle'"
        >
          All
          <span class="badge" :class="filterCategory === '' ? 'badge-on' : 'badge-off'">{{ totalCategoryRow }}</span>
        </button>
        <button
          v-for="cat in categories"
          :key="cat.id"
          @click="setCategory(cat.code)"
          class="tab-btn"
          :class="filterCategory === cat.code ? 'tab-active' : 'tab-idle'"
        >
          {{ cat.name }}
          <span
            class="badge"
            :class="[filterCategory === cat.code ? 'badge-on' : 'badge-off', { 'badge-alert': (newCategoryCount(cat.code) ?? 0) > 0 }]"
          >
            {{ categoryCount(cat.code) ?? 0 }}
          </span>
        </button>
      </div>
    </div>

    <!-- Department tabs -->
    <div class="border-b border-gov-200 mb-6 overflow-x-auto">
      <div class="flex gap-1 min-w-max">
        <button
          @click="setDepartment('')"
          class="tab-btn text-sm"
          :class="filterDepartment === '' ? 'tab-active-dept' : 'tab-idle'"
        >
          All Departments
          <span class="badge" :class="filterDepartment === '' ? 'badge-on' : 'badge-off'">{{ totalDepartmentRow }}</span>
        </button>
        <button
          v-for="dept in departments"
          :key="dept.id"
          @click="setDepartment(dept.code)"
          class="tab-btn text-sm"
          :class="filterDepartment === dept.code ? 'tab-active-dept' : 'tab-idle'"
        >
          {{ dept.name }}
          <span
            class="badge"
            :class="[filterDepartment === dept.code ? 'badge-on' : 'badge-off', { 'badge-alert': (newDepartmentCount(dept.code) ?? 0) > 0 }]"
          >
            {{ departmentCount(dept.code) ?? 0 }}
          </span>
        </button>
      </div>
    </div>

    <!-- Grouped by Category -->
    <div v-for="(docs, categoryName) in groupedDocuments" :key="categoryName" class="mb-8">
      <div class="flex items-center justify-between mb-3">
        <h2 class="text-lg font-semibold text-gov-800">{{ categoryName }}</h2>
        <span class="text-sm text-gov-500">{{ docs.length }} document{{ docs.length !== 1 ? 's' : '' }}</span>
      </div>

      <!-- Mobile / tablet: cards -->
      <div class="md:hidden space-y-3">
        <div
          v-for="doc in docs"
          :key="doc.id"
          class="card p-4"
          :class="doc.status === 'SUBMITTED' && !doc.read_by_me ? 'border-l-4 border-l-primary-500' : ''"
        >
          <div class="flex items-start justify-between gap-3 mb-1">
            <span class="font-semibold text-gov-800 leading-snug">{{ doc.title }}</span>
            <span v-if="doc.status === 'SUBMITTED' && !doc.read_by_me" class="status-badge status-submitted shrink-0">NEW</span>
            <span v-else :class="`status-badge status-${(doc.status || '').toLowerCase().replace('_', '-')} shrink-0`">
              {{ (doc.status || '').replace('_', ' ') }}
            </span>
          </div>
          <p class="font-mono text-xs text-gov-500 mb-2">{{ doc.document_number }}</p>
          <div class="flex flex-wrap items-center gap-x-4 gap-y-1 text-xs text-gov-600 mb-3">
            <span>{{ doc.department?.name }}</span>
            <span v-if="doc.submitted_at" class="text-gov-400">{{ formatDate(doc.submitted_at) }}</span>
          </div>
          <Link
            :href="route('admin.documents.review', doc.public_id)"
            class="inline-flex items-center justify-center w-full py-2.5 rounded-md bg-primary-600 hover:bg-primary-700 text-white text-sm font-semibold"
          >
            {{ doc.status === 'REVIEWED' ? 'View reviewed' : 'Open & review' }} →
          </Link>
          <button
            v-if="isAdmin"
            @click="trashTarget = doc"
            class="w-full mt-2 py-1.5 text-xs text-red-600 hover:bg-red-50 rounded-md border border-transparent hover:border-red-200"
          >
            Move to trash
          </button>
        </div>
      </div>

      <!-- Desktop: table -->
      <div class="hidden md:block bg-white border border-gov-300 rounded-lg overflow-hidden">
        <table class="gov-table">
          <thead>
            <tr>
              <th>Department</th>
              <th>Document</th>
              <th>Number</th>
              <th>Status</th>
              <th>Submitted</th>
              <th></th>
            </tr>
          </thead>
          <tbody>
            <tr
              v-for="doc in docs"
              :key="doc.id"
              :class="doc.status === 'SUBMITTED' ? 'bg-primary-50' : ''"
            >
              <td class="text-sm">{{ doc.department?.name }}</td>
              <td>
                <span :class="doc.status === 'SUBMITTED' ? 'font-semibold text-gov-800' : 'text-gov-700'">
                  {{ doc.title }}
                </span>
              </td>
              <td class="font-mono text-xs text-gov-500">{{ doc.document_number }}</td>
              <td>
                <span v-if="doc.status === 'SUBMITTED' && !doc.read_by_me" class="inline-flex items-center gap-1.5">
                  <span class="w-2 h-2 rounded-full bg-primary-600 animate-pulse"></span>
                  <span class="status-badge status-submitted">NEW</span>
                </span>
                <span v-else :class="`status-badge status-${(doc.status || '').toLowerCase().replace('_', '-')}`">
                  {{ (doc.status || '').replace('_', ' ') }}
                </span>
              </td>
              <td class="text-sm text-gov-500">{{ doc.submitted_at ? formatDate(doc.submitted_at) : '-' }}</td>
              <td class="whitespace-nowrap">
                <Link
                  :href="route('admin.documents.review', doc.public_id)"
                  class="text-primary-600 hover:text-primary-800 text-sm font-medium"
                >
                  Open →
                </Link>
                <button
                  v-if="isAdmin"
                  @click="trashTarget = doc"
                  title="Move to trash"
                  class="ml-3 text-gov-400 hover:text-red-600"
                >
                  <svg viewBox="0 0 24 24" width="15" height="15" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M3 6h18M8 6V4a2 2 0 012-2h4a2 2 0 012 2v2m3 0v14a2 2 0 01-2 2H7a2 2 0 01-2-2V6h14"/></svg>
                </button>
              </td>
            </tr>
          </tbody>
        </table>
      </div>
    </div>

    <div v-if="Object.keys(groupedDocuments).length === 0" class="text-center text-gov-500 py-12 bg-white border border-gov-300">
      No documents match the selected filters.
    </div>
    <ConfirmModal
      :show="trashTarget !== null"
      title="Move to trash?"
      :message="`“${trashTarget?.title ?? ''}” will be removed from the inbox and moved to Trash. It can be restored from the Documents page.`"
      confirm-label="Move to trash"
      danger
      @confirm="trashDoc"
      @cancel="trashTarget = null"
    />
  </AuthenticatedLayout>
</template>

<script setup lang="ts">
import AuthenticatedLayout from '@/Layouts/AuthenticatedLayout.vue';
import { Link, router, usePage } from '@inertiajs/vue3';
import ConfirmModal from '@/Components/UI/ConfirmModal.vue';
import { route } from 'ziggy-js';
import { computed, ref } from 'vue';
import type { Document, Category, Department } from '@/Types';

const page = usePage<{
  auth: { user?: { role?: string } | null };
  unreadNotificationsCount?: number;
}>();
const isAdmin = computed(() => page.props.auth.user?.role === 'admin');
const unreadNotificationsCount = computed(() => Number(page.props.unreadNotificationsCount ?? 0));

function markAllRead() {
  router.post(route('notifications.read-all'), {}, { preserveScroll: true });
}

const trashTarget = ref<Document | null>(null);

function trashDoc() {
  if (!trashTarget.value) return;
  router.post(route('documents.trash', trashTarget.value.public_id), {}, { preserveScroll: true });
  trashTarget.value = null;
}

const props = defineProps<{
  groupedDocuments: Record<string, Document[]>;
  categories: Category[];
  departments: Department[];
  counts: {
    categories: Record<string, number>;
    departments: Record<string, number>;
    newCategories: Record<string, number>;
    newDepartments: Record<string, number>;
  };
  viewCounts: { action: number; archive: number };
  filters: { view?: string; category: string; department: string };
}>();

const filterView = ref(props.filters.view === 'archive' ? 'archive' : 'action');
const filterCategory = ref(props.filters.category || '');
const filterDepartment = ref(props.filters.department || '');

const categoryCount = (code: string) => props.counts.categories[code];
const departmentCount = (code: string) => props.counts.departments[code];
const newCategoryCount = (code: string) => props.counts.newCategories[code];
const newDepartmentCount = (code: string) => props.counts.newDepartments[code];

const totalCategoryRow = computed(() =>
  Object.values(props.counts.categories).reduce((sum, n) => sum + n, 0)
);

const totalDepartmentRow = computed(() =>
  Object.values(props.counts.departments).reduce((sum, n) => sum + n, 0)
);

const totalVisible = computed(() =>
  Object.values(props.groupedDocuments).reduce((sum, docs) => sum + docs.length, 0)
);

const applyFilters = () => {
  router.get(route('admin.inbox'), {
    view: filterView.value,
    category: filterCategory.value || undefined,
    department: filterDepartment.value || undefined,
  }, { preserveState: true });
};

const setView = (view: 'action' | 'archive') => {
  if (filterView.value === view) return;
  filterView.value = view;
  applyFilters();
};

const setCategory = (code: string) => {
  filterCategory.value = code;
  applyFilters();
};

const setDepartment = (code: string) => {
  filterDepartment.value = code;
  applyFilters();
};

const formatDate = (date: string) => new Date(date).toLocaleDateString();
</script>

<style scoped>
.tab-btn {
  display: inline-flex;
  align-items: center;
  gap: 0.5rem;
  padding: 0.5rem 1rem;
  font-size: 0.875rem;
  font-weight: 600;
  border: 1px solid transparent;
  border-bottom: none;
  border-radius: 0.375rem 0.375rem 0 0;
  white-space: nowrap;
  transition: background-color 0.15s ease;
}
.tab-active {
  background: #ffffff;
  color: #1e3a5f;
  border-color: #cbd5e1;
  position: relative;
}
.tab-active::after {
  content: '';
  position: absolute;
  left: 0;
  right: 0;
  bottom: -1px;
  height: 2px;
  background: #ffffff;
}
.tab-active-dept {
  background: #f1f5f9;
  color: #1e3a5f;
  border-color: #e2e8f0;
}
.tab-idle {
  color: #64748b;
}
.tab-idle:hover {
  background: #f8fafc;
  color: #334155;
}
.badge {
  display: inline-grid;
  place-items: center;
  min-width: 1.35rem;
  height: 1.35rem;
  padding: 0 0.35rem;
  border-radius: 9999px;
  font-size: 0.7rem;
  font-weight: 700;
  line-height: 1;
}
.badge-on {
  background: #1e3a5f;
  color: #ffffff;
}
.badge-off {
  background: #e2e8f0;
  color: #475569;
}
.badge-alert {
  box-shadow: 0 0 0 2px #fecaca;
  background: #dc2626;
  color: #ffffff;
}
</style>
