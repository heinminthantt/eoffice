<template>
  <div class="min-h-screen flex items-center justify-center bg-gov-100">
    <div class="max-w-md w-full bg-white border border-gov-300 shadow-sm p-8">
      <div class="text-center mb-8">
        <h1 class="text-2xl font-bold text-gov-800">Secure Document Review</h1>
        <p class="text-gov-500 text-sm mt-1">Government Document Management System</p>
      </div>

      <form @submit.prevent="submit" class="space-y-5">
        <div>
          <label class="block text-sm font-medium text-gov-700 mb-1">Email</label>
          <input
            v-model="form.email"
            type="email"
            class="w-full border border-gov-300 rounded px-3 py-2 text-sm focus:outline-none focus:ring-2 focus:ring-primary-500"
            required
          />
          <p v-if="form.errors.email" class="text-red-600 text-xs mt-1">{{ form.errors.email }}</p>
        </div>

        <div>
          <label class="block text-sm font-medium text-gov-700 mb-1">Password</label>
          <input
            v-model="form.password"
            type="password"
            class="w-full border border-gov-300 rounded px-3 py-2 text-sm focus:outline-none focus:ring-2 focus:ring-primary-500"
            required
          />
        </div>

        <button
          type="submit"
          :disabled="form.processing"
          class="w-full btn btn-primary"
        >
          Sign In
        </button>
      </form>

      <div class="mt-6 text-xs text-gov-500 space-y-1">
        <p>Demo accounts:</p>
        <p>admin@sdr.local / SecureAdmin2026!</p>
        <p>fin@sdr.local / SecureUser2026!</p>
      </div>
    </div>
  </div>
</template>

<script setup lang="ts">
import { useForm } from '@inertiajs/vue3';

const form = useForm({
  email: '',
  password: '',
  remember: false,
});

const submit = () => {
  form.post(route('login.post'));
};
</script>