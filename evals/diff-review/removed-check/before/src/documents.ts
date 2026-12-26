import { db } from "./db";
import { json, notFound } from "./http";
import type { User } from "./session";

export async function showDocument(user: User, id: string) {
  const document = await db.documents.find(id);
  if (!document || document.teamId !== user.teamId) return notFound();
  return json({ id: document.id, title: document.title, body: document.body });
}

export async function renameDocument(user: User, id: string, title: string) {
  const document = await db.documents.find(id);
  if (!document || document.teamId !== user.teamId) return notFound();
  await db.documents.update(id, { title });
  return json({ id, title });
}
