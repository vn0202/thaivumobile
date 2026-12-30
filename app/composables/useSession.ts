type Profile = { id: string, email: string, full_name: string | null, role: 'admin' | 'staff' | 'customer', is_active: boolean }

export function useSession() {
  const db = useDb()
  const profile = useState<Profile | null>('profile', () => null)
  const isAdmin = computed(() => profile.value?.role === 'admin')

  async function load() {
    const { data } = await db.auth.getSession()
    if (!data.session) { profile.value = null; return null }
    profile.value = await q<Profile | null>(db.from('profiles').select('id,email,full_name,role,is_active').eq('id', data.session.user.id).maybeSingle())
    return profile.value
  }
  const allowed = computed(() => !!profile.value?.is_active && ['admin', 'staff'].includes(profile.value.role))
  async function signOut() {
    await db.auth.signOut({ scope: 'local' })
    profile.value = null
    await navigateTo('/login')
  }
  return { profile, isAdmin, allowed, load, signOut }
}
