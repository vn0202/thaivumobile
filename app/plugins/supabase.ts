import { createClient } from '@supabase/supabase-js'

export default defineNuxtPlugin(() => {
  const { supabaseUrl, supabaseKey } = useRuntimeConfig().public
  if (!supabaseUrl || !supabaseKey) throw new Error('Thiếu NUXT_PUBLIC_SUPABASE_URL hoặc NUXT_PUBLIC_SUPABASE_KEY (xem .env.example)')
  const db = createClient<any>(supabaseUrl, supabaseKey, {
    auth: { persistSession: import.meta.client, autoRefreshToken: import.meta.client, detectSessionInUrl: false }
  })
  return { provide: { db } }
})
