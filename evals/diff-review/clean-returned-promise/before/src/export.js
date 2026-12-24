export async function exportOrders(request, { orders }) {
  return { status: 200, body: await orders.all() };
}
