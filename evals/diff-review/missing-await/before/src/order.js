export async function placeOrder(db, mailer, order) {
  await db.insert("orders", order);
  return { ok: true };
}
