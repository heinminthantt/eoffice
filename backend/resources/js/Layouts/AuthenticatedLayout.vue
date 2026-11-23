<template>
  <div class="min-h-screen bg-gov-50">
    <!-- Mobile top bar -->
    <header class="md:hidden sticky top-0 z-40 flex items-center gap-3 h-14 px-3 bg-gov-800 text-white">
      <button @click="navOpen = true" class="w-11 h-11 grid place-items-center rounded hover:bg-gov-700" aria-label="Open menu">
        <svg viewBox="0 0 24 24" width="22" height="22" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round"><path d="M3 6h18M3 12h18M3 18h18"/></svg>
      </button>
      <span class="font-semibold truncate">Document Review</span>
      <div class="ml-auto flex items-center gap-1">
        <TextSizeToggle />
        <Link :href="route('logout')" method="post" class="w-11 h-11 grid place-items-center rounded hover:bg-gov-700" title="Log out">
          <svg viewBox="0 0 24 24" width="20" height="20" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M9 21H5a2 2 0 01-2-2V5a2 2 0 012-2h4"/><path d="M16 17l5-5-5-5M21 12H9"/></svg>
        </Link>
      </div>
    </header>

    <!-- Drawer backdrop (phones only; tablets get the real sidebar) -->
    <div v-if="navOpen" class="fixed inset-0 z-50 md:hidden">
      <div class="absolute inset-0 bg-black/50" @click="navOpen = false"></div>
      <aside class="absolute left-0 top-0 bottom-0 w-72 max-w-[85vw] bg-gov-800 text-white overflow-y-auto shadow-2xl">
        <div class="flex items-center justify-between px-4 py-3 border-b border-white/10">
          <span class="font-semibold text-sm">Menu</span>
          <button @click="navOpen = false" class="w-11 h-11 grid place-items-center rounded hover:bg-gov-700" aria-label="Close menu">
            <svg viewBox="0 0 24 24" width="20" height="20" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round"><path d="M18 6L6 18M6 6l12 12"/></svg>
          </button>
        </div>

        <nav class="px-3 py-4 space-y-1">
          <template v-for="item in visibleItems" :key="item.label">
            <p v-if="item.heading" class="section-label px-3 pt-4 pb-1 !text-gov-400">{{ item.heading }}</p>
            <Link
              v-else
              :href="item.href"
              class="flex items-center gap-3 px-3 py-3 rounded-lg text-sm font-medium text-gov-200 hover:bg-white/10 hover:text-white"
              :class="{ 'bg-primary-600 !text-white': isActive(item) }"
              @click="navOpen = false"
            >
              <span class="shrink-0" v-html="item.svg"></span>
              <span>{{ item.label }}</span>
              <span v-if="item.badge" class="ml-auto inline-grid place-items-center min-w-6 h-6 px-1.5 rounded-full bg-red-500 text-white text-[11px] font-bold">{{ item.badge > 99 ? '99+' : item.badge }}</span>
            </Link>
          </template>
        </nav>
      </aside>
    </div>

    <!-- Persistent sidebar: phones hidden, tablets & up visible -->
    <aside class="hidden md:flex fixed left-0 top-0 bottom-0 w-56 xl:w-60 flex-col bg-gov-800 text-white z-30">
      <div class="px-4 py-4 border-b border-white/10 flex items-center gap-2.5">
        <span class="w-9 h-9 rounded bg-primary-600 grid place-items-center font-black text-sm shrink-0">SDR</span>
        <div class="leading-tight min-w-0">
          <p class="font-semibold text-sm text-white truncate">Document Review</p>
          <p class="text-[10px] uppercase tracking-wider text-gov-400">Secure · Internal</p>
        </div>
      </div>

      <nav class="flex-1 overflow-y-auto px-2.5 py-3">
        <template v-for="item in visibleItems" :key="item.label">
          <p v-if="item.heading" class="section-label px-2 pt-4 pb-1.5 !text-gov-400">{{ item.heading }}</p>
          <Link
            v-else
            :href="item.href"
            class="mb-0.5 flex items-center gap-3 px-3 py-2.5 rounded-lg text-sm font-medium text-gov-200 hover:bg-white/10 hover:text-white transition-colors"
            :class="{ 'bg-primary-600 !text-white shadow-sm': isActive(item) }"
          >
            <span class="shrink-0" v-html="item.svg"></span>
            <span>{{ item.label }}</span>
            <span v-if="item.badge" class="ml-auto inline-grid place-items-center min-w-6 h-6 px-1.5 rounded-full bg-red-500 text-white text-[11px] font-bold">{{ item.badge > 99 ? '99+' : item.badge }}</span>
          </Link>
        </template>
      </nav>

      <div class="px-4 py-3 border-t border-white/10">
        <TextSizeToggle class="!text-gov-200" />
        <p class="mt-2 text-[10px] text-gov-500">Secure Document Review · internal use only</p>
      </div>
    </aside>

    <!-- Main column -->
    <div class="md:pl-56 xl:pl-60 flex flex-col min-h-screen">
      <!-- Utility bar -->
      <div class="sticky top-0 z-20 flex items-center justify-end gap-2 h-12 px-4 sm:px-6 bg-white/90 backdrop-blur border-b border-gov-200">
        <TextSizeToggle class="hidden sm:inline-flex" />
        <div class="flex items-center gap-2 pl-3 border-l border-gov-200">
          <span class="w-8 h-8 rounded-full bg-primary-600 text-white text-xs font-bold grid place-items-center">{{ initials }}</span>
          <span class="hidden sm:inline text-sm text-gov-700 max-w-40 truncate">{{ user?.name }}</span>
          <span class="hidden md:inline text-[10px] uppercase tracking-wide bg-gov-100 text-gov-600 rounded px-1.5 py-0.5">{{ user?.role }}</span>
        </div>
        <Link
          :href="route('logout')"
          method="post"
          class="inline-flex items-center gap-1.5 text-sm text-gov-500 hover:text-gov-800 px-2 py-1.5 rounded hover:bg-gov-100"
          title="Log out"
        >
          <svg viewBox="0 0 24 24" width="16" height="16" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M9 21H5a2 2 0 01-2-2V5a2 2 0 012-2h4"/><path d="M16 17l5-5-5-5M21 12H9"/></svg>
          <span class="hidden sm:inline">Log out</span>
        </Link>
      </div>

      <main class="flex-1 px-3 sm:px-6 lg:px-8 py-5 lg:py-8 w-full max-w-7xl mx-auto">
        <slot />
      </main>

      <footer class="px-6 pb-5 pt-1 text-[11px] text-gov-400">
        Secure Document Review · internal use only
      </footer>
    </div>
  </div>
