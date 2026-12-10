# AGENTS.md

Personal daily sign-in ("签到"/打卡) automation for three Chinese forum sites: yamibo (bbs.yamibo.com), TSDM (tsdm39.com), and tuiliz.com. Built on **Patchright** — a patched Playwright fork that avoids bot detection — running **headful** (visible browser).

## Commands

Everything runs through the Makefile; `package.json` has no scripts. pnpm is the enforced package manager (`devEngines` in package.json).

```sh
make install-browser   # pnpm install + patchright install chromium (first-time setup)
make auth              # yamibo: login and save auth state
make tsdm-auth         # tsdm: login and save auth state
make tuiliz-auth       # tuiliz: login and save auth state
make all               # yamibo sign-in
make tsdm-signin       # tsdm sign-in
make tuiliz-signin     # tuiliz sign-in
make auth-all          # all three auth setups sequentially
make signin-all        # all three sign-ins sequentially
```

All Make targets pass `--headed` — **do not remove this**. Headful mode is deliberate: the sites use bot detection and Patchright's stealth is unreliable in headless. Same for `pnpm exec patchright install chromium` — plain `playwright install` will not install the patched browser.

HTML report: `pnpm exec patchright show-report` (reporter is `html` in playwright.config.ts).

## Credentials

Read from `accounts.json` (gitignored; copy the shape from `accounts.example.json`) by `tests/accounts.ts`:

```json
{
  "yamibo": [{ "label": "main", "username": "alice", "password": "secret" }],
  "tsdm": [],
  "tuiliz": []
}
```

`label` names the account in test titles and auth filenames; it must be unique per site (case-insensitive) and match `^[A-Za-z0-9._-]+$`. `.env`/dotenv are no longer used. All sites **self-skip** when they have no accounts, and each test file registers a skipped placeholder so Playwright does not report "No tests found".

## Architecture

Two file types per site, paired by naming convention:

- `tests/<site>-auth.setup.ts` — interactive login; registers one `setup()` test per account from `accounts.json`, saving cookies/storage to `playwright/.auth/<site>-<label>.json` (gitignored) via `page.context().storageState()`
- `tests/<site>-signin.spec.ts` — registers one `test.describe(<label>)` per account, each with `test.use({ storageState })` pointing at that account's auth file, and performs the daily check-in

Auth and sign-in are separate runs so daily sign-ins never repeat the login flow. Every spec supplies its own per-account storageState; there is no project-level `storageState` in playwright.config.ts and no shared `user.json`.

`tests/accounts.ts` is the only reader of `accounts.json` (absolute paths via `import.meta.dirname`); it validates entries and exposes `accountsFor(site)`. It is not collected as a test file because it matches neither `*.setup.ts` nor the default spec/test pattern.

`signin-result-logger.ts` is a custom reporter registered in playwright.config.ts. It appends one `[RESULT]` line per finished test (timestamp, spec, account/test, PASS/FAIL/SKIP, first error line) to `signin.log` — the same file `run-signin.bat` fills with raw console output. Auth setups are excluded; retries collapse to the final attempt.

playwright.config.ts defines two projects: `setup` (matches `*.setup.ts`) and `chromium`. Make targets always pin a single file, which is what makes this work: a setup file only matches the `setup` project, a spec only matches `chromium`. Running bare `pnpm exec patchright test` would execute everything at once — don't (it also runs auth and sign-in files concurrently). `fullyParallel: false` keeps accounts within a file sequential so they never log in simultaneously from one IP.

## Gotchas

- **Already-signed-in-today is a success path, not a failure.** These specs run daily and must be idempotent: yamibo early-returns when the打卡 link already reads 今日已打卡; tsdm checks `#qiandao` count === 0 then asserts `.datalist` is visible; tuiliz checks `.sign-mini.done`. Preserve this when editing.
- **Missing auth state skips per account.** Each sign-in file calls `test.skip(!account.hasAuth, ...)` in the `test.describe` body — not inside the test — so an account that was never authenticated is skipped with a "run make `<site>`-auth" message while the site's other accounts still run. Keep it there: `storageState` is read while the context fixture is built, which happens before the test body, so an in-body skip would surface as a failed test instead. Auth files are named by label, so reordering or renaming accounts in `accounts.json` invalidates that account's saved state.
- **Discuz login verification**: Discuz (tsdm, tuiliz) only issues its auth cookie after a successful login. Both setups `expect.poll` the cookie jar for a name ending in `auth`. Reuse this pattern for any new Discuz site.
- **Long timeouts are deliberate.** Most `page.goto` calls use `timeout: 600000` (10 min) because the sites are slow/unstable. Don't "tighten" them — and don't lower `timeout` in `playwright.config.ts` below them either: that value is the per-test budget (11 min), and if it drops under a navigation timeout the test-level timer fires first and the per-action timeouts become dead code.
- `signin.spec.ts` (yamibo) contains a hardcoded 10-second `setTimeout` sleep after clicking 打卡 — leave it; the site needs it before the confirmation UI appears.
- tsdm's sign form is driven via `evaluate()` to check the mood radio and `waitForResponse` on the `operation=qiandao` POST — DOM assertions alone race with the form's JS.
- Setup projects write auth files under `playwright/.auth/`; the directory may not exist until first run.

## Environment notes

- ESM project (`"type": "module"`); uses `import.meta.dirname` (Node 20.11+).
- There is no tsconfig.json. The LSP reports errors like "Cannot find module 'patchright/test'" and implicit-any on `page` when `node_modules` is absent — run `make install-browser` first; the tests run fine regardless since Patchright transpiles TS itself.
- No CI is configured; `retries`/`workers`/`forbidOnly` react to a `CI` env var but nothing sets it.

## Adding a new site

Follow the established pair: copy a `<site>-auth.setup.ts` + `<site>-signin.spec.ts`, add `<site>-auth` and `<site>-signin` Make targets (plus entries in `auth-all`/`signin-all`), add the site key to the `Site` type and an empty array (or accounts) in `accounts.json`/`accounts.example.json`, and use `accountsFor(site)` with the cookie-poll login check + idempotent "already signed" handling. If it's a Discuz site, the tsdm files are the template; if it matches yamibo's zqlj_sign plugin, tuiliz is the template.
