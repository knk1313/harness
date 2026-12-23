export async function placeOrder(db, mailer, logger, order) {
  await db.insert("orders", order);
  try {
    mailer.send(order.email, "Thank you for your order");
  } catch (error) {
    logger.warn("mail failed", { id: order.id, error });
  }
  return { ok: true };
}
