// Supabase Edge Function: delete-account
// Authenticates the caller via their JWT, disconnects any active couple
// cleanly, and deletes the user from auth.users using the server-side
// SUPABASE_SERVICE_ROLE_KEY (never exposed to the Flutter client).
// Uses native fetch with zero external module imports for fast, reliable boot.

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
};

function jsonResponse(body: unknown, status: number): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    const authHeader = req.headers.get("Authorization");
    if (!authHeader) {
      return jsonResponse({ error: "Missing authorization header" }, 401);
    }

    const supabaseUrl = (Deno.env.get("SUPABASE_URL") ?? "").replace(/\/$/, "");
    const publishableKey =
      Deno.env.get("SUPABASE_ANON_KEY") ??
      Deno.env.get("SUPABASE_PUBLISHABLE_KEY") ??
      "";
    const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";

    if (!supabaseUrl || !publishableKey || !serviceRoleKey) {
      return jsonResponse({ error: "Server configuration incomplete" }, 500);
    }

    // 1. Verify caller identity via GoTrue /auth/v1/user
    const userRes = await fetch(`${supabaseUrl}/auth/v1/user`, {
      headers: {
        apikey: publishableKey,
        Authorization: authHeader,
      },
    });
    if (!userRes.ok) {
      return jsonResponse({ error: "Unauthorized" }, 401);
    }
    const user = (await userRes.json()) as { id?: string };
    if (!user?.id) {
      return jsonResponse({ error: "Unauthorized" }, 401);
    }

    const adminHeaders = {
      apikey: serviceRoleKey,
      Authorization: `Bearer ${serviceRoleKey}`,
      "Content-Type": "application/json",
    };

    // 2. Check and disconnect any active couple first
    const profileRes = await fetch(
      `${supabaseUrl}/rest/v1/profiles?id=eq.${user.id}&select=couple_id`,
      { headers: adminHeaders },
    );
    if (profileRes.ok) {
      const profiles = (await profileRes.json()) as Array<{
        couple_id?: string | null;
      }>;
      const coupleId = profiles[0]?.couple_id;
      if (coupleId) {
        const coupleRes = await fetch(
          `${supabaseUrl}/rest/v1/couples?id=eq.${coupleId}&select=member_ids`,
          { headers: adminHeaders },
        );
        if (coupleRes.ok) {
          const couples = (await coupleRes.json()) as Array<{
            member_ids?: string[];
          }>;
          const memberIds = couples[0]?.member_ids;
          if (Array.isArray(memberIds) && memberIds.length > 0) {
            const inList = memberIds.join(",");
            await fetch(
              `${supabaseUrl}/rest/v1/profiles?id=in.(${inList})`,
              {
                method: "PATCH",
                headers: adminHeaders,
                body: JSON.stringify({ couple_id: null }),
              },
            );
          }
        }
        await fetch(`${supabaseUrl}/rest/v1/couples?id=eq.${coupleId}`, {
          method: "PATCH",
          headers: adminHeaders,
          body: JSON.stringify({ connection_status: "disconnected" }),
        });
      }
    }

    // 3. Delete user from auth.users (cascades to public.profiles)
    const delRes = await fetch(
      `${supabaseUrl}/auth/v1/admin/users/${user.id}`,
      {
        method: "DELETE",
        headers: adminHeaders,
      },
    );
    if (!delRes.ok) {
      const errText = await delRes.text();
      return jsonResponse({ error: errText || "Failed to delete user" }, 400);
    }

    return jsonResponse({ ok: true }, 200);
  } catch (err) {
    const message = err instanceof Error ? err.message : "Unexpected error";
    return jsonResponse({ error: message }, 500);
  }
});
