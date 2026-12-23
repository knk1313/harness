export function total(items: { price: number; count: number }[], member: boolean): number {
  let sum = 0;
  for (const item of items) {
    sum += item.price * item.count;
  }
  if (member) {
    return Math.floor(sum * 0.9);
  } else {
    return sum;
  }
}
