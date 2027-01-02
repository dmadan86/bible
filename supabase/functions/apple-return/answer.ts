/** What Apple sends and the app has a use for. */
const wanted = ["code", "id_token", "user", "state", "error"];

/**
 * Android has no Sign in with Apple of its own, so the app opens Apple's page
 * in the browser. Apple posts its answer here, and this hands it to the app
 * and to no other. Nothing is kept or written down. The app and the accounts
 * service check the answer; here it is only passed on.
 */
export async function answer(request: Request): Promise<Response> {
  if (request.method !== "POST") {
    return new Response("Only Apple calls this.", {
      status: 405,
      headers: { Allow: "POST" },
    });
  }
  let form: FormData;
  try {
    form = await request.formData();
  } catch {
    return new Response("Not a form.", { status: 400 });
  }
  const passed = new URLSearchParams();
  for (const name of wanted) {
    const value = form.get(name);
    if (typeof value === "string") passed.set(name, value);
  }
  if (!passed.has("code") && !passed.has("error")) {
    return new Response("Not an answer of Apple.", { status: 400 });
  }
  return new Response(null, {
    status: 307,
    headers: {
      Location: `intent://callback?${passed}` +
        "#Intent;package=app.waves.bible;scheme=signinwithapple;end",
      "Cache-Control": "no-store",
      "Referrer-Policy": "no-referrer",
    },
  });
}
