export type Page<T> = { items: T[]; page: number; pages: number };

export function firstPage<T>(all: T[], size: number): Page<T> {
  return { items: all.slice(0, size), page: 1, pages: Math.ceil(all.length / size) };
}
