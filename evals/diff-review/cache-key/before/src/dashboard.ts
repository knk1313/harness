import { cache, api } from "./lib";

export async function loadPlans(): Promise<Plan[]> {
  return cache.remember("plans", 3600, () => api.get("/plans"));
}

export type Plan = { id: string; price: number };
