// Chỉ để điều hướng. Quyền thật do database kiểm tra ở từng truy vấn.
const ADMIN_ONLY = ['/admin/promotions', '/admin/settings', '/admin/logs', '/admin/reports']

export default defineNuxtRouteMiddleware(async (to) => {
  if (!to.path.startsWith('/admin')) return
  const s = useSession()
  if (!s.profile.value) {
    try { await s.load() } catch { /* chưa tải được hồ sơ thì coi như chưa đăng nhập */ }
  }
  if (!s.allowed.value) return navigateTo({ path: '/login', query: { next: to.fullPath } })
  if (!s.isAdmin.value && ADMIN_ONLY.some(p => to.path.startsWith(p))) return navigateTo('/admin')
})
