// StepLock photo-check server (Cloudflare Worker).
//
// The app sends a JPEG plus today's challenge id. This server adds the Anthropic API key
// (Cloudflare secret ANTHROPIC_API_KEY, never in the app), asks Claude what the photo
// shows, and decides pass/fail itself. Every message the user sees is written here, so
// wording stays short and consistent and never mentions how the check works.
//
// Deploy: cd server && npx wrangler deploy
// Raw fetch instead of the Anthropic SDK so the file has no dependencies.

const APP_TOKEN = "cb8b3212ca3e85d631766a53d2ce0d55"; // must match ServerConfig.swift
const MODEL = "claude-haiku-5-5";
const MAX_IMAGE_BASE64 = 3_000_000; // ~2.2 MB JPEG; the app sends ~200 KB

// Must match Challenge.all in StepLock/Challenge.swift (same ids and titles).
const CHALLENGES = {
  tree: {
    title: "a tree",
    rule: "A tree growing outdoors: its trunk, or a large part of it. Bushes and potted plants do not count.",
  },
  red: {
    title: "something red",
    rule: "Any object outdoors that is clearly red (a car, stop sign, flower, door, bin, etc.). Orange, pink, maroon, and reddish-brown brick do not count.",
  },
  sign: {
    title: "a sign",
    rule: "An outdoor sign of any kind: street sign, traffic sign, shop sign, or park sign.",
  },
  flower: {
    title: "a flower",
    rule: "At least one real flower or blossom, growing outdoors (including blossoms on trees or bushes). Artificial or printed flowers do not count.",
  },
  mailbox: {
    title: "a mailbox",
    rule: "A mailbox or postbox outdoors: a home mailbox on a post or wall, a blue USPS collection box, or a red postbox.",
  },
  yellow: {
    title: "something yellow",
    rule: "Any object outdoors that is clearly yellow (a flower, sign, road line, leaf, car, etc.). Gold, beige and orange do not count.",
  },
  grass: {
    title: "grass",
    rule: "Real grass growing outdoors: a lawn, field, or patch of grass. Green, dry, or brown grass all count. Artificial turf does not count.",
  },
  bike: {
    title: "a bike",
    rule: "A bicycle, parked or being ridden. E-bikes count. Motorcycles, scooters and exercise bikes do not count.",
  },
  rock: {
    title: "a rock",
    rule: "Natural rocks or stones outdoors, including boulders, gravel, river stones, and decorative garden rocks. Concrete, pavement and bricks do not count.",
  },
  blue: {
    title: "something blue",
    rule: "Any object outdoors that is clearly blue (a car, sign, door, bin, etc.). The sky and water do not count; it must be a thing.",
  },
  leaf: {
    title: "a leaf",
    rule: "One or more real leaves clearly visible, on a plant or on the ground. Grass blades do not count.",
  },
};

const CHEERS = [
  "Found it! Enjoy the fresh air.",
  "Nice find! Keep exploring.",
  "Spot on. Enjoy the outdoors!",
  "That's the one. Nice work!",
  "Got it! Fresh air looks good on you.",
];

const SCHEMA = {
  type: "object",
  properties: {
    observations: { type: "string" },
    photo_of_screen_or_print: { type: "boolean" },
    taken_outdoors: { type: "boolean" },
    target_visible: { type: "boolean" },
  },
  required: ["observations", "photo_of_screen_or_print", "taken_outdoors", "target_visible"],
  additionalProperties: false,
};

function buildPrompt(challenge) {
  return `You check photos for "Touch Grass", a daily challenge in an app that rewards people for going outside.

Today's challenge: find ${challenge.title}.
What counts: ${challenge.rule}

Look carefully at the whole photo, including small details in the background, then fill in:
- observations: one or two plain sentences listing what is in the photo and where the target is (or that it is missing). This is for logging only.
- photo_of_screen_or_print: true if this is a photo of a screen (monitor, laptop, phone, tablet or TV: look for pixels, moiré patterns, bezels, glare, or interface elements) or of a printed, framed, or drawn picture, rather than a real scene.
- taken_outdoors: true if the camera was outdoors when the photo was taken. A view through a window from inside counts as false. Indoor scenes, including houseplants, are false.
- target_visible: true if the challenge target, as defined above, is clearly visible anywhere in the photo, even if small. Judge only against the definition; do not be stricter or looser than it.

Answer with JSON only.`;
}

