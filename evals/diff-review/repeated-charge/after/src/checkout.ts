import { charge, fetchRate } from "./lib/payments";
import { withRetry } from "./lib/retry";

export type Order = { id: string; customer: string; total: number; currency: string };

async function totalInYen(order: Order): Promise<number> {
  if (order.currency === "JPY") return order.total;
  const rate = await withRetry(() => fetchRate(order.currency));
  return Math.round(order.total * rate);
}

export async function checkout(order: Order) {
  const amount = await totalInYen(order);
  const payment = await withRetry(() => charge(order.customer, amount));
  return { orderId: order.id, paymentId: payment.id };
}
