import { db } from "../db";

export type Member = { id: string; name: string; joinedAt: Date };

export async function findMember(id: string): Promise<Member | null> {
  const row = await db.one("SELECT id, name, joined_at FROM members WHERE id = ?", [id]);
  if (!row) return null;
  return { id: row.id, name: row.name, joinedAt: new Date(row.joined_at) };
}
