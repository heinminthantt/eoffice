<template>
  <AuthenticatedLayout>
    <div class="mb-6">
      <Link :href="route('documents.index')" class="text-gov-500 text-sm hover:text-gov-700">
        ← Back to Documents
      </Link>
    </div>

    <div class="bg-white border border-gov-300 p-6 mb-6">
      <div class="flex justify-between items-start">
        <div>
          <h1 class="text-2xl font-bold text-gov-800">{{ document.title }}</h1>
          <p class="text-gov-500 text-sm mt-1 font-mono">{{ document.document_number }}</p>
        </div>
        <span :class="`status-badge status-${document.status.toLowerCase().replace('_', '-')}`">
          {{ document.status.replace('_', ' ') }}
        </span>
      </div>

      <div class="grid grid-cols-2 sm:grid-cols-4 gap-4 mt-6 text-sm">
        <div>
          <p class="text-gov-500 text-xs uppercase">Department</p>
          <p class="font-medium text-gov-800">{{ document.department?.name }}</p>
        </div>
        <div>
          <p class="text-gov-500 text-xs uppercase">Category</p>
          <p class="font-medium text-gov-800">{{ document.category?.name }}</p>
        </div>
        <div>
          <p class="text-gov-500 text-xs uppercase">Uploader</p>
          <p class="font-medium text-gov-800">{{ document.uploader?.name }}</p>
        </div>
        <div>
          <p class="text-gov-500 text-xs uppercase">Version</p>
          <p class="font-medium text-gov-800">v{{ document.current_version?.version_number }}</p>
        </div>
      </div>
    </div>

    <div class="flex flex-wrap gap-3 mb-6">
      <a
        :href="route('files.view-original', { document: document.public_id, version: document.current_version?.id })"
        target="_blank"
        class="btn btn-secondary text-sm"
      >
        View Original PDF
      </a>
      <a
        v-if="document.status === 'REVIEWED'"
        :href="route('files.view-reviewed', document.public_id)"
        target="_blank"
        class="btn btn-primary text-sm"
      >
        View Reviewed PDF
      </a>
      <Link
        v-if="document.status === 'DRAFT'"
        :href="route('documents.edit', document.public_id)"
        class="btn btn-secondary text-sm"
      >
        Edit draft
      </Link>
      <button
        v-if="canTrash"
        @click="showTrashModal = true"
        class="btn btn-danger text-sm"
      >
        Move to trash
      </button>
      <button
        v-if="document.status === 'DRAFT'"
        @click="submitDocument"
        :disabled="submitting"
        class="btn btn-primary text-sm"
      >
        Submit for Review
      </button>
      <button
        v-if="document.status === 'REVIEWED'"
        @click="showVersionModal = true"
        class="btn btn-secondary text-sm"
      >
        Upload New Version
      </button>
    </div>

    <!-- Version History -->
    <div class="bg-white border border-gov-300 rounded-lg p-6">
      <h2 class="text-lg font-semibold text-gov-800 mb-4">Version History</h2>

      <!-- Mobile / tablet: cards -->
      <div class="md:hidden space-y-3">
        <div v-for="ver in document.versions" :key="ver.id" class="border border-gov-200 rounded-lg p-3.5">
          <div class="flex items-center justify-between mb-1">
            <span class="font-semibold text-gov-800 text-sm">v{{ ver.version_number }}</span>
            <span class="text-xs" :class="ver.security_status === 'AVAILABLE' ? 'text-emerald-600 font-medium' : 'text-amber-600'">
              {{ ver.security_status }}
            </span>
          </div>
          <p class="text-sm text-gov-700 truncate">{{ ver.original_filename }}</p>
          <p class="text-xs text-gov-400 mt-1">{{ formatBytes(ver.file_size) }} · {{ formatDate(ver.uploaded_at) }}</p>
        </div>
      </div>

      <!-- Desktop: table -->
      <table class="gov-table hidden md:table">
        <thead>
          <tr>
            <th>Version</th>
            <th>Filename</th>
            <th>Size</th>
            <th>Uploaded</th>
            <th>Status</th>
          </tr>
        </thead>
        <tbody>
          <tr v-for="ver in document.versions" :key="ver.id">
            <td class="font-medium">v{{ ver.version_number }}</td>
            <td class="text-sm">{{ ver.original_filename }}</td>
            <td class="text-sm text-gov-500">{{ formatBytes(ver.file_size) }}</td>
            <td class="text-sm text-gov-500">{{ formatDate(ver.uploaded_at) }}</td>
            <td>
              <span class="text-xs" :class="ver.security_status === 'AVAILABLE' ? 'text-emerald-600' : 'text-amber-600'">
                {{ ver.security_status }}
              </span>
            </td>
          </tr>
        </tbody>
      </table>
    </div>

    <!-- New Version Modal -->
    <div v-if="showVersionModal" class="fixed inset-0 bg-black/50 flex items-center justify-center z-50">
      <div class="bg-white border border-gov-300 p-6 w-full max-w-md">
        <h3 class="text-lg font-semibold text-gov-800 mb-4">Upload New Version</h3>
        <input type="file" accept=".pdf" @change="versionFile = ($event.target as HTMLInputElement).files?.[0] || null" class="w-full border border-gov-300 rounded px-3 py-2 text-sm mb-4" />
        <div class="flex space-x-3">
          <button @click="uploadVersion" :disabled="!versionFile || versionLoading" class="btn btn-primary text-sm">
            Upload
          </button>
          <button @click="showVersionModal = false" class="btn btn-secondary text-sm">
            Cancel
          </button>
        </div>
      </div>
    </div>
    <ConfirmModal
      :show="showTrashModal"
      title="Move to trash?"
      :message="'“' + document.title + '” will be moved to the Trash tab. It can be restored later.'"
      confirm-label="Move to trash"
      danger
      @confirm="router.post(route('documents.trash', props.document.public_id), {}, { onFinish: () => (showTrashModal = false) })"
      @cancel="showTrashModal = false"
    />
  </AuthenticatedLayout>
