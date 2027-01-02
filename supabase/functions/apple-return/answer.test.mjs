import assert from "node:assert/strict";
import { test } from "node:test";

import { answer } from "./answer.ts";

const post = (fields) =>
  answer(
    new Request("https://example.org", {
      method: "POST",
      body: new URLSearchParams(fields),
    }),
  );

test("hands the answer of Apple to the app alone", async () => {
  const user = '{"name":{"firstName":"Ruth & co;end#"}}';
  const reply = await post({ code: "c", id_token: "a.b", user, other: "x" });
  assert.equal(reply.status, 307);
  const [address, intent, more] = reply.headers.get("location").split("#");
  assert.equal(more, undefined);
  assert.equal(
    intent,
    "Intent;package=app.waves.bible;scheme=signinwithapple;end",
  );
  const passed = new URL(address).searchParams;
  assert.deepEqual(Object.fromEntries(passed), {
    code: "c",
    id_token: "a.b",
    user,
  });
});

test("passes on that the reader changed their mind", async () => {
  const reply = await post({ error: "user_cancelled_authorize" });
  assert.match(reply.headers.get("location"), /\?error=user_cancelled_/);
});

test("turns anything else away", async () => {
  assert.equal((await post({ state: "x" })).status, 400);
  assert.equal((await answer(new Request("https://example.org"))).status, 405);
  const text = { method: "POST", body: "hello" };
  assert.equal((await answer(new Request("https://a.org", text))).status, 400);
});
