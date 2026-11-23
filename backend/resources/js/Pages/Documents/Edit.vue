<template>
  <AuthenticatedLayout>
    <div class="max-w-2xl">
      <Link :href="route('documents.show', document.public_id)" class="text-gov-500 text-sm hover:text-gov-700 inline-flex items-center gap-1 mb-3">
        ← Back to document
      </Link>
      <h1 class="text-2xl font-bold text-gov-800 mb-1">Edit draft</h1>
      <p class="text-sm text-gov-500 font-mono mb-6">{{ document.document_number }}</p>

      <div class="bg-white border border-gov-200 rounded-lg shadow-sm p-6 space-y-5">
        <div>
          <label for="edit-title" class="block text-sm font-medium text-gov-700 mb-1">Document title</label>
          <input
            id="edit-title"
            v-model="form.title"
            type="text"
            class="w-full border border-gov-300 rounded px-3 py-2 text-sm"
            required
          />
          <p v-if="form.errors.title" class="text-red-600 text-xs mt-1">{{ form.errors.title }}</p>
        </div>

        <div>
          <label for="edit-category" class="block text-sm font-medium text-gov-700 mb-1">Category</label>
          <select id="edit-category" v-model="form.category_id" class="w-full border border-gov-300 rounded px-3 py-2 text-sm" required>
            <option v-for="cat in categories" :key="cat.id" :value="String(cat.id)">{{ cat.name }}</option>
          </select>
          <p v-if="form.errors.category_id" class="text-red-600 text-xs mt-1">{{ form.errors.category_id }}</p>
        </div>

        <div>
          <label for="edit-department" class="block text-sm font-medium text-gov-700 mb-1">Department</label>
          <select id="edit-department" v-model="form.department_id" class="w-full border border-gov-300 rounded px-3 py-2 text-sm" required>
            <option v-for="dept in departments" :key="dept.id" :value="String(dept.id)">{{ dept.name }} ({{ dept.code }})</option>
          </select>
          <p v-if="form.errors.department_id" class="text-red-600 text-xs mt-1">{{ form.errors.department_id }}</p>
        </div>

        <div>
          <label for="edit-file" class="block text-sm font-medium text-gov-700 mb-1">
            Replace PDF <span class="font-normal text-gov-400">(optional)</span>
          </label>
          <p v-if="document.current_version" class="text-xs text-gov-500 mb-2">
            Current file: {{ document.current_version.original_filename }}
          </p>
          <input
            id="edit-file"
            type="file"
            accept=".pdf,application/pdf"
            @input="form.pdf_file = ($event.target as HTMLInputElement)?.files?.[0] ?? null"
            class="w-full border border-gov-300 rounded px-3 py-2 text-sm"
          />
          <p v-if="form.errors.pdf_file" class="text-red-600 text-xs mt-1">{{ form.errors.pdf_file }}</p>
        </div>

        <div class="flex gap-3 pt-2">
          <button @click="submit" :disabled="form.processing" class="btn btn-primary">
            {{ form.processing ? 'Saving…' : 'Save changes' }}
          </button>
          <Link :href="route('documents.show', document.public_id)" class="btn btn-secondary">
            Cancel
          </Link>
        </div>
      </div>
    </div>
  </AuthenticatedLayout>
</template>

<script setup lang="ts">
import AuthenticatedLayout from '@/Layouts/AuthenticatedLayout.vue';
import { Link, useForm } from '@inertiajs/vue3';
import { route } from 'ziggy-js';
import type { Document, Category, Department } from '@/Types';

const props = defineProps<{
  document: Document;
  categories: Category[];
  departments: Department[];
}>();

const form = useForm({
  title: props.document.title,
  category_id: String(props.document.category_id),
  department_id: String(props.document.department_id),
  pdf_file: null as File | null,
});

const submit = () => {
  form.post(route('documents.update', props.document.public_id));
};
</script>
