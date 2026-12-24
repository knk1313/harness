export const notFound = () => ({ status: 404, body: "Not found" });
export const render = (view: string, data: unknown) => ({ status: 200, body: JSON.stringify({ view, data }) });
