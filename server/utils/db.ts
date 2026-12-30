import { createClient } from '@supabase/supabase-js'

/** Khách Supabase quyền service_role: bỏ qua phân quyền, chỉ dùng trong server/ để gọi hàm dành cho khách */
export function serviceDb() {
  const c = useRuntimeConfig()
  if (!c.supabaseServiceKey || !c.public.supabaseUrl) {
    console.error('Thiếu NUXT_SUPABASE_SERVICE_KEY hoặc NUXT_PUBLIC_SUPABASE_URL')
    throw fail(503, 'Web chưa nhận được yêu cầu lúc này, vui lòng gọi cho shop')
  }
  return createClient<any>(c.public.supabaseUrl, c.supabaseServiceKey, { auth: { persistSession: false, autoRefreshToken: false } })
}

export const fail = (statusCode: number, message: string) => createError({ statusCode, message })

/** Gọi hàm trong database. Lỗi tự đặt (P0001) đã là câu tiếng Việt nên trả thẳng cho khách, lỗi khác chỉ ghi vào log. */
export async function callRpc<T>(name: string, args: Record<string, unknown>): Promise<T> {
  const { data, error } = await serviceDb().rpc(name, args)
  if (!error) return data as T
  if (error.code === 'P0001') throw fail(400, error.message)
  console.error(`${name}: ${error.code} ${error.message}`)
  throw fail(500, 'Có lỗi khi xử lý, vui lòng thử lại hoặc gọi cho shop')
}
