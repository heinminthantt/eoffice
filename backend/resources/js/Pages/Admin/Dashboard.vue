<template>
  <AuthenticatedLayout>
    <h1 class="text-2xl font-bold text-gov-800 mb-6">Administrator Dashboard</h1>

    <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4 mb-8">
      <div class="bg-white border border-gov-300 p-5">
        <p class="text-gov-500 text-xs font-medium uppercase tracking-wide">Total Documents</p>
        <p class="text-3xl font-bold text-gov-800 mt-1">{{ stats.total_documents }}</p>
      </div>
      <div class="bg-white border border-gov-300 p-5">
        <p class="text-gov-500 text-xs font-medium uppercase tracking-wide">Pending Review</p>
        <p class="text-3xl font-bold text-gov-800 mt-1">{{ stats.pending_review }}</p>
      </div>
      <div class="bg-white border border-gov-300 p-5">
        <p class="text-gov-500 text-xs font-medium uppercase tracking-wide">Reviewed Today</p>
        <p class="text-3xl font-bold text-gov-800 mt-1">{{ stats.reviewed_today }}</p>
      </div>
      <div class="bg-white border border-gov-300 p-5">
        <p class="text-gov-500 text-xs font-medium uppercase tracking-wide">Unread Notifications</p>
        <p class="text-3xl font-bold text-gov-800 mt-1">{{ stats.unread_notifications }}</p>
      </div>
    </div>

    <div class="flex space-x-4">
      <Link :href="route('admin.inbox')" class="btn btn-primary">
        Open Inbox
      </Link>
      <Link :href="route('admin.categories.index')" class="btn btn-secondary">
        Manage Categories
      </Link>
      <Link :href="route('admin.departments.index')" class="btn btn-secondary">
        Manage Departments
      </Link>
    </div>
  </AuthenticatedLayout>
</template>

<script setup lang="ts">
import AuthenticatedLayout from '@/Layouts/AuthenticatedLayout.vue';
import { Link } from '@inertiajs/vue3';
import { route } from 'ziggy-js';

defineProps<{
  stats: {
    total_documents: number;
    pending_review: number;
    reviewed_today: number;
    unread_notifications: number;
  };
}>();
</script>