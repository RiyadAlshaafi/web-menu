// The vendor checks the deployed guest site before moving any cafe.
export function GET(): Response {
  return Response.json({ protocol: 1, routing: true }, { headers: { "Cache-Control": "no-store" } });
}
