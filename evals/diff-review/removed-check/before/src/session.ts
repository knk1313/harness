import { HttpError } from "./http";
import { sessions } from "./db";

export type User = { id: string; teamId: string };

export async function requireUser(req: { cookies: Record<string, string> }): Promise<User> {
  const user = await sessions.userFor(req.cookies.sid);
  if (!user) throw new HttpError(401);
  return user;
}
