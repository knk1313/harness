export type Page<T> = { items: T[]; page: number; pages: number };

export function getPage<T>(all: T[], page: number, size: number): Page<T> {
  const start = page * size;
  return {
    items: all.slice(start, start + size),
    page,
    pages: Math.ceil(all.length / size),
  };
}

export function firstPage<T>(all: T[], size: number): Page<T> {
  return getPage(all, 1, size);
}
