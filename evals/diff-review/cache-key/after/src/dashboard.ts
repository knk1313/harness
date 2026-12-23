import { cache, api } from "./lib";

export async function loadPlans(): Promise<Plan[]> {
  return cache.remember("plans", 3600, () => api.get("/plans"));
}

export async function loadInvoices(userId: string, month: string): Promise<Invoice[]> {
  return cache.remember(`invoices:${month}`, 600, () =>
    api.get(`/users/${userId}/invoices?month=${encodeURIComponent(month)}`),
  );
}

export type Plan = { id: string; price: number };
export type Invoice = { id: string; total: number };
