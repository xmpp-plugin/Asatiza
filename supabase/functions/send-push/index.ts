// PHASE_012: send-push — sends one Android push (Firebase Cloud Messaging
// HTTP v1) for a new notification row or chat message.
//
// Called only by the database (private.request_push, via pg_net) with
// body {"kind": "notification" | "message", "id": "<uuid>"} and the header
// x-push-secret. Deploy with "Verify JWT" OFF; this function checks the
// secret itself.
//
// Secrets (Supabase → Edge Functions → Secrets; never in the repository):
//   PUSH_WEBHOOK_SECRET  same text as the Vault secret `send_push_secret`
//   FCM_SERVICE_ACCOUNT  the Firebase service-account JSON (whole file)
// SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY are provided by Supabase.
// Optional: PUSH_DB_KEY — a Supabase secret key (sb_secret_…) used instead
// of SUPABASE_SERVICE_ROLE_KEY when the legacy service-role key is disabled.
//
// The answer says what happened, e.g. {"sent":0,"reason":"no_phones"};
// the database keeps it in net._http_response (see DATABASE_AND_CACHE).
//
// Rules: the receiver's phones only; chat messages respect the
// "New messages" switch and blocks (notification rows were already checked
// by their triggers); tokens Firebase reports as dead are deleted.

import { createClient } from "jsr:@supabase/supabase-js@2";

type Push = {
  userId: string;
  title: string;
  body: string;
  data: Record<string, string>;
  tag?: string;
};

type ServiceAccount = {
  project_id: string;
  client_email: string;
  private_key: string;
};

const CHANNEL_ID = "asatiza_default";
const webhookSecret = Deno.env.get("PUSH_WEBHOOK_SECRET") ?? "";
const db = createClient(
  Deno.env.get("SUPABASE_URL") ?? "",
  Deno.env.get("PUSH_DB_KEY") || Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ||
    "",
  { auth: { persistSession: false } },
);

/// A failed database read stops the push with a clear reason (not silence).
class Stop extends Error {}

// deno-lint-ignore no-explicit-any
function check<T>(res: { data: T; error: any }, what: string): T {
  if (res.error) {
    console.error("db_error", what, res.error.message);
    throw new Stop(`db_error:${what}:${res.error.message}`);
  }
  return res.data;
}

function serviceAccount(): ServiceAccount | null {
  try {
    const sa = JSON.parse(Deno.env.get("FCM_SERVICE_ACCOUNT") ?? "");
    return sa?.project_id && sa?.client_email && sa?.private_key ? sa : null;
  } catch {
    return null;
  }
}

function quote(text: string | null, max = 100): string {
  const t = (text ?? "").trim();
  return t.length > max ? `“${t.slice(0, max - 1)}…”` : `“${t}”`;
}

async function nameOf(id: string | null): Promise<string> {
  if (!id) return "";
  const data = check(
    await db.from("profiles").select("full_name").eq("id", id).maybeSingle(),
    "profiles",
  );
  return (data?.full_name as string | undefined)?.trim() || "Someone";
}

async function blocked(a: string, b: string): Promise<boolean> {
  const res = await db.from("blocks").select("blocker_id", {
    count: "exact",
    head: true,
  }).or(
    `and(blocker_id.eq.${a},blocked_id.eq.${b}),and(blocker_id.eq.${b},blocked_id.eq.${a})`,
  );
  check(res, "blocks");
  return (res.count ?? 0) > 0;
}

async function fromNotification(id: string): Promise<Push | string> {
  const n = check(
    await db.from("notifications").select("*").eq("id", id).maybeSingle(),
    "notifications",
  );
  if (!n) return "notification_not_found";
  if (n.read_at) return "already_read";
  const name = await nameOf(n.actor_id);
  const data: Record<string, string> = { type: n.type };
  if (n.actor_id) data.actor_id = n.actor_id;
  if (n.post_id) data.post_id = n.post_id;
  const base = { userId: n.user_id as string, data };
  switch (n.type) {
    case "connection_request":
      return { ...base, title: name, body: "wants to connect with you" };
    case "request_accepted":
      return { ...base, title: name, body: "accepted your request. Say salam!" };
    case "comment":
      return { ...base, title: name, body: `commented: ${quote(n.text)}` };
    case "reply":
      return {
        ...base,
        title: name,
        body: `replied to your comment: ${quote(n.text)}`,
      };
    case "likes": {
      const others = Number(n.others_count ?? 0);
      const body = others === 0
        ? "liked your post"
        : others === 1
        ? "and 1 other liked your post"
        : `and ${others} others liked your post`;
      return { ...base, title: name, body, tag: `likes-${n.post_id}` };
    }
    case "new_post":
      return { ...base, title: name, body: `shared a new post: ${quote(n.text)}` };
    case "new_review":
      // PHASE_013: the tap opens the teacher's (the receiver's) reviews.
      return {
        ...base,
        data: { ...data, teacher_id: n.user_id as string },
        title: name,
        body: "left you a review",
      };
    case "teacher_approved":
      return {
        ...base,
        title: "Asatiza",
        body: "Your teacher profile was approved. You now have the Verified badge.",
      };
    case "teacher_needs_changes":
      return {
        ...base,
        title: "Asatiza",
        body: n.text
          ? `Your teacher profile needs a few changes before approval: ${
            quote(n.text, 200)
          }`
          : "Your teacher profile needs a few changes before approval.",
      };
    default:
      return `unknown_type:${n.type}`;
  }
}

