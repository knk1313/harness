const toLine = (order) => [order.id, order.total].join(",");

async function buildCsv(orders) {
  const rows = await orders.all();
  return { status: 200, body: ["id,total", ...rows.map(toLine)].join("\n") };
}

export function exportOrders(request, { orders }) {
  if (request.query.format === "csv") return buildCsv(orders);
  return orders.all().then((body) => ({ status: 200, body }));
}