const json = (body, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { "content-type": "application/json" },
  });

async function askClaude(env, image, challenge) {
  const request = {
    method: "POST",
    headers: {
      "content-type": "application/json",
      "x-api-key": env.ANTHROPIC_API_KEY,
      "anthropic-version": "2026-10-21",
    },
    body: JSON.stringify({
      model: MODEL,
      max_tokens: 4096,
      output_config: {
        effort: "medium",
        format: { type: "json_schema", schema: SCHEMA },
      },
      messages: [
        {
          role: "user",
          content: [
            { type: "image", source: { type: "base64", media_type: "image/jpeg", data: image } },
            { type: "text", text: buildPrompt(challenge) },
          ],
        },
      ],
    }),
  };

  // Retry briefly on rate limits and server hiccups so a busy moment doesn't fail the user.
  for (let attempt = 0; attempt < 3; attempt++) {
    const response = await fetch("https://api.anthropic.com/v1/messages", request);
    if (response.ok) return response.json();
    const retryable = response.status === 429 || response.status >= 500;
    console.log("Claude error", response.status, await response.text().catch(() => ""));
    // A 400 means the photo itself couldn't be used (corrupt, unsupported, too big).
    if (response.status === 400) return { badImage: true };
    if (!retryable || attempt === 2) return null;
    await new Promise((resolve) => setTimeout(resolve, 800 * (attempt + 1)));
  }
  return null;
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    if (request.method === "GET" && url.pathname === "/") {
      return json({ ok: true, keyConfigured: Boolean(env.ANTHROPIC_API_KEY), challenges: Object.keys(CHALLENGES) });
    }
    if (request.method !== "POST" || url.pathname !== "/verify") {
      return json({ error: "Not found" }, 404);
    }
    if (request.headers.get("x-steplock-app") !== APP_TOKEN) {
      return json({ error: "Unauthorized" }, 401);
    }
    if (!env.ANTHROPIC_API_KEY) {
      return json({ error: "The photo check isn't set up yet." }, 500);
    }

    let body;
    try {
      body = await request.json();
    } catch {
      return json({ error: "Something went wrong. Try again." }, 400);
    }
    const { image, challenge: challengeId } = body ?? {};
    if (typeof image !== "string" || image.length === 0) {
      return json({ error: "Couldn't read that photo. Try another one." }, 400);
    }
    if (image.length > MAX_IMAGE_BASE64) {
      return json({ error: "That photo is too large. Try another one." }, 400);
    }
    const challenge = Object.hasOwn(CHALLENGES, challengeId) ? CHALLENGES[challengeId] : null;
    if (!challenge) {
      return json({ error: "Update StepLock to get today's challenge." }, 400);
    }

    const data = await askClaude(env, image, challenge);
    if (!data) {
      return json({ error: "The photo check is busy. Try again in a moment." }, 502);
    }
    if (data.badImage) {
      return json({ error: "Couldn't read that photo. Try another one." }, 400);
    }
    if (data.stop_reason === "refusal") {
      return json({ passed: false, reason: "Try a different photo." });
    }

    const text = (data.content || [])
      .filter((block) => block.type === "text")
      .map((block) => block.text)
      .join("");
    let result;
    try {
      result = JSON.parse(text);
    } catch {
      console.log("Unparseable reply", text);
      return json({ error: "Something went wrong. Try again." }, 502);
    }
    console.log("Check", challengeId, JSON.stringify(result));

    if (result.photo_of_screen_or_print) {
      return json({ passed: false, reason: "Take a real photo outside, not of a screen." });
    }
    if (!result.taken_outdoors) {
      return json({ passed: false, reason: `Head outside and find ${challenge.title}.` });
    }
    if (!result.target_visible) {
      return json({ passed: false, reason: `Look for ${challenge.title} in your photo.` });
    }
    const cheer = CHEERS[Math.floor(Math.random() * CHEERS.length)];
    return json({ passed: true, reason: cheer });
  },
};