</template>

<script setup lang="ts">
import AuthenticatedLayout from '@/Layouts/AuthenticatedLayout.vue';
import { Link, router, usePage } from '@inertiajs/vue3';
import ConfirmModal from '@/Components/UI/ConfirmModal.vue';
import { route } from 'ziggy-js';
import { computed, ref } from 'vue';
import type { Document } from '@/Types';

const props = defineProps<{
  document: Document;
}>();

const page = usePage<{ auth: { user?: { id?: number; role?: string } | null } }>();

const submitting = ref(false);
const showVersionModal = ref(false);
const showTrashModal = ref(false);

const isOwner = computed(() => page.props.auth.user?.id === props.document.uploader_id);
const isAdmin = computed(() => page.props.auth.user?.role === 'admin');
// Owners may trash their own docs; admins may trash anything
const canTrash = computed(() => isOwner.value || isAdmin.value);
const versionFile = ref<File | null>(null);
const versionLoading = ref(false);

const submitDocument = () => {
  submitting.value = true;
  router.post(route('documents.submit', props.document.public_id), {}, {
    onFinish: () => { submitting.value = false; }
  });
};

const uploadVersion = () => {
  if (!versionFile.value) return;
  versionLoading.value = true;
  const formData = new FormData();
  formData.append('pdf_file', versionFile.value);
  router.post(route('documents.version', props.document.public_id), formData, {
    onFinish: () => {
      versionLoading.value = false;
      showVersionModal.value = false;
    }
  });
};

const formatBytes = (bytes: number) => {
  if (bytes === 0) return '0 B';
  const k = 1024;
  const sizes = ['B', 'KB', 'MB', 'GB'];
  const i = Math.floor(Math.log(bytes) / Math.log(k));
  return parseFloat((bytes / Math.pow(k, i)).toFixed(1)) + ' ' + sizes[i];
};

const formatDate = (date: string) => new Date(date).toLocaleDateString();
</script>