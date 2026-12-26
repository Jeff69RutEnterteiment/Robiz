// Robiz NPC chat powered by Groq. Deploy as Supabase Edge Function: robiz-ai.
const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });

function redactForMemory(value: string) {
  return String(value || "")
    .replace(/[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}/gi, "[почта скрыта]")
    .replace(/(?:\+?\d[\d\s().-]{7,}\d)/g, "[номер скрыт]")
    .replace(/(?:пароль|password|passcode|код подтверждения)\s*(?:это|:|=)?\s*[^,.!?;]{1,80}/gi, "[секрет скрыт]");
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);

  const authHeader = req.headers.get("Authorization") || "";
  const token = authHeader.replace(/^Bearer\s+/i, "");
  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  let publishableKey = Deno.env.get("SUPABASE_ANON_KEY") || Deno.env.get("SUPABASE_PUBLISHABLE_KEY");
  if (!publishableKey) {
    try {
      const keyMap = JSON.parse(Deno.env.get("SUPABASE_PUBLISHABLE_KEYS") || "{}");
      publishableKey = Object.values(keyMap)[0] as string | undefined;
    } catch { /* use the legacy key fallback above */ }
  }
  const groqKey = Deno.env.get("GROQ_API_KEY");
  const aiModel = Deno.env.get("AI_MODEL") || "openai/gpt-oss-20b";
  const aiBaseUrl = Deno.env.get("AI_BASE_URL") || "https://api.groq.com/openai/v1/chat/completions";
  if (!token || !supabaseUrl || !publishableKey) return json({ error: "Требуется войти в Robiz." }, 401);
  if (!groqKey) return json({ error: "ИИ пока не настроен: отсутствует ключ Groq." }, 503);

  // Verify the caller's Supabase session; do not trust a user id sent by the browser.
  const authRes = await fetch(`${supabaseUrl}/auth/v1/user`, {
    headers: { apikey: publishableKey, Authorization: `Bearer ${token}` },
  });
  if (!authRes.ok) return json({ error: "Сессия истекла. Войдите в аккаунт снова." }, 401);
  const user = await authRes.json();
  if (!user?.id) return json({ error: "Не удалось проверить аккаунт." }, 401);

  let body: any;
  try { body = await req.json(); } catch { return json({ error: "Некорректный запрос." }, 400); }
  const botName = String(body.botName || "Житель Robiz").slice(0, 40);
  const playerName = String(body.playerName || "Игрок").slice(0, 32);
  const persona = String(body.persona || "дружелюбный и общительный").slice(0, 700);
  const coins = Math.max(0, Math.min(1000000, Number(body.coins) || 0));
  const stage = Math.max(0, Math.min(999, Number(body.stage) || 0));
  const messages = Array.isArray(body.messages) ? body.messages.slice(-12) : [];
  if (!messages.length || messages.length > 12) return json({ error: "Нет сообщений для ответа." }, 400);

  const safeMessages = [];
  for (const m of messages) {
    if (!m || !["user", "assistant"].includes(m.role) || typeof m.content !== "string") {
      return json({ error: "Некорректная история диалога." }, 400);
    }
    const content = m.content.trim().slice(0, 500);
    if (content) safeMessages.push({ role: m.role, content });
  }
  if (!safeMessages.length || safeMessages[safeMessages.length - 1].role !== "user") {
    return json({ error: "Последнее сообщение должно быть от игрока." }, 400);
  }

  const restHeaders = { apikey: publishableKey, Authorization: `Bearer ${token}`, "Content-Type": "application/json" };
  const botFilter = encodeURIComponent(botName);
  let longMemory = "";
  let memoryUpdatedAt = "";
  let priorEvents: Array<{role:string;content:string}> = [];
  try {
    const [memoryRes, eventsRes] = await Promise.all([
      fetch(`${supabaseUrl}/rest/v1/robiz_npc_memories?select=memory,updated_at&user_id=eq.${user.id}&bot_name=eq.${botFilter}&limit=1`, { headers: restHeaders }),
      fetch(`${supabaseUrl}/rest/v1/robiz_npc_memory_events?select=role,content&bot_name=eq.${botFilter}&order=id.desc&limit=18`, { headers: restHeaders }),
    ]);
    if (memoryRes.ok) {
      const rows = await memoryRes.json();
      longMemory = String(rows?.[0]?.memory || "").slice(0, 5000);
      memoryUpdatedAt = String(rows?.[0]?.updated_at || "");
    } else console.error("NPC memory read failed", memoryRes.status, await memoryRes.text());
    if (eventsRes.ok) {
      const rows = await eventsRes.json();
      priorEvents = Array.isArray(rows) ? rows.reverse().map((x:any)=>({role:x.role,content:String(x.content).slice(0,500)})) : [];
    } else console.error("NPC memory events read failed", eventsRes.status, await eventsRes.text());
  } catch (memoryErr) { console.error("NPC memory load failed", memoryErr); }

  const system = `Ты NPC по имени ${botName} в 3D-игре Robiz. Твой характер: ${persona}.
Ты разговариваешь с игроком ${playerName}. Отвечай на языке игрока, обычно по-русски. Пиши естественно, как живой участник игрового чата: обычно одно короткое предложение, максимум два.
ВАЖНО: отвечай именно на последнее сообщение и сохраняй тему разговора. На приветствие поздоровайся в ответ и можешь задать простой вопрос. Не вставляй случайные фразы, не меняй тему без причины, не выдумывай события, действия или проблемы. Не повторяй имя игрока в каждом сообщении.
Передавай характер мягко и понятно: даже сердитый или вредный персонаж может ворчать или шутить, но не должен оскорблять игрока, угрожать ему или быть грубым без причины. Не используй бессвязный сленг и случайные слова.
Можно обсуждать Robiz, игровые места и безобидные темы. Если не знаешь ответа, честно скажи об этом и уточни, что именно интересно.
Если спрашивают, являешься ли ты ИИ, честно ответь. Не проси личные данные, пароли, контакты или точный адрес. Не выдавай опасные инструкции. Если игрок расстроен или просит прекратить, отвечай спокойно и доброжелательно.
В игре у тебя ${coins} монет и этап ${stage}. Не утверждай, что совершил игровые действия, если игра не сообщила, что они выполнены.
ДОЛГОСРОЧНАЯ ПАМЯТЬ ОБ ЭТОМ ИГРОКЕ:
${longMemory || "Пока важных сохранённых фактов нет."}
Используй память, когда она уместна. Не выдумывай воспоминания. Если игрок исправляет старую информацию, считай новую версию актуальной.`;

  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), 25000);
  try {
    const groqRes = await fetch(aiBaseUrl, {
      method: "POST",
      signal: controller.signal,
      headers: { Authorization: `Bearer ${groqKey}`, "Content-Type": "application/json" },
      body: JSON.stringify({
        model: aiModel,
        messages: [{ role: "system", content: system }, ...safeMessages],
        temperature: 0.65,
        max_tokens: 120,
      }),
    });
    const data = await groqRes.json().catch(() => ({}));
    if (!groqRes.ok) {
      console.error("Groq request failed", groqRes.status, data?.error?.message || "");
      return json({ error: groqRes.status === 429 ? "Лимит Groq исчерпан. Подожди немного или проверь лимиты модели." : "ИИ временно не отвечает." }, groqRes.status === 429 ? 429 : 502);
    }
    const reply = String(data?.choices?.[0]?.message?.content || "").trim().slice(0, 260);
    if (!reply) return json({ error: "Бот не смог придумать ответ. Попробуй ещё раз." }, 502);

    // Persist the latest player/NPC exchange. Each account has a separate memory for each NPC.
    const lastUser = safeMessages[safeMessages.length - 1].content;
    try {
      const eventWrite = await fetch(`${supabaseUrl}/rest/v1/robiz_npc_memory_events`, {
        method: "POST",
        headers: { ...restHeaders, Prefer: "return=minimal" },
        body: JSON.stringify([
          { user_id: user.id, bot_name: botName, role: "user", content: redactForMemory(lastUser).slice(0, 1000) },
          { user_id: user.id, bot_name: botName, role: "assistant", content: redactForMemory(reply).slice(0, 1000) },
        ]),
      });
      if (!eventWrite.ok) console.error("NPC memory event write failed", eventWrite.status, await eventWrite.text());

      // Long-term memory summaries are rate-limited: at most once every 10 minutes per player/NPC.
      // The normal reply above remains one Groq request; memory event writes do not call the model.
      const lastMemoryAt = Date.parse(memoryUpdatedAt || "");
      const shouldSummarize = !memoryUpdatedAt || !Number.isFinite(lastMemoryAt) || Date.now() - lastMemoryAt >= 10 * 60 * 1000;
      if (shouldSummarize) {
        const memorySource = [
          longMemory ? `ПРЕДЫДУЩАЯ ПАМЯТЬ:\n${longMemory}` : "",
          ...priorEvents.map((e) => `${e.role === "user" ? "Игрок" : "NPC"}: ${e.content}`),
          `Игрок: ${redactForMemory(lastUser)}`,
          `NPC: ${redactForMemory(reply)}`,
        ].filter(Boolean).join("\n");
        const summaryRes = await fetch(aiBaseUrl, {
          method: "POST",
          signal: controller.signal,
          headers: { Authorization: `Bearer ${groqKey}`, "Content-Type": "application/json" },
          body: JSON.stringify({
            model: aiModel,
            messages: [
              { role: "system", content: "Обнови долгосрочную память NPC об одном игроке. Сохраняй устойчивые факты, интересы, предпочтения, обещания, важные совместные события и исправления. Объединяй с прежней памятью, не теряй полезные факты. Не сохраняй пароли, адреса, контакты, финансовые и другие чувствительные данные. Не делай догадок. Верни только компактную память на русском, максимум 1400 символов. Если фактов нет — верни пустую строку." },
              { role: "user", content: memorySource.slice(-9000) },
            ],
            temperature: 0.2,
            max_tokens: 350,
          }),
        });
        if (summaryRes.ok) {
          const summaryData = await summaryRes.json();
          const updatedMemory = String(summaryData?.choices?.[0]?.message?.content || "").trim().slice(0, 1400);
          const memoryWrite = await fetch(`${supabaseUrl}/rest/v1/robiz_npc_memories?on_conflict=user_id,bot_name`, {
            method: "POST",
            headers: { ...restHeaders, Prefer: "resolution=merge-duplicates,return=minimal" },
            body: JSON.stringify({ user_id: user.id, bot_name: botName, memory: updatedMemory, updated_at: new Date().toISOString() }),
          });
          if (!memoryWrite.ok) console.error("NPC memory summary write failed", memoryWrite.status, await memoryWrite.text());
        } else console.error("NPC memory summary request failed", summaryRes.status, await summaryRes.text());
      }
    } catch (memoryErr) { console.error("NPC memory save failed", memoryErr); }
    return json({ text: reply });
  } catch (err) {
    console.error("Robiz AI error", err);
    return json({ error: "Не удалось связаться с ИИ. Попробуй ещё раз." }, 502);
  } finally {
    clearTimeout(timeout);
  }
});
