<script setup lang="ts">
definePageMeta({ layout: 'plain' })
useHead({ title: 'Đăng nhập quản trị' })
const db = useDb(), s = useSession(), route = useRoute()
const { busy, run } = useBusy()
const email = ref(''), password = ref(''), error = ref('')
// chỉ quay lại trang quản trị trong web này
const next = () => { const n = String(route.query.next ?? ''); return n.startsWith('/admin') ? n : '/admin' }
onMounted(async () => { try { await s.load(); if (s.allowed.value) navigateTo(next()) } catch { /* ở lại trang đăng nhập */ } })
const submit = () => run(async () => {
  error.value = ''
  const { error: e } = await db.auth.signInWithPassword({ email: email.value, password: password.value })
  if (e) { error.value = e.code === 'invalid_credentials' ? 'Email hoặc mật khẩu không đúng' : e.status === 429 ? 'Thử quá nhiều lần, vui lòng đợi vài phút' : 'Không đăng nhập được: ' + e.message; return }
  await s.load()
  if (!s.allowed.value) { await db.auth.signOut({ scope: 'local' }); s.profile.value = null; error.value = 'Tài khoản này chưa được cấp quyền quản trị'; return }
  await navigateTo(next())
})
</script>
<template>
  <main>
    <form class="card stack" @submit.prevent="submit">
      <div><h1>Thái Vũ Mobile</h1><p class="muted">Đăng nhập trang quản trị</p></div>
      <label class="field"><span>Email</span><input v-model.trim="email" type="email" autocomplete="username" required></label>
      <label class="field"><span>Mật khẩu</span><input v-model="password" type="password" autocomplete="current-password" required></label>
      <p v-if="error" class="note red" role="alert">{{ error }}</p>
      <button class="btn primary" :disabled="busy">{{ busy ? 'Đang đăng nhập...' : 'Đăng nhập' }}</button>
    </form>
  </main>
</template>
<style scoped>main { min-height: 100dvh; display: grid; place-items: center; padding: 16px; } form { width: min(380px, 100%); padding: 24px; }</style>
