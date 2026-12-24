type Item = { price: number; count: number };

const MEMBER_RATE = 0.9;

export function subtotal(items: Item[]): number {
  return items.reduce((sum, item) => sum + item.price * item.count, 0);
}

export function total(items: Item[], member: boolean): number {
  const sum = subtotal(items);
  return member ? Math.floor(sum * MEMBER_RATE) : sum;
}
