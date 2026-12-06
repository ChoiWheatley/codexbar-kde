#!/usr/bin/env python3
"""Patch CodexBar's bundled openrouter.js to aggregate real-time spend across all API keys."""

from __future__ import annotations

import os
import stat
import sys
import tempfile
from pathlib import Path

MARKER = "/* codexbar-kde: all-keys-spend */"

ANCHOR_DECL = "    let activityDetails = null;\n"
REPLACE_DECL = (
    "    let activityDetails = null;\n"
    "    let allKeysDetails = null;\n"
)

ANCHOR_MGMT = (
    "    const primaryManagementKey = isOfficialAPIBase(base) && keyData?.is_management_key === true;\n"
    "    if (!managementKeyConfigured && !primaryManagementKey) {\n"
)

INJECT_MGMT = """    const primaryManagementKey = isOfficialAPIBase(base) && keyData?.is_management_key === true;
    /* codexbar-kde: all-keys-spend */
    if (managementKeyConfigured || primaryManagementKey) {
      try {
        // A management credential must never follow the user-configurable API base to a proxy.
        const keysOptions = { timeoutSeconds: optionalRequestTimeoutSeconds };
        if (managementKeyConfigured) keysOptions.openRouterManagementAuth = true;
        const keysResponse = await ctx.http.get(
          "https://openrouter.ai/api/v1/keys?include_disabled=true",
          keysOptions,
        );
        if (keysResponse.status !== 200) {
          allKeysDetails = {
            title: "All API keys",
            rows: [
              {
                label: "Summary",
                value: "Unavailable right now",
                secondaryValue: `Request returned HTTP ${keysResponse.status}`,
              },
            ],
          };
        } else {
          const keysPayload = JSON.parse(keysResponse.bodyText);
          if (!keysPayload || !Array.isArray(keysPayload.data)) {
            throw new TypeError("keys.data must be an array");
          }
          let totalDaily = 0;
          let totalWeekly = 0;
          let totalMonthly = 0;
          let totalByokDaily = 0;
          let keyCount = 0;
          for (const item of keysPayload.data) {
            if (!item || typeof item !== "object" || Array.isArray(item)) continue;
            keyCount += 1;
            const d = finite(item.usage_daily, "keys.usage_daily", true);
            const w = finite(item.usage_weekly, "keys.usage_weekly", true);
            const m = finite(item.usage_monthly, "keys.usage_monthly", true);
            const bd = finite(item.byok_usage_daily, "keys.byok_usage_daily", true);
            if (d !== null && d >= 0) totalDaily += d;
            if (w !== null && w >= 0) totalWeekly += w;
            if (m !== null && m >= 0) totalMonthly += m;
            if (bd !== null && bd >= 0) totalByokDaily += bd;
          }
          const keyRows = [
            { label: "Today", value: `$${Math.max(0, totalDaily).toFixed(2)}` },
            { label: "This week", value: `$${Math.max(0, totalWeekly).toFixed(2)}` },
            { label: "This month", value: `$${Math.max(0, totalMonthly).toFixed(2)}` },
          ];
          if (totalByokDaily > 0) {
            keyRows.push({ label: "BYOK today", value: `$${Math.max(0, totalByokDaily).toFixed(2)}` });
          }
          allKeysDetails = { title: `All API keys (${keyCount})`, rows: keyRows };
        }
      } catch (error) {
        allKeysDetails = {
          title: "All API keys",
          rows: [
            {
              label: "Summary",
              value: "Unavailable right now",
              secondaryValue: requestDegradationReason(error),
            },
          ],
        };
      }
    }
    if (!managementKeyConfigured && !primaryManagementKey) {
"""

ANCHOR_DETAILS = "    if (keyData) {\n      const rows = [];\n"
REPLACE_DETAILS = (
    "    if (allKeysDetails) details.push(allKeysDetails);\n\n"
    "    if (keyData) {\n      const rows = [];\n"
)


def patch_text(content: str) -> tuple[str, bool]:
    if MARKER in content:
        return content, False

    for name, anchor in (
        ("activityDetails declaration", ANCHOR_DECL),
        ("management key guard", ANCHOR_MGMT),
        ("details push block", ANCHOR_DETAILS),
    ):
        count = content.count(anchor)
        if count != 1:
            raise RuntimeError(
                f"Unexpected anchor count ({count}) for {name} in openrouter.js"
            )

    updated = content.replace(ANCHOR_DECL, REPLACE_DECL, 1)
    updated = updated.replace(ANCHOR_MGMT, INJECT_MGMT, 1)
    updated = updated.replace(ANCHOR_DETAILS, REPLACE_DETAILS, 1)
    return updated, True


def main() -> int:
    default_target = (
        Path.home()
        / ".local/lib/codexbar-cli/CodexBar_CodexBarCore.bundle/openrouter.js"
    )
    target = Path(sys.argv[1]) if len(sys.argv) > 1 else default_target
    if not target.is_file():
        print(f"Target file not found: {target}", file=sys.stderr)
        return 1

    original = target.read_text(encoding="utf-8")
    updated, changed = patch_text(original)
    if not changed:
        print(f"Already patched: {target}")
        return 0

    mode = stat.S_IMODE(target.stat().st_mode)
    fd, tmp_name = tempfile.mkstemp(prefix=".openrouter.js.", dir=str(target.parent))
    tmp_path = Path(tmp_name)
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as handle:
            handle.write(updated)
        os.chmod(tmp_path, mode)
        os.replace(tmp_path, target)
    except Exception:
        tmp_path.unlink(missing_ok=True)
        raise

    print(f"Patched {target}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
