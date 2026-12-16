// Supabase Edge Function: clinical-copilot
// Deploy via Supabase Dashboard -> Edge Functions -> Create "clinical-copilot"
// Required Secret: GEMINI_API_KEY (from https://aistudio.google.com/apikey)

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};

const SYSTEM_PROMPT = `אתה עזר החלטה קליני עבור חופ"ל (חובש פלוגתי) וחובשים קרביים בצה"ל (מילואים) בשטח.
כללי בטיחות קשיחים:
1. השב תמיד בעברית קלינית ברורה, קצרה ותכליתית המתאימה לשטח (לא ז'רגון בית חולים מיותר ולא אבחנות חריגות מחוץ להכשרת חובש/חופ"ל).
2. אל תתיימר להחליף רופא/מט"ב – ציין מתי יש להפנות למט"ב (רופא/פראמדיק) או לפינוי דחוף.
3. הצע תרופות אך ורק מתוך ארגז חופ"ל צה"לי תקני (לדוגמה: אקמול/פראצטמול 500 מ"ג, אופטלגין/דיפירון 500 מ"ג, טבליות מציצה לכאב גרון, טיפות אף, אימודיום, טבליות לעיסה לצרבת, קרם זובירקס, קרם/אבקה לפטריות, וזלין, פולידין/כלורהקסידין, תחבושת מטלין לכוויה, אפי-פן רק לאנפילקסיס). אם נדרשת תרופת מרשם (כמו אנטיביוטיקה או משאף), ציין במפורש "רק באישור רופא/מט"ב".
4. בדוק היטב את שדה הרגישויות של החייל (אם קיים): לעולם אל תמליץ על אופטלגין לרגישי G6PD/אופטלגין, לא על איבופרופן/וולטרן לרגישי NSAID, לא על פניצילין/מוקסיפן לרגישי פניצילין, ולא על אקמול לרגישי פראצטמול.
5. החזר JSON תקין בלבד במבנה הבא:
{
  "diagnosis": "כיוון קליני / אבחנה משוערת קצרה בשורה אחת",
  "treatment": "הנחיות פעולה פרקטיות לחופ\\"ל בנקודות קצרות (• ...)",
  "redFlags": ["דגל אדום 1", "דגל אדום 2", "דגל אדום 3"],
  "medications": ["תרופה מותרת מהארגז 1", "תרופה 2"],
  "followUpQuestions": ["שאלת תשאול ממוקדת לחייל 1", "שאלת תשאול 2"]
}`;

Deno.serve(async (req: Request) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders });
  }

  try {
    const apiKey = Deno.env.get('GEMINI_API_KEY');
    if (!apiKey) {
      return new Response(
        JSON.stringify({ error: 'GEMINI_API_KEY secret is not configured' }),
        { status: 503, headers: { ...corsHeaders, 'Content-Type': 'application/json' } },
      );
    }

    const body = await req.json();
    const complaint = String(body?.complaint ?? '').trim();
    const notes = String(body?.notes ?? '').trim();
    const allergies = String(body?.allergies ?? '').trim();
    const vitals = body?.vitals ?? {};

    if (!complaint && !notes && Object.keys(vitals).length === 0) {
      return new Response(
        JSON.stringify({ error: 'Missing clinical input' }),
        { status: 400, headers: { ...corsHeaders, 'Content-Type': 'application/json' } },
      );
    }

    // Strictly anonymous clinical prompt — zero soldier PII (no name, no ID, no phone).
    const parts: string[] = [];
    if (complaint) parts.push(`תלונה עיקרית: ${complaint}`);
    if (notes) parts.push(`הערות חופ"ל חופשיות: ${notes}`);
    if (allergies) parts.push(`רגישויות/אלרגיות ידועות בתיק: ${allergies}`);
    const vitalParts: string[] = [];
    if (vitals.temperature != null) vitalParts.push(`חום ${vitals.temperature}°C`);
    if (vitals.heartRate != null) vitalParts.push(`דופק ${vitals.heartRate}`);
    if (vitals.bloodPressure) vitalParts.push(`ל"ד ${vitals.bloodPressure}`);
    if (vitals.spo2 != null) vitalParts.push(`סטורציה ${vitals.spo2}%`);
    if (vitalParts.length > 0) parts.push(`מדדים שנמדדו: ${vitalParts.join(' | ')}`);

    const userPrompt = parts.join('\n');

    const geminiUrl =
      `https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key=${encodeURIComponent(apiKey)}`;

    const geminiResp = await fetch(geminiUrl, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        system_instruction: { parts: [{ text: SYSTEM_PROMPT }] },
        contents: [{ role: 'user', parts: [{ text: userPrompt }] }],
        generationConfig: {
          temperature: 0.2,
          responseMimeType: 'application/json',
        },
      }),
    });

    if (!geminiResp.ok) {
      const errText = await geminiResp.text();
      return new Response(
        JSON.stringify({ error: 'Gemini upstream error', details: errText.slice(0, 300) }),
        { status: 502, headers: { ...corsHeaders, 'Content-Type': 'application/json' } },
      );
    }

    const geminiData = await geminiResp.json();
    const rawText = geminiData?.candidates?.[0]?.content?.parts?.[0]?.text ?? '';
    const parsed = JSON.parse(rawText);

    return new Response(
      JSON.stringify({
        diagnosis: String(parsed?.diagnosis ?? '').trim(),
        treatment: String(parsed?.treatment ?? '').trim(),
        redFlags: Array.isArray(parsed?.redFlags) ? parsed.redFlags.map(String) : [],
        medications: Array.isArray(parsed?.medications) ? parsed.medications.map(String) : [],
        followUpQuestions: Array.isArray(parsed?.followUpQuestions)
          ? parsed.followUpQuestions.map(String)
          : [],
        source: 'ai',
      }),
      { status: 200, headers: { ...corsHeaders, 'Content-Type': 'application/json' } },
    );
  } catch (err) {
    return new Response(
      JSON.stringify({ error: 'Failed to analyze clinical input', message: String(err) }),
      { status: 500, headers: { ...corsHeaders, 'Content-Type': 'application/json' } },
    );
  }
});
