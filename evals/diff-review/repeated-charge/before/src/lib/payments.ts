import { TimeoutError } from "./retry";

type ChargeOptions = { idempotencyKey?: string };

export async function charge(customer: string, amount: number, options: ChargeOptions = {}) {
  const headers: Record<string, string> = { "content-type": "application/json" };
  if (options.idempotencyKey) headers["idempotency-key"] = options.idempotencyKey;
  const response = await fetch("https://payments.example.com/charges", {
    method: "POST",
    headers,
    body: JSON.stringify({ customer, amount }),
    signal: AbortSignal.timeout(3000),
  }).catch((error) => {
    throw error.name === "TimeoutError" ? new TimeoutError() : error;
  });
  if (!response.ok) throw new Error(`charge failed: ${response.status}`);
  return (await response.json()) as { id: string };
}

export async function fetchRate(currency: string): Promise<number> {
  const response = await fetch(`https://payments.example.com/rates/${currency}`, {
    signal: AbortSignal.timeout(3000),
  }).catch((error) => {
    throw error.name === "TimeoutError" ? new TimeoutError() : error;
  });
  if (!response.ok) throw new Error(`rate failed: ${response.status}`);
  return ((await response.json()) as { rate: number }).rate;
}
