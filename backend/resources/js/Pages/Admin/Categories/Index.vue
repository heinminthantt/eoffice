<template>
  <AuthenticatedLayout>
    <h1 class="text-2xl font-bold text-gov-800 mb-6">Manage Categories</h1>

    <div v-if="page.props.flash?.message" class="mb-4 px-4 py-3 rounded bg-emerald-50 border border-emerald-200 text-emerald-800 text-sm">
      {{ page.props.flash.message }}
    </div>
    <div v-if="page.props.errors?.error" class="mb-4 px-4 py-3 rounded bg-red-50 border border-red-200 text-red-700 text-sm">
      {{ page.props.errors.error }}
    </div>

    <div class="card p-6 mb-6">
      <h2 class="section-label mb-4">Add category</h2>
      <form @submit.prevent="submit" class="flex flex-wrap gap-4 items-end">
        <div>
          <label class="block text-xs text-gov-500 uppercase mb-1">Name</label>
          <input v-model="form.name" type="text" class="border border-gov-300 rounded px-3 py-2 text-sm" required />
        </div>
        <div>
          <label class="block text-xs text-gov-500 uppercase mb-1">Code</label>
          <input v-model="form.code" type="text" class="border border-gov-300 rounded px-3 py-2 text-sm w-24" required />
        </div>
        <div>
          <label class="block text-xs text-gov-500 uppercase mb-1">Order</label>
          <input v-model="form.sort_order" type="number" class="border border-gov-300 rounded px-3 py-2 text-sm w-20" required />
        </div>
        <button type="submit" :disabled="form.processing" class="btn btn-primary">Add</button>
      </form>
    </div>

    <!-- Mobile / tablet: cards -->
    <div class="md:hidden space-y-3">
      <div v-for="cat in categories" :key="cat.id" class="card p-4">
        <div class="flex items-center justify-between mb-3">
          <div>
            <p class="font-semibold text-gov-800">{{ cat.name }}</p>
            <p class="font-mono text-xs text-gov-500">{{ cat.code }} · order {{ cat.sort_order }}</p>
          </div>
          <span :class="cat.is_active ? 'text-emerald-600 text-sm font-medium' : 'text-gov-500 text-sm'">
            {{ cat.is_active ? 'Active' : 'Inactive' }}
          </span>
        </div>
        <div class="flex flex-wrap gap-2">
          <button @click="startEdit(cat)" class="flex-1 py-2 rounded-md border border-gov-300 text-sm font-medium text-gov-700 hover:bg-gov-50">Edit</button>
          <button @click="toggleActive(cat)" class="flex-1 py-2 rounded-md border border-gov-300 text-sm font-medium text-gov-700 hover:bg-gov-50">
            {{ cat.is_active ? 'Deactivate' : 'Activate' }}
          </button>
          <button @click="askDelete(cat)" class="py-2 px-3 rounded-md border border-red-300 text-sm font-medium text-red-600 hover:bg-red-50">Delete</button>
        </div>
      </div>
    </div>

    <!-- Desktop: table with actions -->
    <div class="hidden md:block bg-white border border-gov-300 rounded-lg overflow-hidden">
      <table class="gov-table">
        <thead>
          <tr><th>Name</th><th>Code</th><th>Order</th><th>Status</th><th class="w-64">Actions</th></tr>
        </thead>
        <tbody>
          <tr v-for="cat in categories" :key="cat.id">
            <td class="font-medium">{{ cat.name }}</td>
            <td class="font-mono text-xs">{{ cat.code }}</td>
            <td>{{ cat.sort_order }}</td>
            <td>
              <span :class="cat.is_active ? 'text-emerald-600 font-medium' : 'text-gov-500'">
                {{ cat.is_active ? 'Active' : 'Inactive' }}
              </span>
            </td>
            <td>
              <div class="flex gap-2">
                <button @click="startEdit(cat)" class="px-2.5 py-1.5 text-xs font-medium border border-gov-300 rounded hover:bg-gov-50">Edit</button>
                <button @click="toggleActive(cat)" class="px-2.5 py-1.5 text-xs font-medium border border-gov-300 rounded hover:bg-gov-50">
                  {{ cat.is_active ? 'Deactivate' : 'Activate' }}
                </button>
                <button @click="askDelete(cat)" class="px-2.5 py-1.5 text-xs font-medium border border-red-300 text-red-600 rounded hover:bg-red-50">Delete</button>
              </div>
            </td>
          </tr>
        </tbody>
      </table>
    </div>

    <!-- Edit modal -->
    <Teleport to="body">
      <div v-if="editing" class="fixed inset-0 z-[60] flex items-center justify-center p-4" role="dialog" aria-modal="true">
        <div class="absolute inset-0 bg-black/50" @click="editing = null"></div>
        <div class="relative bg-white rounded-lg shadow-2xl w-full max-w-md p-6 space-y-4">
          <h2 class="text-base font-bold text-gov-800">Edit category</h2>
          <div>
            <label class="block text-xs text-gov-500 uppercase mb-1">Name</label>
            <input v-model="editForm.name" type="text" class="w-full border border-gov-300 rounded px-3 py-2 text-sm" />
          </div>
          <div class="grid grid-cols-2 gap-4">
            <div>
              <label class="block text-xs text-gov-500 uppercase mb-1">Code</label>
              <input v-model="editForm.code" type="text" class="w-full border border-gov-300 rounded px-3 py-2 text-sm" />
            </div>
            <div>
              <label class="block text-xs text-gov-500 uppercase mb-1">Order</label>
              <input v-model.number="editForm.sort_order" type="number" class="w-full border border-gov-300 rounded px-3 py-2 text-sm" />
            </div>
          </div>
          <label class="inline-flex items-center gap-2 text-sm text-gov-700">
            <input v-model="editForm.is_active" type="checkbox" class="w-4 h-4" />
            Active
          </label>
          <div class="flex justify-end gap-3 pt-2">
            <button @click="editing = null" class="px-4 py-2 text-sm text-gov-700 hover:bg-gov-100 rounded-md">Cancel</button>
            <button @click="saveEdit" :disabled="editForm.processing" class="px-4 py-2 text-sm font-semibold text-white bg-primary-600 hover:bg-primary-700 rounded-md disabled:opacity-50">
              {{ editForm.processing ? 'Saving…' : 'Save' }}
            </button>
          </div>
        </div>
      </div>
    </Teleport>

    <ConfirmModal
      :show="deleteTarget !== null"
      title="Delete category?"
      :message="`“${deleteTarget?.name ?? ''}” will be permanently removed. Categories used by documents cannot be deleted — deactivate them instead.`"
      confirm-label="Delete"
      danger
      @confirm="confirmDelete"
      @cancel="deleteTarget = null"
    />
  </AuthenticatedLayout>
