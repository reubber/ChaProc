# Publishing ChaProc on CurseForge

There are two ways. Do **step 1** once, then choose **manual upload** or **automatic upload from GitHub** (recommended).

---

## 1. Create the CurseForge project (once)

1. Sign in at **https://authors.curseforge.com** with your CurseForge account (create one if needed).
2. Go to **Projects → Create a Project**.
3. Fill in:
   - **Game:** World of Warcraft
   - **Project type:** Addons
   - **Name:** ChaProc
   - **Summary:** one line, for example:
     *Aion-style proc that tells your Rogue to drink Thistle Tea when energy is low (WoW: Forever).*
   - **Category:** something like *Combat* and/or *Class: Rogue*.
   - **License:** MIT (same as the repository's `LICENSE`).
   - **Description:** paste the contents of `README.md`.
   - **Logo:** optional, but it helps in search results.
4. Save. CurseForge reviews new projects before they go public, which can take a while.
5. On the project page, in the **About Project** box, note the **Project ID** (a number).

---

## 2A. Manual upload

1. Build the addon `.zip`. It must contain **the `ChaProc/` folder** with the `.toc` inside:
   ```
   ChaProc-v1.3.0.zip
   └── ChaProc/
       ├── ChaProc.toc
       ├── ChaProc.lua
       └── Bindings.xml
   ```
   > For a manual upload, replace `@project-version@` in `ChaProc.toc` with the version (e.g. `1.3.0`) before zipping. The automatic path does this for you.
2. On the project page, click **Upload File**.
3. Pick the `.zip`, select the game version **WoW: Forever 1.60.1** (and 1.60.2 once it is available and tested), type **Release**, and paste the new section of `CHANGELOG.md`.
4. Submit. The file goes through review and then shows up for everyone in the CurseForge app.

---

## 2B. Automatic upload from GitHub (recommended)

The repository already includes `.github/workflows/release.yml`, which uses **BigWigsMods/packager**. When you push a `v*` tag it:
- packages the addon (replacing `@project-version@` with the tag version),
- creates a GitHub **Release** with the `.zip`,
- uploads the file to CurseForge, tagging the Forever versions from `## Interface: 16001, 16002`.

### Setup (once)

1. **Project ID in the `.toc`:** add this line to `ChaProc.toc` (use your number):
   ```
   ## X-Curse-Project-ID: 123456
   ```
2. **CurseForge token:** at https://authors.curseforge.com, go to **Account → API Tokens** and generate a token. It is the *author upload* token, not a "Core/Studios" API key.
3. **GitHub secret:** in the repository, **Settings → Secrets and variables → Actions → New repository secret**:
   - Name: `CF_API_TOKEN`
   - Secret: the token from the previous step
4. **Workflow permissions:** **Settings → Actions → General → Workflow permissions → Read and write permissions → Save**. Without this the Release fails with *"Resource not accessible by integration"*.

### Publish a version

```bash
git add -A
git commit -m "Release v1.3.0"

git tag -a v1.3.0 -m "v1.3.0"
git push origin main
git push origin v1.3.0
```

Follow it in the GitHub **Actions** tab. When it finishes, the `.zip` appears under **Releases** and the new file appears on CurseForge (under review).

### Next versions

1. Change the code.
2. Add a new section at the top of `CHANGELOG.md` (e.g. `## v1.3.1`).
3. Commit, `git tag -a v1.3.1 -m "v1.3.1"`, `git push origin main v1.3.1`.

When Blizzard ships a new Forever patch, update `## Interface:` (check the number in game with `/dump select(4, GetBuildInfo())`) and publish a new version.

---

## Troubleshooting

| Problem | Cause / fix |
|---|---|
| GitHub Release fails with *Resource not accessible by integration* | Enable *Read and write permissions* (step 4). |
| Workflow runs but nothing reaches CurseForge | The `CF_API_TOKEN` secret or the `## X-Curse-Project-ID` line is missing. |
| Packager does not pick up the version | The tag must be annotated: `git tag -a vX.Y.Z -m "vX.Y.Z"`. |
| File shows as *Under Review* | Normal: CurseForge moderation approves it before release. |
| Game shows the addon as out of date | Update `## Interface:` to the current patch number. |
