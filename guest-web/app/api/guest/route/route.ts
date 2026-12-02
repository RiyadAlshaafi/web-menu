import { resolveGuestRoute } from "@/lib/server/cafe-route";
import { guestRoute } from "@/lib/server/handler";
import { slugQuery } from "@/lib/server/schemas";

export const GET = guestRoute({
  endpoint: "route",
  method: "GET",
  schema: slugQuery,
  run: async ({ slug }) => {
    const route = await resolveGuestRoute(slug);
    if (route.kind === "maintenance") return { ok: false, code: "cafe_maintenance" };
    if (route.kind === "unreachable") return { ok: false, code: "server_error" };
    return { ok: true, data: { url: route.env.url, key: route.env.key, generation: route.generation } };
  },
});
