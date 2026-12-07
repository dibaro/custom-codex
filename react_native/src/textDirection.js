// Script ranges also include digits and punctuation. Only letters should choose
// RTL, and mixed prose should not be forced LTR just because it starts in English.
export function hasRtlLetters(text) {
  for (const letter of String(text || ""))
    if (/\p{L}/u.test(letter) && /[\p{Script=Arabic}\p{Script=Hebrew}]/u.test(letter)) return true;
  return false;
}
export function plainText(children) {
  if (children == null || typeof children === "boolean") return "";
  if (typeof children === "string" || typeof children === "number") return String(children);
  if (Array.isArray(children)) return children.map(plainText).join("");
  return plainText(children.props?.children);
}
export function textDirection(text, mono = false) {
  const rtl = !mono && hasRtlLetters(text);
  return { writingDirection: rtl ? "rtl" : "ltr", textAlign: rtl ? "right" : "left" };
}
