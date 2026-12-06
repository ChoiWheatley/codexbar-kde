import test from "node:test";
import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import vm from "node:vm";

const REPO_ROOT = path.resolve(path.dirname(new URL(import.meta.url).pathname), "..");
const PATCH_SCRIPT = path.join(REPO_ROOT, "scripts", "patch-openrouter-keys.py");

const MINIMAL_OPENROUTER_JS = `defineProvider({
  id: "openrouter",
  name: "OpenRouter",
  async fetchUsage(ctx) {
    function finite(value, field, optional) {
      if (optional && (value === null || value === undefined)) return null;
      if (typeof value !== "number" || !Number.isFinite(value)) throw new TypeError(field);
      return value;
    }
    const base = "https://openrouter.ai/api/v1";
    let keyData = { is_management_key: true, limit: null, usage: 0 };
    let keyDegradation = null;
    let costUsage = null;
    let activityDegradation = null;
    let activityDetails = null;
    let creditsData = { totalCredits: 100, totalUsage: 40, balance: 60 };
    let creditsDegradation = null;
    const managementKeyConfigured = false;
    const optionalRequestTimeoutSeconds = 4;
    function requestDegradationReason(error) { return String(error); }
    function isOfficialAPIBase(value) { return value === "https://openrouter.ai/api/v1"; }
    const primaryManagementKey = isOfficialAPIBase(base) && keyData?.is_management_key === true;
    if (!managementKeyConfigured && !primaryManagementKey) {
      activityDegradation = "Management API key not configured";
    } else {
      activityDetails = { title: "Activity", rows: [{ label: "Tokens", value: "100" }] };
    }
    const details = [{ title: "Credits", rows: [{ label: "Remaining", value: "$60.00" }] }];
    if (keyData) {
      const rows = [];
      rows.push({ label: "Today", value: "$0.00" });
      details.push({ title: "API key", rows });
    }
    if (activityDetails) details.push(activityDetails);
    return { details };
  },
});
`;

test("patch-openrouter-keys.py patches idempotently and sums /api/v1/keys spend", async () => {
    const tmpDir = fs.mkdtempSync(path.join(os.tmpdir(), "cb-or-patch-"));
    try {
        const target = path.join(tmpDir, "openrouter.js");
        const realPath = path.join(
            os.homedir(),
            ".local/lib/codexbar-cli/CodexBar_CodexBarCore.bundle/openrouter.js",
        );
        if (fs.existsSync(realPath)) {
            const realText = fs.readFileSync(realPath, "utf8");
            if (!realText.includes("codexbar-kde: all-keys-spend")) {
                fs.writeFileSync(target, realText, "utf8");
                execFileSync("python3", [PATCH_SCRIPT, target], { encoding: "utf8" });
                const firstPatched = fs.readFileSync(target, "utf8");
                assert.match(firstPatched, /codexbar-kde: all-keys-spend/);
                execFileSync("python3", [PATCH_SCRIPT, target], { encoding: "utf8" });
                assert.equal(fs.readFileSync(target, "utf8"), firstPatched);
                execFileSync(process.execPath, ["--check", target]);
            } else {
                execFileSync(process.execPath, ["--check", realPath]);
            }
        }

        // Evaluate patched synthetic fixture to test /api/v1/keys aggregation end-to-end.
        const synth = path.join(tmpDir, "synth.js");
        fs.writeFileSync(synth, MINIMAL_OPENROUTER_JS, "utf8");
        execFileSync("python3", [PATCH_SCRIPT, synth], { encoding: "utf8" });
        execFileSync("python3", [PATCH_SCRIPT, synth], { encoding: "utf8" });
        const synthCode = fs.readFileSync(synth, "utf8");
        execFileSync(process.execPath, ["--check", synth]);

        let captured = null;
        vm.runInNewContext(synthCode, {
            defineProvider(def) {
                captured = def;
            },
        });
        assert.ok(captured && typeof captured.fetchUsage === "function");

        const result = await captured.fetchUsage({
            settings: {
                get: () => "",
                getSecret: () => "",
            },
            http: {
                async get(url) {
                    assert.equal(url, "https://openrouter.ai/api/v1/keys?include_disabled=true");
                    return {
                        status: 200,
                        bodyText: JSON.stringify({
                            data: [
                                { name: "k1", usage_daily: 1.25, usage_weekly: 4.5, usage_monthly: 12.1, byok_usage_daily: 0 },
                                { name: "k2", usage_daily: 2.5, usage_weekly: 7.25, usage_monthly: 20.4, byok_usage_daily: 0.5 },
                            ],
                        }),
                    };
                },
            },
            fail: {
                apiFailure: (m) => new Error(m),
                parseFailure: (m) => new Error(m),
            },
        });

        const allKeys = result.details.find((s) => s.title === "All API keys (2)");
        assert.ok(allKeys);
        assert.deepStrictEqual(JSON.parse(JSON.stringify(allKeys.rows)), [
            { label: "Today", value: "$3.75" },
            { label: "This week", value: "$11.75" },
            { label: "This month", value: "$32.50" },
            { label: "BYOK today", value: "$0.50" },
        ]);
    } finally {
        fs.rmSync(tmpDir, { recursive: true, force: true });
    }
});