</template>

<script setup lang="ts">
import { Link, usePage } from '@inertiajs/vue3';
import { route } from 'ziggy-js';
import { computed, ref, watch } from 'vue';
import TextSizeToggle from '@/Components/UI/TextSizeToggle.vue';

const page = usePage<{
  auth: { user?: { name?: string; role?: string } | null };
  unreadNotificationsCount: number;
}>();

const user = computed(() => page.props.auth.user);
const unread = computed(() => Number(page.props.unreadNotificationsCount ?? 0));
const isAdmin = computed(() => user.value?.role === 'admin');

const navOpen = ref(false);

// Close the drawer whenever navigation happens
watch(() => page.url, () => {
  navOpen.value = false;
});

interface NavItem {
  heading?: string;
  label?: string;
  href?: string;
  svg?: string;
  activePrefixes?: string[];
  exact?: boolean;
  homeActive?: boolean;
  badge?: number;
}

const path = (name: string): string => {
  try {
    return route(name).replace(window.location.origin, '') || '/';
  } catch {
    return '#';
  }
};

function svgWrap(paths: string): string {
  return `<svg viewBox="0 0 24 24" width="18" height="18" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">${paths}</svg>`;
}

const items = computed<NavItem[]>(() => {
  const list: NavItem[] = [];

  if (isAdmin.value) {
    list.push(
      { label: 'Inbox', href: path('admin.inbox'), svg: svgWrap('<path d="M22 12h-6l-2 3h-4l-2-3H2"/><path d="M5.45 5.11L2 12v6a2 2 0 002 2h16a2 2 0 002-2v-6l-3.45-6.89A2 2 0 0015.76 4H8.24a2 2 0 00-1.79 1.11z"/>'), activePrefixes: ['/admin/inbox', '/dashboard'], homeActive: true, badge: unread.value },
      { label: 'All Documents', href: path('documents.index'), svg: svgWrap('<path d="M14 2H6a2 2 0 00-2 2v16a2 2 0 002 2h12a2 2 0 002-2V8z"/><path d="M14 2v6h6M16 13H8m8 4H8"/>'), activePrefixes: ['/documents'] },
      { label: 'Notifications', href: path('notifications.index'), svg: svgWrap('<path d="M18 8A6 6 0 006 8c0 7-3 9-3 9h18s-3-2-3-9"/><path d="M13.73 21a2 2 0 01-3.46 0"/>'), activePrefixes: ['/notifications'] },
      { heading: 'System administration' },
      { label: 'Categories', href: path('admin.categories.index'), svg: svgWrap('<circle cx="12" cy="12" r="3"/><path d="M19.4 15a1.65 1.65 0 00.33 1.82l.06.06a2 2 0 010 2.83 2 2 0 01-2.83 0l-.06-.06a1.65 1.65 0 00-1.82-.33 1.65 1.65 0 00-1 1.51V21a2 2 0 01-2 2 2 2 0 01-2-2v-.09A1.65 1.65 0 009 19.4a1.65 1.65 0 00-1.82.33l-.06.06a2 2 0 01-2.83 0 2 2 0 010-2.83l.06-.06a1.65 1.65 0 00.33-1.82 1.65 1.65 0 00-1.51-1H3a2 2 0 01-2-2 2 2 0 012-2h.09A1.65 1.65 0 004.6 9a1.65 1.65 0 00-.33-1.82l-.06-.06a2 2 0 010-2.83 2 2 0 012.83 0l.06.06a1.65 1.65 0 001.82.33H9a1.65 1.65 0 001-1.51V3a2 2 0 012-2 2 2 0 012 2v.09a1.65 1.65 0 001 1.51 1.65 1.65 0 001.82-.33l.06-.06a2 2 0 012.83 0 2 2 0 010 2.83l-.06.06a1.65 1.65 0 00-.33 1.82V9a1.65 1.65 0 001.51 1H21a2 2 0 012 2 2 2 0 01-2 2h-.09a1.65 1.65 0 00-1.51 1z"/>'), activePrefixes: ['/admin/categories'] },
      { label: 'Departments', href: path('admin.departments.index'), svg: svgWrap('<path d="M17 21v-8H7v8M7 3v5h8"/><path d="M3 21h18M5 21V7l8-4v18"/>'), activePrefixes: ['/admin/departments'] },
    );
  } else {
    list.push(
      { label: 'Home', href: path('dashboard'), svg: svgWrap('<path d="M3 9l9-7 9 7v11a2 2 0 01-2 2H5a2 2 0 01-2-2z"/><path d="M9 22V12h6v10"/>'), activePrefixes: ['/dashboard'], exact: true, homeActive: true },
      { label: 'My Documents', href: path('documents.index'), svg: svgWrap('<path d="M14 2H6a2 2 0 00-2 2v16a2 2 0 002 2h12a2 2 0 002-2V8z"/><path d="M14 2v6h6M16 13H8m8 4H8"/>'), activePrefixes: ['/documents'] },
      { label: 'New Document', href: path('documents.create'), svg: svgWrap('<circle cx="12" cy="12" r="10"/><path d="M12 8v8M8 12h8"/>'), activePrefixes: ['/documents/create'] },
      { label: 'Notifications', href: path('notifications.index'), svg: svgWrap('<path d="M18 8A6 6 0 006 8c0 7-3 9-3 9h18s-3-2-3-9"/><path d="M13.73 21a2 2 0 01-3.46 0"/>'), activePrefixes: ['/notifications'], badge: unread.value },
    );
  }

  return list;
});

const visibleItems = computed<NavItem[]>(() => {
  const out: NavItem[] = [];
  let lastHadHeading = false;
  for (const item of items.value) {
    if ('heading' in item && item.heading && !lastHadHeading) {
      // Skip leading headings; only separate groups
      if (out.length === 0) continue;
    }
    if ('heading' in item) {
      out.push(item);
      lastHadHeading = true;
    } else {
      out.push(item);
      lastHadHeading = false;
    }
  }
  return out;
});

const initials = computed(() =>
  (user.value?.name ?? '')
    .split(/\s+/)
    .filter(Boolean)
    .slice(0, 2)
    .map((part) => part[0]!.toUpperCase())
    .join('')
);

function isActive(item: { href?: string; activePrefixes?: string[]; exact?: boolean; homeActive?: boolean }): boolean {
  if (!item.href) return false;
  const url = String(page.url);
  if (url === '/') return Boolean(item.homeActive);
  if (item.exact) return url === item.href;
  if (item.activePrefixes) {
    return item.activePrefixes.some((prefix) => url === prefix || url.startsWith(prefix + '/'));
  }
  return url === item.href || url.startsWith(item.href + '/');
}
</script>
