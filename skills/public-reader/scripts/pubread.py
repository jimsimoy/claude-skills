#!/usr/bin/env python3
"""pubread: read PUBLIC pages for research. Python standard library only; no logins, no cookies, no keys.

  pubread.py reddit search "<query>" [--sub NAME] [--sort top|new|relevance] [--time week|month|year|all] [--limit 10]
  pubread.py reddit top NAME [--time day|week|month|year|all] [--limit 10]
  pubread.py reddit thread <reddit-url> [--limit 20]
  pubread.py github search "<query>" [--limit 10]      (uses the gh CLI that is already logged in; read-only)
  pubread.py github readme OWNER/REPO
  pubread.py web <url> [--max-chars 6000]

Output is plain text for an agent to read. Requests are paced (2 s gap) and capped; a 403/429 stops the run
(no retry loop) and says to use a real browser for that page instead.
"""
import argparse, html, json, re, subprocess, sys, time, urllib.error, urllib.parse, urllib.request

UA = "public-reader/1.0 (research script; public pages only)"
GAP = 2.0
_last = [0.0]


def get(url, accept="*/*"):
    wait = GAP - (time.time() - _last[0])
    if wait > 0:
        time.sleep(wait)
    req = urllib.request.Request(url, headers={"User-Agent": UA, "Accept": accept})
    try:
        with urllib.request.urlopen(req, timeout=25) as r:
            _last[0] = time.time()
            return r.read(2_000_000).decode(r.headers.get_content_charset() or "utf-8", "replace")
    except urllib.error.HTTPError as e:
        sys.exit(f"STOP: HTTP {e.code} for {url}. Not retrying; open this page in a real browser (skill realchrome) if you need it.")
    except Exception as e:
        sys.exit(f"STOP: {type(e).__name__}: {e}")


def reddit_json(path, params):
    q = urllib.parse.urlencode({**params, "raw_json": 1})
    return json.loads(get(f"https://www.reddit.com{path}.json?{q}", "application/json"))


def post_line(d):
    return (f"- [{d.get('score',0)} pts, {d.get('num_comments',0)} comments] r/{d.get('subreddit')}: {d.get('title')}\n"
            f"  https://www.reddit.com{d.get('permalink')}")


def cmd_reddit(a):
    if a.action == "search":
        path = f"/r/{a.sub}/search" if a.sub else "/search"
        data = reddit_json(path, {"q": a.arg, "sort": a.sort, "t": a.time, "limit": a.limit, "restrict_sr": "1" if a.sub else "0"})
        for c in data["data"]["children"]:
            print(post_line(c["data"]))
    elif a.action == "top":
        data = reddit_json(f"/r/{a.arg}/top", {"t": a.time, "limit": a.limit})
        for c in data["data"]["children"]:
            print(post_line(c["data"]))
    elif a.action == "thread":
        m = re.search(r"reddit\.com(/r/[^?#]+)", a.arg)
        if not m:
            sys.exit("give a full reddit thread URL")
        data = reddit_json(m.group(1).rstrip("/"), {"limit": a.limit, "sort": "top"})
        p = data[0]["data"]["children"][0]["data"]
        print(post_line(p)); print((p.get("selftext") or "")[:3000])
        for c in data[1]["data"]["children"][: a.limit]:
            d = c["data"]
            if c["kind"] == "t1":
                print(f"\n[{d.get('score',0)}] u/{d.get('author')}: {(d.get('body') or '')[:800]}")


def gh(*args):
    r = subprocess.run(["gh", *args], capture_output=True, text=True, timeout=60)
    if r.returncode:
        sys.exit("STOP: gh failed: " + r.stderr.strip()[:300])
    return r.stdout


def cmd_github(a):
    if a.action == "search":
        out = gh("search", "repos", a.arg, "--limit", str(a.limit), "--json", "fullName,description,stargazersCount,updatedAt,license")
        for r in json.loads(out):
            lic = (r.get("license") or {}).get("key", "no licence")
            print(f"- {r['fullName']} ({r['stargazersCount']} stars, {lic}, updated {r['updatedAt'][:10]})\n  {r.get('description') or ''}")
    elif a.action == "readme":
        print(gh("api", f"repos/{a.arg}/readme", "-H", "Accept: application/vnd.github.raw")[:12000])


def cmd_web(a):
    raw = get(a.arg, "text/html,*/*")
    raw = re.sub(r"(?is)<(script|style|noscript|svg)\b.*?</\1>", " ", raw)
    text = html.unescape(re.sub(r"<[^>]+>", " ", re.sub(r"(?i)</(p|div|li|h[1-6]|tr|br)>", "\n", raw)))
    text = re.sub(r"[ \t]+", " ", text)
    text = re.sub(r"\n\s*\n+", "\n\n", text).strip()
    print(text[: a.max_chars])


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = p.add_subparsers(dest="cmd", required=True)
    r = sub.add_parser("reddit"); r.add_argument("action", choices=["search", "top", "thread"]); r.add_argument("arg")
    r.add_argument("--sub"); r.add_argument("--sort", default="relevance"); r.add_argument("--time", default="month"); r.add_argument("--limit", type=int, default=10)
    g = sub.add_parser("github"); g.add_argument("action", choices=["search", "readme"]); g.add_argument("arg"); g.add_argument("--limit", type=int, default=10)
    w = sub.add_parser("web"); w.add_argument("arg"); w.add_argument("--max-chars", type=int, default=6000)
    a = p.parse_args()
    a.limit = min(getattr(a, "limit", 10), 25)
    {"reddit": cmd_reddit, "github": cmd_github, "web": cmd_web}[a.cmd](a)


if __name__ == "__main__":
    main()
