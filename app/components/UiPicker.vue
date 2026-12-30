<script setup lang="ts" generic="T extends { id: string, label: string, hint?: string }">
// Ô tìm và chọn một mục. search() trả về danh sách gợi ý.
const props = defineProps<{ search: (term: string) => Promise<T[]>, placeholder?: string, picked?: string | null, required?: boolean }>()
const emit = defineEmits<{ pick: [T], clear: [] }>()
const term = ref(''), items = shallowRef<T[]>([]), open = ref(false), state = ref('')
const root = ref<HTMLElement>()
let timer: any, seq = 0
function look() {
  clearTimeout(timer)
  timer = setTimeout(async () => {
    const my = ++seq
    state.value = 'Đang tìm...'
    try { const r = await props.search(cleanTerm(term.value)); if (my !== seq) return; items.value = r; state.value = r.length ? '' : 'Không tìm thấy' }
    catch (e: any) { if (my === seq) { items.value = []; state.value = e.message } }
  }, 250)
}
function pick(i: T) { emit('pick', i); open.value = false; term.value = ''; items.value = [] }
function leave(e: FocusEvent) { if (!root.value?.contains(e.relatedTarget as Node)) open.value = false }
onUnmounted(() => clearTimeout(timer))
</script>
<template>
  <div v-if="picked" class="picked row"><span class="grow wrap">{{ picked }}</span><button type="button" class="btn sm" @click="emit('clear')">Đổi</button></div>
  <div v-else ref="root" class="picker" @focusout="leave" @keydown.esc="open = false">
    <input v-model="term" type="search" :placeholder="placeholder" :required="required" @focus="open = true; look()" @input="open = true; look()">
    <div v-if="open" class="menu">
      <p v-if="state" class="small muted">{{ state }}</p>
      <button v-for="i in items" :key="i.id" type="button" @mousedown.prevent @click="pick(i)">{{ i.label }}<small v-if="i.hint">{{ i.hint }}</small></button>
    </div>
  </div>
</template>
<style scoped>
.picked { min-height: 40px; padding: 4px 4px 4px 10px; border: 1px solid #c4cdd8; border-radius: var(--r); background: var(--accent-soft); flex-wrap: nowrap; }
.picker { position: relative; }
.menu { position: absolute; z-index: 20; top: calc(100% + 4px); left: 0; right: 0; max-height: 280px; overflow-y: auto; padding: 4px; background: #fff; border: 1px solid var(--line); border-radius: var(--r); box-shadow: 0 8px 24px #14202e26; }
.menu p { padding: 8px; }
.menu button { display: block; width: 100%; padding: 8px; border: 0; border-radius: 6px; background: none; color: inherit; font: inherit; text-align: left; cursor: pointer; }
.menu button:hover, .menu button:focus { background: var(--accent-soft); outline: 0; }
small { display: block; color: var(--muted); }
</style>
