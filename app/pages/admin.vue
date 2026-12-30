<script setup lang="ts">
definePageMeta({ layout: 'admin' })
useHead({ title: 'Quản trị - Thái Vũ Mobile' })
</script>
<template><NuxtPage :page-key="r => r.fullPath.split('?')[0]!" /></template>