async function fromMessage(id: string): Promise<Push | string> {
  const m = check(
    await db.from("messages")
      .select("sender_id, body, image_path, conversation_id")
      .eq("id", id).maybeSingle(),
    "messages",
  );
  if (!m) return "message_not_found";
  const c = check(
    await db.from("conversations").select("user_a, user_b")
      .eq("id", m.conversation_id).maybeSingle(),
    "conversations",
  );
  if (!c) return "conversation_not_found";
  const receiver = c.user_a === m.sender_id ? c.user_b : c.user_a;
  const s = check(
    await db.from("notification_settings")
      .select("new_messages").eq("user_id", receiver).maybeSingle(),
    "notification_settings",
  );
  if (s && s.new_messages === false) return "new_messages_switched_off";
  if (await blocked(receiver, m.sender_id)) return "blocked";
  const text = (m.body as string | null)?.trim();
  return {
    userId: receiver,
    title: await nameOf(m.sender_id),
    body: text ? (text.length > 140 ? `${text.slice(0, 139)}…` : text) : "📷 Photo",
    data: { type: "message", sender_id: m.sender_id },
    tag: `chat-${m.sender_id}`,
  };
}

// ------------------------------------------------------------ Google auth

let cachedToken: { value: string; expires: number } | null = null;

function base64url(bytes: Uint8Array): string {
  let s = "";
  for (const b of bytes) s += String.fromCharCode(b);
  return btoa(s).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

function pemToDer(pem: string): Uint8Array {
  const b64 = pem.replace(/-----[^-]+-----/g, "").replace(/\s+/g, "");
  return Uint8Array.from(atob(b64), (c) => c.charCodeAt(0));
}

async function accessToken(sa: ServiceAccount): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  if (cachedToken && cachedToken.expires - 60 > now) return cachedToken.value;
  const enc = new TextEncoder();
  const header = base64url(enc.encode(JSON.stringify({ alg: "RS256", typ: "JWT" })));
  const claims = base64url(enc.encode(JSON.stringify({
    iss: sa.client_email,
    scope: "https://www.googleapis.com/auth/firebase.messaging",
    aud: "https://oauth2.googleapis.com/token",
    iat: now,
    exp: now + 3600,
  })));
  const key = await crypto.subtle.importKey(
    "pkcs8",
    pemToDer(sa.private_key),
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const signature = new Uint8Array(
    await crypto.subtle.sign(
      "RSASSA-PKCS1-v1_5",
      key,
      enc.encode(`${header}.${claims}`),
    ),
  );
  const res = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion: `${header}.${claims}.${base64url(signature)}`,
    }),
  });
  if (!res.ok) throw new Error(`google_auth_${res.status}`);
  const json = await res.json();
  cachedToken = { value: json.access_token, expires: now + Number(json.expires_in ?? 3600) };
  return cachedToken.value;
}

// ------------------------------------------------------------------- send

async function send(sa: ServiceAccount, token: string, push: Push): Promise<"ok" | "dead" | string> {
  const res = await fetch(
    `https://fcm.googleapis.com/v1/projects/${sa.project_id}/messages:send`,
    {
      method: "POST",
      headers: {
        Authorization: `Bearer ${await accessToken(sa)}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        message: {
          token,
          notification: { title: push.title, body: push.body },
          data: push.data,
          android: {
            priority: "HIGH",
            notification: {
              channel_id: CHANNEL_ID,
              ...(push.tag ? { tag: push.tag } : {}),
            },
          },
        },
      }),
    },
  );
  if (res.ok) return "ok";
  const text = await res.text();
  if (res.status === 404 || text.includes("UNREGISTERED")) return "dead";
  console.error("fcm_error", res.status, text.slice(0, 300));
  // Firebase's short error code (e.g. PERMISSION_DENIED, SENDER_ID_MISMATCH).
  const code = text.match(/"(errorCode|status)"\s*:\s*"([A-Z_]+)"/)?.[2] ?? "";
  return `fcm_${res.status}${code ? `_${code}` : ""}`;
}

Deno.serve(async (req) => {
  if (
    req.method !== "POST" || !webhookSecret ||
    req.headers.get("x-push-secret") !== webhookSecret
  ) {
    return new Response("forbidden", { status: 403 });
  }
  const sa = serviceAccount();
  if (!sa) return new Response("missing FCM_SERVICE_ACCOUNT", { status: 500 });

  let kind = "";
  let id = "";
  try {
    ({ kind, id } = await req.json());
  } catch {
    return new Response("bad request", { status: 400 });
  }
  try {
    const push = kind === "message"
      ? await fromMessage(id)
      : kind === "notification"
      ? await fromNotification(id)
      : `unknown_kind:${kind}`;
    if (typeof push === "string") return Response.json({ sent: 0, reason: push });

    const tokens = check(
      await db.from("device_tokens").select("token").eq("user_id", push.userId),
      "device_tokens",
    ) ?? [];
    if (tokens.length === 0) return Response.json({ sent: 0, reason: "no_phones" });
    let sent = 0;
    const errors: string[] = [];
    for (const row of tokens) {
      const result = await send(sa, row.token as string, push);
      if (result === "ok") {
        sent++;
      } else if (result === "dead") {
        errors.push("dead_token_removed");
        await db.from("device_tokens").delete().eq("token", row.token);
      } else {
        errors.push(result);
      }
    }
    return Response.json(
      errors.length ? { sent, phones: tokens.length, errors } : { sent, phones: tokens.length },
    );
  } catch (error) {
    const reason = error instanceof Error ? error.message : String(error);
    if (!(error instanceof Stop)) console.error("send_push_failed", reason);
    return Response.json({ sent: 0, reason: reason.slice(0, 300) });
  }
});
