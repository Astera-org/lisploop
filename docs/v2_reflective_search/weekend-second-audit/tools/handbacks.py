#!/usr/bin/env python3
"""Pull the sub-agents' final reports (hand-back messages) and the briefs they
were given out of this session's transcript, so they can be kept beside the
audit.  Read-only on the transcript; writes into the directory given as argv[2].
"""
import json
import re
import sys
from pathlib import Path

transcript, out = Path(sys.argv[1]), Path(sys.argv[2])
out.mkdir(parents=True, exist_ok=True)


def texts(node):
    """Every string found anywhere inside a JSON value."""
    if isinstance(node, str):
        yield node
    elif isinstance(node, dict):
        for v in node.values():
            yield from texts(v)
    elif isinstance(node, list):
        for v in node:
            yield from texts(v)


briefs, reports = {}, {}
with transcript.open() as f:
    for n, line in enumerate(f):
        try:
            rec = json.loads(line)
        except json.JSONDecodeError:
            continue
        msg = rec.get("message") or {}
        content = msg.get("content")
        # Agent tool calls: keep description and prompt, keyed by tool_use id.
        if isinstance(content, list):
            for part in content:
                if isinstance(part, dict) and part.get("type") == "tool_use" and part.get("name") == "Agent":
                    inp = part.get("input", {})
                    briefs[part.get("id")] = (n, inp.get("description", ""), inp.get("prompt", ""))
        for t in texts(content):
            if "[Subagent hand-back]" in t and "The report follows:" in t:
                m = re.search(r'<agent-message from="([^"]+)">', t)
                body = t.split("The report follows:", 1)[1]
                body = body.split("</agent-message>", 1)[0]
                # The harness indents each report line by two spaces.
                body = "\n".join(l[2:] if l.startswith("  ") else l for l in body.splitlines()).strip()
                key = m.group(1) if m else f"line{n}"
                if len(body) > len(reports.get(key, (0, ""))[1]):
                    reports[key] = (n, body)

print("briefs:", len(briefs))
for k, (n, d, p) in sorted(briefs.items(), key=lambda kv: kv[1][0]):
    print(f"  line {n:6d}  {k}  {d!r}  prompt {len(p)} chars")
print("reports:", len(reports))
for k, (n, b) in sorted(reports.items(), key=lambda kv: kv[1][0]):
    first = b.splitlines()[0][:90] if b else ""
    print(f"  line {n:6d}  {k}  {len(b)} chars  | {first}")
    (out / f"report-{k}.md").write_text(b + "\n")
for k, (n, d, p) in briefs.items():
    (out / f"brief-{n:06d}.md").write_text(f"# {d}\n\n{p}\n")
