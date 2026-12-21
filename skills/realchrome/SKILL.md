---
name: realchrome
description: Drive a real Google Chrome window instead of an automation-launched browser. Claude attaches over the Chrome DevTools Protocol to a Chrome the user started and logged into themselves, so sites with Cloudflare Turnstile, reCAPTCHA or bot scoring see an ordinary browser. Use for any browser task - opening a site, checking a page, reading wp-admin, taking screenshots, testing a form - and always when a site blocks or challenges a scripted browser. Replaces launching Chromium through dev-browser's own daemon.
argument-hint: "[url]"
allowed-tools: Bash, Read
---

# /realchrome

> Reading a public page for research (Reddit, GitHub, plain web) that a script was blocked from? `public-reader` tries the plain script first and sends you here on a 403 or 429. Read public pages only, a few paced loads, one working tab.

Automation-launched browsers (Playwright Chromium, headless Chrome, a
`dev-browser` daemon browser) carry signals that bot checks look for.
Cloudflare Turnstile answers them with an interactive challenge that keeps
failing even when a human clicks it. A Chrome the user launched themselves
does not carry those signals, so the fix is to let the user own the browser
and the login, and have Claude **attach** to it afterwards.

## The two ways to attach

**A. Dedicated debug profile (default).** A separate, real Chrome instance with
its own profile folder and remote debugging on `127.0.0.1:9222`. The user's
everyday Chrome and its sessions are untouched. Logins made in this profile
persist between runs, so the user logs in once per site.

```bash
scripts/chrome-debug.sh start "https://example.com/login"   # opens the window
scripts/chrome-debug.sh status                              # is it up?
scripts/chrome-debug.sh tabs                                # list open tabs
scripts/chrome-debug.sh stop                                # closes ONLY this instance
```

`REALCHROME_PROFILE` overrides the profile folder (default `~/.realchrome-profile`)
and `REALCHROME_PORT` the port (default `9222`). Several sites can share one
profile; use separate profiles only to keep logins apart.

