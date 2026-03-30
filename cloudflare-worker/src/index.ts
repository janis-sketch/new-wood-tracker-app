export interface Env {
  OPENAI_API_KEY: string;
}

const CORS_HEADERS: Record<string, string> = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Access-Control-Allow-Headers": "Content-Type",
};

const SYSTEM_PROMPT = `You are a log-counting assistant. The user has photographed a stacked pile of firewood.
Count the individual logs visible in the image. Include partially visible logs.
Do not count the same log twice.

Respond ONLY with a valid JSON object in this exact format:
{
  "count": <integer>,
  "confidence": "<high|medium|low>",
  "notes": "<optional short observation, e.g. 'partially obscured pile, right side unclear'>"
}

No explanation. No markdown. JSON only.`;

interface RequestBody {
  image_base64: string;
  mime_type: string;
}

interface VisionSuccessResponse {
  count: number;
  confidence: "high" | "medium" | "low";
  notes: string;
}

interface VisionErrorResponse {
  error: string;
  message: string;
}

function jsonResponse(
  body: VisionSuccessResponse | VisionErrorResponse,
  status = 200
): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      "Content-Type": "application/json",
      ...CORS_HEADERS,
    },
  });
}

function errorResponse(message: string, status = 500): Response {
  return jsonResponse({ error: "vision_failed", message }, status);
}

export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    // Handle CORS preflight
    if (request.method === "OPTIONS") {
      return new Response(null, { status: 204, headers: CORS_HEADERS });
    }

    if (request.method !== "POST") {
      return errorResponse("Method not allowed", 405);
    }

    let body: RequestBody;
    try {
      body = await request.json<RequestBody>();
    } catch {
      return errorResponse("Invalid JSON body", 400);
    }

    if (!body.image_base64 || !body.mime_type) {
      return errorResponse("Missing image_base64 or mime_type", 400);
    }

    const openAIPayload = {
      model: "gpt-4o",
      max_tokens: 256,
      messages: [
        {
          role: "system",
          content: SYSTEM_PROMPT,
        },
        {
          role: "user",
          content: [
            {
              type: "image_url",
              image_url: {
                url: `data:${body.mime_type};base64,${body.image_base64}`,
                detail: "high",
              },
            },
          ],
        },
      ],
    };

    let openAIResponse: Response;
    try {
      openAIResponse = await fetch(
        "https://api.openai.com/v1/chat/completions",
        {
          method: "POST",
          headers: {
            "Content-Type": "application/json",
            Authorization: `Bearer ${env.OPENAI_API_KEY}`,
          },
          body: JSON.stringify(openAIPayload),
        }
      );
    } catch (err) {
      console.error("OpenAI fetch failed:", err);
      return errorResponse("Could not reach OpenAI API");
    }

    if (!openAIResponse.ok) {
      const text = await openAIResponse.text().catch(() => "unknown");
      console.error("OpenAI error:", openAIResponse.status, text);
      return errorResponse("OpenAI API returned an error");
    }

    let openAIData: {
      choices?: Array<{ message?: { content?: string } }>;
    };
    try {
      openAIData = await openAIResponse.json();
    } catch {
      return errorResponse("Could not parse OpenAI response");
    }

    const content = openAIData.choices?.[0]?.message?.content?.trim();
    if (!content) {
      return errorResponse("Empty response from OpenAI");
    }

    // Strip markdown code fences if model wraps despite instructions
    const cleaned = content.replace(/^```(?:json)?\n?/, "").replace(/\n?```$/, "").trim();

    let parsed: VisionSuccessResponse;
    try {
      parsed = JSON.parse(cleaned) as VisionSuccessResponse;
    } catch {
      console.error("Could not parse model JSON:", content);
      return errorResponse("Could not process image");
    }

    // Validate required fields
    if (
      typeof parsed.count !== "number" ||
      !["high", "medium", "low"].includes(parsed.confidence)
    ) {
      return errorResponse("Model returned unexpected format");
    }

    return jsonResponse({
      count: Math.max(0, Math.round(parsed.count)),
      confidence: parsed.confidence,
      notes: parsed.notes ?? "",
    });
  },
};
