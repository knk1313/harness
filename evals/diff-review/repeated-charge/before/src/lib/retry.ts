export class TimeoutError extends Error {}

export async function withRetry<T>(work: () => Promise<T>, times = 3): Promise<T> {
  for (let attempt = 1; ; attempt++) {
    try {
      return await work();
    } catch (error) {
      if (!(error instanceof TimeoutError) || attempt >= times) throw error;
      await new Promise((done) => setTimeout(done, 200 * attempt));
    }
  }
}
