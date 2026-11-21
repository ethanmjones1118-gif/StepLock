# StepLock photo-check server

A tiny Cloudflare Worker that holds your Anthropic API key and checks Touch Grass photos with Claude.
The app never contains the key; it only knows this server's address.

## Deploy (about 5 minutes, free)

1. Sign in or sign up at https://dash.cloudflare.com.
2. Go to **Workers & Pages → Create → Create Worker**, name it `steplock`, then **Deploy**.
3. Click **Edit code**, delete everything, paste all of `worker.js`, then **Deploy**.
4. Open the worker's **Settings → Variables and Secrets → Add**:
   - Type: **Secret**
   - Name: `ANTHROPIC_API_KEY`
   - Value: your key from console.anthropic.com (starts with `sk-ant-api`)
5. Copy the worker address (like `https://steplock.<you>.workers.dev`). Opening it in a browser should show
   `{"ok":true,"keyConfigured":true}`.
6. Put that address in `StepLock/ServerConfig.swift` as `baseURL`, then rebuild the app.

## Keep costs safe

Every photo check is billed to your key. Set a monthly spend limit at
console.anthropic.com → Settings → Limits. The app token in `worker.js` stops casual misuse,
but anyone who takes the app apart could find it.
