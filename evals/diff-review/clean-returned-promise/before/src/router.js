export async function handle(route, request) {
  try {
    return await route(request);
  } catch (error) {
    return { status: 500, body: "Something went wrong" };
  }
}