</template>

<script setup lang="ts">
import AuthenticatedLayout from '@/Layouts/AuthenticatedLayout.vue';
import ConfirmModal from '@/Components/UI/ConfirmModal.vue';
import { router, useForm, usePage } from '@inertiajs/vue3';
import { ref } from 'vue';
import type { Category } from '@/Types';

defineProps<{
  categories: Category[];
}>();

const page = usePage<{ flash?: { message?: string }; errors?: Record<string, string> }>();

const form = useForm({
  name: '',
  code: '',
  sort_order: 0,
});

const submit = () => {
  form.post(route('admin.categories.store'));
};

const editing = ref<Category | null>(null);
const editForm = useForm({ name: '', code: '', sort_order: 0, is_active: true });

function startEdit(cat: Category) {
  editing.value = cat;
  editForm.name = cat.name;
  editForm.code = cat.code;
  editForm.sort_order = cat.sort_order;
  editForm.is_active = Boolean(cat.is_active);
}

function saveEdit() {
  if (!editing.value) return;
  editForm.post(route('admin.categories.update', editing.value.id), {
    onSuccess: () => (editing.value = null),
  });
}

function toggleActive(cat: Category) {
  router.post(route('admin.categories.update', cat.id), {
    name: cat.name,
    code: cat.code,
    sort_order: cat.sort_order,
    is_active: !cat.is_active,
  }, { preserveScroll: true });
}

const deleteTarget = ref<Category | null>(null);
const askDelete = (cat: Category) => (deleteTarget.value = cat);

function confirmDelete() {
  if (!deleteTarget.value) return;
  router.delete(route('admin.categories.destroy', deleteTarget.value.id), {
    preserveScroll: true,
    onFinish: () => (deleteTarget.value = null),
  });
}
</script>