**B. The user's everyday Chrome.** Chrome (recent versions) has built-in remote
debugging. This reaches the user's real tabs, sessions and every profile, so use
it only when the user asks for it, and treat every existing tab as theirs. If
Chrome asks to approve the connection, the **user** approves it. See
[Attaching to the user's everyday Chrome](#attaching-to-the-users-everyday-chrome-mode-b)
for the exact steps; bare `dev-browser --connect` is not enough.

Chrome refuses `--remote-debugging-port` on its default profile, so mode A always
uses a separate profile folder. Do not try to point mode A at the everyday
profile.

## Driving the attached browser

The client is the `dev-browser` CLI in **connect mode only**. It never launches
a browser here, it just speaks CDP to the one that is open.

```bash
dev-browser --connect http://127.0.0.1:9222 --timeout 120 <<'EOF'
const page = await browser.getPage("claude");          // Claude's own named tab
await page.goto("https://example.com/", {waitUntil: "load", timeout: 60000});
console.log(await page.title());
await saveScreenshot(await page.screenshot(), "example.png");
EOF
```

- `browser.getPage("<name>")` opens or reuses **Claude's own tab**. Use it for
  navigation.
- To read a tab the user already opened, find it with `browser.listPages()`
  (returns `{id, url, title}`) and pass its `id` to `getPage()`. **Read it only. Never navigate, reload or
  close a tab the user opened.**
- Screenshots land in `~/.dev-browser/tmp/`; open them with the Read tool.
- Scripts are killed after 30 s by default: pass `--timeout <seconds>`.
- If `dev-browser` fails with a `SyntaxError` or "Daemon failed to start", an
  old Node is first on PATH. Prefix a Node 18+ bin directory to PATH.

## Attaching to the user's everyday Chrome (mode B)

Use this when the user is already logged in somewhere in their own Chrome (a
work profile, a Google account) and asks Claude to look at it.

1. **Check whether debugging is on.** Chrome writes a `DevToolsActivePort` file
   into its user-data folder while built-in debugging is enabled:

   | OS | File |
   |---|---|
   | macOS | `~/Library/Application Support/Google/Chrome/DevToolsActivePort` |
   | Linux | `~/.config/google-chrome/DevToolsActivePort` |
   | Windows | `%LOCALAPPDATA%\Google\Chrome\User Data\DevToolsActivePort` |

   No file means it is off. `ps` shows the everyday Chrome **without** any
   `--remote-debugging-port` flag; that is expected, the built-in switch does not
   use one.
2. **Ask the user to turn it on** (only they can): in that Chrome, open
   `chrome://inspect/#remote-debugging` and enable remote debugging. The page then
   shows `Server running at: 127.0.0.1:<port>`. The port is random.
3. **Connect with the WebSocket URL from the file, not a bare `--connect`.**
   Line 1 of the file is the port, line 2 the browser path. `http://127.0.0.1:<port>/json/version`
   returns nothing on this server, and bare `--connect` auto-discovers and can
   silently attach to a *different* debug Chrome (for example a mode A instance
   on 9222):

   ```bash
   F="$HOME/Library/Application Support/Google/Chrome/DevToolsActivePort"
   WS="ws://127.0.0.1:$(sed -n 1p "$F")$(sed -n 2p "$F")"
   dev-browser --connect "$WS" --timeout 60 <<'EOF'
   const pages = await browser.listPages();
   console.log(JSON.stringify(pages.map(p => ({id: p.id, url: p.url.slice(0, 100)})), null, 1));
   EOF
   ```

   Confirm from `listPages()` that these are the user's tabs before doing anything.
   The port and path change whenever Chrome restarts or the switch is toggled:
   re-read the file instead of reusing an old URL.
4. **Open Claude's own tab in the right profile.** One Chrome process hosts every
   profile, so `listPages()` shows tabs from all of them, and a plain
   `browser.getPage("name")` may open in a different profile (signed into a
   different account). To land in the same profile as one of the user's tabs,
   open the new tab from that tab's context:

   ```js
   const theirs = await browser.getPage("<id of a tab in the wanted profile>");
   const mine = await theirs.context().newPage();   // same profile, same logins
   await mine.goto("https://example.com/", {waitUntil: "load", timeout: 60000});
   ```

   Navigate only `mine`. Close it when done, unless the user wants it left open
   for them to use.
5. Chrome shows a "Chrome is being controlled by automated test software" bar
   while attached. That is expected; it goes away when debugging is turned off.
6. When the task is done, tell the user they can switch remote debugging off
   again in `chrome://inspect/#remote-debugging`.

## dev-browser traps when watching a page

- **One script at a time.** While a long script runs (for example a
  `waitForTimeout` watcher in the background), other `dev-browser` calls queue
  behind it and hit their own `--timeout`. Finish or stop the watcher first.
- **`request.postData()` can throw** on binary bodies (`QuickJS Buffer only supports
  utf8 and base64 output`), and one throw inside an event handler kills the whole
  script. Wrap every handler body in `try/catch`.
- **`response` listeners are unreliable** for capturing XHR/fetch responses.
  `request` listeners did fire. To learn an app's state, it is more reliable to
  ask its API directly from the page with `page.evaluate(() => fetch(...))`,
  which uses the page's own cookies (add the app's nonce header if it needs one).
  Read-only `GET`s only, unless the user asked for the change.

## Viewport: never resize the tab the user is watching

The user watches the window, so the tab they look at must fill it.

- **Do not call `page.setViewportSize()` on the tab the user is watching.** It
  pins the page to that size and fakes `screen` too, so the user sees a small
  page inside a full-size window. It persists after the script ends.
- For fixed-size screenshots (desktop or mobile widths), use a **separate named
  tab** and close it afterwards:

  ```bash
  dev-browser --connect http://127.0.0.1:9222 --timeout 120 <<'EOF'
  const shots = await browser.getPage("shots");
  await shots.setViewportSize({width: 390, height: 844});
  await shots.goto("https://example.com/", {waitUntil: "load", timeout: 60000});
  await saveScreenshot(await shots.screenshot({fullPage: true}), "mobile.png");
  await browser.closePage("shots");
  EOF
  ```

