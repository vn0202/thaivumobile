<script setup lang="ts">defineProps<{ of: Record<string, { text: string, tone?: string }>, value?: string | null }>()</script>
<template><span v-if="value" class="tag" :class="of[value]?.tone">{{ of[value]?.text ?? value }}</span></template>
