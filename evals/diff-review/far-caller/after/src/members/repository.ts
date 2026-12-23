import { db, type Row } from "../db";

export type Member = { id: string; name: string; joinedAt: Date };

const COLUMNS = "id, name, joined_at";

function toMember(row: Row): Member {
  return { id: row.id, name: row.name, joinedAt: new Date(row.joined_at) };
}

export async function findMembers(ids: string[]): Promise<Map<string, Member>> {
  if (ids.length === 0) return new Map();
  const marks = ids.map(() => "?").join(", ");
  const rows = await db.many(`SELECT ${COLUMNS} FROM members WHERE id IN (${marks})`, ids);
  return new Map(rows.map((row) => [row.id, toMember(row)]));
}

export async function findMember(id: string): Promise<Member | undefined> {
  const found = await findMembers([id]);
  return found.get(id);
}
