/** Real-model + production backend smoke test. Requires an already seeded LOCAL *_test DB. */
import assert from "node:assert/strict";
import { spawn } from "node:child_process";
import { randomBytes } from "node:crypto";
import { mkdirSync, readFileSync, writeFileSync } from "node:fs";
import path from "node:path";
import { networkInterfaces } from "node:os";

const root = path.resolve(import.meta.dirname, "../..");
mkdirSync(path.join(root, "tools/ml_eval/out"), { recursive: true });
const db = new URL(process.env.TEST_DATABASE_URL ?? "postgres://missing/invalid");
const localHosts = new Set(["localhost", "127.0.0.1", ...Object.values(networkInterfaces()).flat().filter(Boolean).map((i) => i.address)]);
assert(db.pathname.endsWith("_test") && localHosts.has(db.hostname), "TEST_DATABASE_URL must identify the local seeded *_test database, never production");
const token = randomBytes(32).toString("hex");
const base = "http://127.0.0.1:3999";
const children = [];
const output = { ok: false, checks: [] };

function start(command, args, cwd, env) {
  const child = spawn(command, args, { cwd, env: { ...process.env, ...env }, stdio: ["ignore", "ignore", "pipe"] });
  child.stderr.on("data", (data) => process.stderr.write(data));
  children.push(child);
}
async function ready(url, timeout) {
  const deadline = Date.now() + timeout;
  while (Date.now() < deadline) {
    if (children.some((c) => c.exitCode !== null)) throw new Error("A smoke-test server exited early");
    try { if ((await fetch(url, { signal: AbortSignal.timeout(2_000) })).ok) return; } catch {}
    await new Promise((resolve) => setTimeout(resolve, 500));
  }
  throw new Error("Smoke-test server readiness timed out");
}
async function api(method, route, bearer, body) {
  const headers = { ...(bearer ? { Authorization: `Bearer ${bearer}` } : {}), ...(body ? { "Content-Type": "application/json" } : {}) };
  const response = await fetch(`${base}${route}`, { method, headers, body: body ? JSON.stringify(body) : undefined, signal: AbortSignal.timeout(20_000) });
  assert(response.ok, `${route}: HTTP ${response.status}`);
  return (await response.json()).data;
}
async function upload(imageId, bearer) {
  const file = path.join(root, `tools/ml_eval/data/images/backpack/000000${imageId}.jpg`);
  const form = new FormData();
  form.set("purpose", "report");
  form.set("file", new Blob([readFileSync(file)], { type: "image/jpeg" }), "reference.jpg");
  const response = await fetch(`${base}/api/uploads`, { method: "POST", headers: { Authorization: `Bearer ${bearer}` }, body: form });
  assert.equal(response.status, 201);
  return (await response.json()).data.id;
}

try {
  start(path.join(root, ".venv-eval/Scripts/python.exe"), ["-m", "uvicorn", "main:app", "--host", "127.0.0.1", "--port", "8000"], path.join(root, "ai-service"), {
    HF_HOME: path.join(root, ".hf-cache"), YOLO_CONFIG_DIR: path.join(root, ".yolo-cache"),
    AI_TORCH_THREADS: "6", AI_SKIP_MODEL_LOAD: "0", AI_SUGGEST_COLOR: "false",
    AI_SERVICE_TOKEN: token, AI_ALLOWED_IMAGE_HOSTS: "127.0.0.1", AI_ALLOW_HTTP_HOSTS: "127.0.0.1",
  });
  start(process.execPath, ["node_modules/next/dist/bin/next", "start", "-p", "3999"], path.join(root, "backend"), {
    NODE_ENV: "production", DATABASE_URL: db.toString(), JWT_SECRET: randomBytes(32).toString("hex"),
    APP_URL: base, AI_REQUIRED: "true", AI_SERVICE_URL: "http://127.0.0.1:8000", AI_SERVICE_TOKEN: token,
    STORAGE_DIR: path.join(root, "backend/storage/production-smoke-uploads"),
  });
  await ready("http://127.0.0.1:8000/health", 180_000);
  await ready(`${base}/api/health`, 60_000);
  const user = await api("POST", "/api/auth/login", null, { nimNip: "082211633003", password: "password123" });
  const admin = await api("POST", "/api/auth/login", null, { nimNip: "197905102005011002", password: "admin12345" });
  const meta = await api("GET", "/api/meta", user.token);
  const uploadId = await upload("351810", user.token);
  const report = await api("POST", "/api/reports", user.token, {
    type: "found", name: "Tas ransel regression foto", categoryId: meta.categories.find((c) => c.name === "Tas").id,
    colorCode: "navy", colorOther: null, locationId: meta.locations.find((l) => l.name === "FISIP UNAIR").id,
    occurredDate: new Date(Date.now() + 7 * 3600_000).toISOString().slice(0, 10), occurredTime: "10:00",
    description: "Tas ransel untuk uji foto production smoke.", ciriKhusus: randomBytes(8).toString("hex"), condition: "baik", imageUploadId: uploadId,
  });
  await api("POST", `/api/admin/reports/${report.id}/verify`, admin.token);
  const suggestions = await api("POST", "/api/ai/autofill", user.token, { uploadId });
  assert.equal(suggestions.available, true);
  assert.equal(suggestions.suggestions.name, "Tas ransel");
  assert.equal(suggestions.suggestions.colorCode, null);
  const photo = await api("POST", "/api/ai/search-by-photo", user.token, { uploadId, type: "found", limit: 100 });
  assert.equal(photo.available, true);
  assert(photo.results.items.some((r) => r.id === report.id));
  assert(photo.results.items.every((r) => r.searchScore > 0));
  output.checks.push({ name: "positive-photo", description: photo.description, total: photo.results.total, fixturePresent: true, zeroScores: 0 });
  const uncertainId = await upload("163117", user.token);
  const uncertain = await api("POST", "/api/ai/search-by-photo", user.token, { uploadId: uncertainId });
  assert.equal(uncertain.available, false);
  assert.equal(uncertain.reason, "uncertain");
  assert.equal(uncertain.results, null);
  output.checks.push({ name: "uncertain-photo", available: false, reason: uncertain.reason });
  output.ok = true;
} catch (error) {
  output.error = error.message;
  process.exitCode = 1;
} finally {
  for (const child of children) {
    if (child.exitCode === null) child.kill();
  }
  writeFileSync(path.join(root, "tools/ml_eval/out/production_photo_results.json"), JSON.stringify(output, null, 2));
  console.log(JSON.stringify(output, null, 2));
}
