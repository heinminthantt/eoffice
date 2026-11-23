<template>
  <AuthenticatedLayout>
    <div class="flex justify-between items-center mb-6">
      <h1 class="text-2xl font-bold text-gov-800">Notifications</h1>
      <button @click="markAllRead" class="btn btn-secondary text-sm">
        Mark All Read
      </button>
    </div>

    <div class="bg-white border border-gov-300 divide-y divide-gov-200">
      <div
        v-for="notif in notifications.data"
        :key="notif.id"
        :class="notif.is_read ? 'bg-white' : 'bg-primary-50'"
        class="p-4 flex items-start justify-between"
      >
        <div class="flex-1">
          <div class="flex items-center gap-2">
            <span v-if="!notif.is_read" class="w-2 h-2 bg-primary-500 rounded-full"></span>
            <h3 :class="notif.is_read ? 'font-medium text-gov-700' : 'font-semibold text-gov-800'">
              {{ notif.title }}
            </h3>
          </div>
          <p class="text-sm text-gov-600 mt-1">{{ notif.message }}</p>
          <p class="text-xs text-gov-400 mt-1">{{ formatDate(notif.created_at) }}</p>
        </div>
        <div class="flex items-center gap-3 ml-4">
          <button
            v-if="notif.document"
            @click="openNotification(notif)"
            class="text-primary-600 hover:underline text-sm font-medium"
          >
            View
          </button>
          <button
            v-if="!notif.is_read"
            @click="markRead(notif)"
            class="text-gov-500 hover:text-gov-700 text-sm"
          >
            Mark read
          </button>
        </div>
      </div>
      <div v-if="notifications.data.length === 0" class="p-8 text-center text-gov-500">
        No notifications.
      </div>
    </div>
  </AuthenticatedLayout>
</template>

<script setup lang="ts">
import AuthenticatedLayout from '@/Layouts/AuthenticatedLayout.vue';
import { router } from '@inertiajs/vue3';
import { route } from 'ziggy-js';
import type { NotificationItem } from '@/Types';

defineProps<{
  notifications: {
    data: NotificationItem[];
  };
}>();

const markRead = (notif: NotificationItem) => {
  router.post(route('notifications.read', notif.public_id), {}, { preserveScroll: true });
};

const openNotification = (notif: NotificationItem) => {
  const target = route('documents.show', notif.document!.public_id);
  if (!notif.is_read) {
    router.post(route('notifications.read', notif.public_id), {}, {
      preserveScroll: true,
      onFinish: () => router.visit(target),
    });
  } else {
    router.visit(target);
  }
};

const markAllRead = () => {
  router.post(route('notifications.read-all'), {}, { preserveScroll: true });
};

const formatDate = (date: string) => new Date(date).toLocaleString();
</script>