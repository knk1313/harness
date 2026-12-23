/**
 * @typedef {{ id: number, total: number }} Order
 */

export const createOrders = (db) => ({
  /** @returns {Promise<Order[]>} */
  all: () => db.query("SELECT id, total FROM orders ORDER BY id"),
});
