import { findMember } from "../members/repository";
import { render, notFound } from "../http";

export async function showProfile(id: string) {
  const member = await findMember(id);
  if (member === null) return notFound();
  return render("profile", { name: member.name, joined: member.joinedAt });
}