- If a visible tab is already pinned, `Emulation.clearDeviceMetricsOverride`
  from a new CDP session does **not** clear it: the override belongs to the
  dev-browser session that set it. Open a fresh tab instead and close the
  pinned one:

  ```bash
  curl -s -X PUT "http://127.0.0.1:9222/json/new?https://example.com/"
  ```

  then `browser.closePage("<pinned tab name>")`.
- Check with `[innerWidth, innerHeight]` vs `[outerWidth, outerHeight]`. If the
  inner size is a round preset (e.g. 1440×900) while the window is larger, the
  tab is still pinned.

## Local dev sites with a self-signed certificate

Chrome ignores `--ignore-certificate-errors` here, and `page.goto` fails with
`ERR_CERT_AUTHORITY_INVALID`. Accept the certificate for one tab through CDP,
for local development hosts only (never for a live site):

```js
const s = await page.context().newCDPSession(page);
await s.send('Security.setIgnoreCertificateErrors', {ignore: true});
```

It lasts for that tab only. New tabs the user opens show the warning; they
click Advanced, then Proceed.

## Login and challenge rules

1. **The user logs in, by hand, in the window.** Start the window on the login
   page and wait until the user says they are in.
2. **Do not attach before the login is finished** on a site with Turnstile or
   reCAPTCHA. Attaching during the challenge can itself trip it.
3. **Never solve, click or bypass a CAPTCHA or "verify you are human" check**,
   and never automate one. That is the user's step.
4. If you must fill a login form, read the password from the file the user
   names, inside the command (e.g. `sed -n Np file`). Never print it, never put
   it in a message, never write it anywhere else. First map the file's layout
   with values masked (e.g. replace letters and digits with `x`) to find the
   right lines. To get a value into a `dev-browser` script, JSON-encode it into
   a shell variable and expand it in an unquoted heredoc, so the command text
   only ever shows the variable name:

   ```bash
   PJ=$(sed -n 11p "$F" | python3 -I -c 'import json,sys; print(json.dumps(sys.stdin.read().strip()))')
   dev-browser --connect "$WS" --timeout 120 <<EOF
   await page.fill("#user_pass", ${PJ});
   EOF
   ```

   Check for a CAPTCHA on the form before filling it, and stop if there is one, **unless the user has asked for the pre-fill (rule 6): then fill the fields and stop at the check.**
5. A failed login is a stop signal. Report what the page said and ask, never
   retry in a loop (security plugins lock accounts after repeated failures).
6. **Pre-fill only, when the user asks ("login <site>"):** open the site's own login page
   (take the URL from its "Log in" link; `wp-login.php` is often hidden), pre-fill the
   user's own username and password from their notes file (rule 4 method: by line number
   into a JSON-encoded shell variable, never printed; confirm only the username and the
   password's length), then **stop**. The user does the CAPTCHA / Turnstile / 2FA step and
   clicks Log in. Do not click the human check, do not click Log in, do not retry.

## Live and production sites

- **Read-only unless the user explicitly asks for a change on that site.** No
  saving settings, no "Update" clicks, no form submissions.
- State the number of page loads before a batch, space them a few seconds
  apart, and report the real count afterwards.
- Opening an editor can write a lock (WordPress writes `_edit_lock` when a post
  editor opens). Treat editor screens on live as writes.

## Cleanup

- Close Claude's own named tabs when the task is done (`browser.closePage(name)`).
- `scripts/chrome-debug.sh stop` only when the user is finished with the
  window. It matches the profile folder, so it never closes the everyday
  Chrome.

## Security & Permissions

- The launcher binds DevTools to `127.0.0.1` only. Nothing on the network can
  attach to the browser.
- Anything attached to the debug port can act as the logged-in user in that
  profile. Keep the port local, stop the instance when done, and do not leave
  long-lived admin sessions in a profile you no longer use.
- The skill bundles one shell script, `scripts/chrome-debug.sh`. It starts,
  inspects and stops a Chrome instance; it makes no network calls of its own
  beyond querying the local DevTools endpoint.
- No credentials are stored by the skill. Logins live in the Chrome profile
  folder, exactly as in any Chrome profile.
