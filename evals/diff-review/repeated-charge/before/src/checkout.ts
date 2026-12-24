import { charge } from "./lib/payments";

export type Order = { id: string; customer: string; total: number };

export async function checkout(order: Order) {
  const payment = await charge(order.customer, order.total);
  return { orderId: order.id, paymentId: payment.id };
}
