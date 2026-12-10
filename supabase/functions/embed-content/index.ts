// Turns the text of new posts and tours into vectors for the similar-content ranking (migration similar_content,
// ADR 0007), with Supabase's built-in gte-small model: no outside service, nothing leaves Supabase. Asks the database
// for what still waits, embeds a few texts, stores them, and stops; pg_cron calls it again every minute while
// anything waits. Called with the service role key only; any other role is turned away.
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2.45.4";
import { callerRole } from "../_shared/caller_role.ts";

type Waiting = { subject_type: "post" | "tour"; subject_id: string; content: string };

const model = new Supabase.ai.Session("gte-small");
// A function gets about 2 seconds of CPU time per call, and the model needs some of it per text, so each call embeds a
// few texts, saving every small batch at once so nothing done is lost when the limit cuts a call short.
const batchSize = 5;
const maxPerCall = 10;

Deno.serve(async (request) => {
  if (callerRole(request) !== "service_role") return new Response("Forbidden", { status: 403 });
  const supabase = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);
  let embedded = 0;
  let failed = 0;
  try {
    const next = await supabase.rpc("content_to_embed", { max_rows: maxPerCall });
    if (next.error) throw next.error;
    const waiting = next.data as Waiting[];
    for (let start = 0; start < waiting.length; start += batchSize) {
      const rows = [];
      for (const item of waiting.slice(start, start + batchSize)) {
        try {
          const embedding = await model.run(item.content, { mean_pool: true, normalize: true });
          rows.push({ subject_type: item.subject_type, subject_id: item.subject_id, embedding: JSON.stringify(embedding) });
        } catch {
          // One text the model cannot read must not stop the rest; it is tried again next call.
          failed += 1;
        }
      }
      const saved = await supabase.rpc("save_content_embeddings", { rows });
      if (saved.error) throw saved.error;
      embedded += rows.length;
    }
  } catch (error) {
    return Response.json({ embedded, error: (error as Error).message }, { status: 500 });
  }
  return Response.json({ embedded, failed });
});
