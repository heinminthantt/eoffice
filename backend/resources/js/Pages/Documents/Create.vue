<template>
  <AuthenticatedLayout>
    <h1 class="text-2xl font-bold text-gov-800 mb-6">New Document</h1>

    <div class="max-w-2xl bg-white border border-gov-300 p-6">
      <form @submit.prevent="submit" class="space-y-5">
        <div>
          <label class="block text-sm font-medium text-gov-700 mb-1">Document Title</label>
          <input
            v-model="form.title"
            type="text"
            class="w-full border border-gov-300 rounded px-3 py-2 text-sm"
            required
          />
          <p v-if="form.errors.title" class="text-red-600 text-xs mt-1">{{ form.errors.title }}</p>
        </div>

        <div>
          <label class="block text-sm font-medium text-gov-700 mb-1">Category</label>
          <select v-model="form.category_id" class="w-full border border-gov-300 rounded px-3 py-2 text-sm" required>
            <option v-for="cat in categories" :key="cat.id" :value="cat.id">{{ cat.name }}</option>
          </select>
          <p v-if="form.errors.category_id" class="text-red-600 text-xs mt-1">{{ form.errors.category_id }}</p>
        </div>

        <div>
          <label class="block text-sm font-medium text-gov-700 mb-1">Department to submit to</label>
          <select v-model="form.department_id" class="w-full border border-gov-300 rounded px-3 py-2 text-sm" required>
            <option value="" disabled>Select department</option>
            <option v-for="dept in departments" :key="dept.id" :value="dept.id">{{ dept.name }} ({{ dept.code }})</option>
          </select>
          <p class="text-gov-400 text-xs mt-1">Admins in this department will review your document.</p>
          <p v-if="form.errors.department_id" class="text-red-600 text-xs mt-1">{{ form.errors.department_id }}</p>
        </div>

        <div>
          <label class="block text-sm font-medium text-gov-700 mb-1">PDF File</label>
          <input
            type="file"
            accept=".pdf,application/pdf"
            @input="form.pdf_file = ($event.target as HTMLInputElement)?.files?.[0] ?? null"
            class="w-full border border-gov-300 rounded px-3 py-2 text-sm"
            required
          />
          <p v-if="form.errors.pdf_file" class="text-red-600 text-xs mt-1">{{ form.errors.pdf_file }}</p>
        </div>

        <div class="flex space-x-3 pt-2">
          <button type="submit" :disabled="form.processing" class="btn btn-primary">
            Save Draft
          </button>
          <Link :href="route('documents.index')" class="btn btn-secondary">
            Cancel
          </Link>
        </div>
      </form>
    </div>
  </AuthenticatedLayout>
</template>

<script setup lang="ts">
import AuthenticatedLayout from '@/Layouts/AuthenticatedLayout.vue';
import { Link, useForm, usePage } from '@inertiajs/vue3';
import { route } from 'ziggy-js';
import type { Category, Department } from '@/Types';

const pageProps = usePage<{ categories: Category[]; departments: Department[] }>().props;
const categories = pageProps.categories || [];
const departments = pageProps.departments || [];

const form = useForm({
  title: '',
  category_id: categories[0]?.id || '',
  department_id: '' as string | number,
  pdf_file: null as File | null,
});

const submit = () => {
  form.post(route('documents.store'));
};
</script>