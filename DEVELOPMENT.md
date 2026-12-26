# Development and deployment

## Local development

Use npm and Node.js 22.18 or newer. The production Docker build uses Node 24. Run `npm ci` in the repository root and start Vite+ with `npm run dev`. The development server binds to [127.0.0.1:5173](http://127.0.0.1:5173/). Each origin has independent browser data. Test installation and offline use on the production build with `npm run build` followed by `npm run preview`.

## Connect a Google Cloud project

The site operator configures Bookshelf once. Each reader then authorizes their own Google account from the browser.

1. Enable the Google Drive API in the Google Cloud project for this deployment. Configure Google Auth Platform branding, audience and test users. Request only `openid`, `email` and `https://www.googleapis.com/auth/drive.appdata`. The account identifier separates workspaces and the email labels the active one.
2. Create an OAuth client of type **Web application**. Add the exact authorized JavaScript origin for the host, such as `https://bookshelf.example.com`, without a path. For development, register the actual local origins used by Vite or Compose in a test project. A client secret and a server callback are unnecessary for this flow.
3. Set the **public client ID** (ending in `.apps.googleusercontent.com`) in the appropriate environment. Restart Vite or rebuild static assets for a build-time change. For Compose, recreate the app container with `docker compose up -d`. The startup script writes `/runtime-config.js` in tmpfs.
4. On two devices, connect the same test account using the same Google project. Create a test book with a cover, wait for **Synced**, and open the second installation. Change the status offline, reconnect and verify the result on the first device. Test an export and a restore with disposable data.
5. Before opening the service to other users, review the [Google OAuth production checklist](https://developers.google.com/identity/protocols/oauth2/production-readiness/policy-compliance). Configure the operator’s public homepage, support details, privacy disclosures, verified domain, audience and any verification Google requests. Keep test and production data separate.

| Deployment                 | Setting                                       | When applied          |
| -------------------------- | --------------------------------------------- | --------------------- |
| Local Vite or static build | `VITE_GOOGLE_DRIVE_CLIENT_ID` in `.env.local` | Vite startup or build |
| Docker Compose             | `GOOGLE_DRIVE_CLIENT_ID` in `.env`            | Container startup     |

Bookshelf uses the [Google Identity Services browser token model](https://developers.google.com/identity/oauth2/web/guides/use-token-model). A short-lived access token can survive a reload in the same tab via session storage. The app stores no refresh token. Expired authorization requires a user gesture. The local account workspace remains available offline. Disconnect clears this tab’s credentials and switches to guest mode. It leaves local and Drive data intact.

The app reads and writes its [private Drive data](https://developers.google.com/workspace/drive/api/guides/appdata) directly. Do not change the production OAuth project without a migration plan. Local JSON exports provide a portable copy. The previous manual Drive experiment used a different scope and file format.

## Git hooks and checks

`npm ci` installs the repository’s executable hooks through `prepare` on a developer checkout. Use `npm run hooks:install` to reinstall. The installer preserves an unrelated custom hooks path. The Vite+ 1.6.0 formatter and lint rules are shared by the CLI and the recommended VS Code extension.

- **Pre-commit** formats staged files and updates the index. It keeps unstaged edits out of the commit and stops on overlapping edits. The formatter also handles Markdown, shell, Dockerfile, nginx, YAML and SVG.
- **Pre-push** verifies the committed files and runs `npm run check`. A push containing only a valid version-only release uses the source CI approval. The hook never rewrites existing commits.
- `npm run format` formats the worktree. `npm run format:check` reports differences. `npm run check` also validates versions, TypeScript, Vite+ checks and the application tests.
- `NOX_SKIP_HOOKS=1` skips local hooks for one process. GitHub independently checks source changes.

Run the additional checks below before changing the release process or offline behaviour.

```sh
node --test scripts/*.test.mjs
npm run build
npm run test:browser
npm run test:docker
npm run release -- --dry-run 0.1.1
```

Browser tests use installed Chrome, disposable profiles and simulated Drive, Google Identity, ISBN and cover responses. Set `BOOKSHELF_SCREENSHOTS=1` to save screenshots under the ignored `AUDIT/react/`. Docker tests require Docker Compose v2 and use a temporary project and loopback port. The dry run checks local inputs and prints the plan without contacting GitHub. Replace the example version with a higher stable `X.Y.Z`.

## Release a version

1. Commit and push the source to `main`. The [CI workflow](.github/workflows/ci.yml) runs the full source checks on regular pushes and pull requests. The first release requires a source push with these workflows installed.
2. After the exact source commit passes push CI on `main`, run `npm run release` from a clean, up-to-date `main`. Enter a higher version, or supply it directly with `npm run release -- 0.1.1`. The real command checks the remote, changes only the root version fields in `package.json` and `package-lock.json`, creates a release commit and an annotated `vX.Y.Z` tag, and pushes both atomically.
3. The [release workflow](.github/workflows/release.yml) validates the tag, version-only diff and successful source jobs for the parent SHA. It waits for pending CI and stops if approval is missing. Rerun a failed source CI and then the failed release workflow if appropriate. Avoid creating a second release commit for the same tag.
4. [Docker App](.github/workflows/docker-app.yml) builds `linux/amd64` and `linux/arm64`, publishing `ghcr.io/mapherez/bookshelf-app` tagged `X.Y.Z`, `sha-<full-release-commit>` and `latest`. After the image succeeds, the release workflow creates the GitHub Release. Manual Docker dispatch defaults to build-only.

Actions needs read access to source CI, package write access for GHCR and contents write access for the GitHub Release. The workflows use `GITHUB_TOKEN`. Ensure repository policies allow the release commit and tag. Check the package visibility after first publication. A private package needs registry authentication on the host. The Google client ID is configured on the host, outside the image.

## Docker and static hosting

Build locally without a registry image from the repository root.

```sh
docker compose -f compose.yaml -f compose.local.yaml up --build -d
docker compose -f compose.yaml -f compose.local.yaml down
```

The production host only needs `compose.yaml` and its own `.env`. Start from `.env.example` on a new installation. Set `APP_PORT` (default `8080`), `APP_IMAGE_TAG` (`latest` or a pinned version without the leading `v`) and optionally `GOOGLE_DRIVE_CLIENT_ID`. Run the following to install or update a published build.

```sh
docker compose pull
docker compose up -d
docker compose ps
```

The unprivileged nginx container serves static assets from a read-only filesystem. No volume stores user libraries. Use HTTPS at the root of a stable hostname. A plain HTTP LAN IP is unsuitable for mobile installation. For static hosting, deploy `dist/` at the site root with the correct MIME types. Revalidate `index.html`, `sw.js`, the manifest and runtime configuration on every update. Close old app windows and reopen online to activate a waiting offline worker.

The vector source is [public/mark.svg](public/mark.svg). After changing the design, run `node scripts/icons.mjs` with Chrome installed to regenerate the standard 192 and 512 px icons, the 512 px maskable icon and the 180 px Apple touch icon. Commit the generated PNGs.
