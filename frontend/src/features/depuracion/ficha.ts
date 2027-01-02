export function isPlaceholderCi(value: string | null) {
  return Boolean(value && /^0[0.\s-]*$|^[.\s-]+0[0.\s-]*$/.test(value.trim()))
}
