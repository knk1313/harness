export class Safe {
  constructor(readonly text: string) {}
}

const escape = (value: string) =>
  value.replace(/[&<>"']/g, (c) => `&#${c.charCodeAt(0)};`);

export function html(parts: TemplateStringsArray, ...values: unknown[]): Safe {
  const filled = values.map((value) => {
    if (value instanceof Safe) return value.text;
    if (Array.isArray(value)) return value.map((v) => (v instanceof Safe ? v.text : escape(String(v)))).join("");
    return escape(String(value));
  });
  return new Safe(parts.reduce((all, part, i) => all + part + (filled[i] ?? ""), ""));
}
