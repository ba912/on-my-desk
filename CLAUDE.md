# Working in this repository

[CONTRIBUTING.md](CONTRIBUTING.md) is binding for AI sessions too. Read it before doing anything. On top of it:

## Before you change anything

- Explain the steps you are going to take, and wait for the maintainer to say go. This applies to every task, including small fixes.
- Never commit to `main` and never push to it. Issue → milestone → branch → pull request, as CONTRIBUTING describes.
- Do not merge a pull request, tag a release or change repository settings until the maintainer tells you to.

## Talking to the maintainer

- Write to the maintainer in Korean. The maintainer does not read English.
- Everything public is English: code, UI text, issues, pull requests, commit messages. When you write one of those, give the maintainer a Korean summary of what it says before or as you publish it.
- `README` and `CONTRIBUTING` have Korean versions (`*.ko.md`). Keep both languages in sync in the same pull request.

## Commits

- Use the author identity already in this repository's history (`git log -1 --format='%an <%ae>'`). If `git config user.email` shows anything else, stop and ask; never commit with a work address.
- Never put tokens, private repository names or the maintainer's real name in code, docs, issues, pull requests or commit messages.

## Checking your work

- `swift test` must pass. Logic in `Sources/OnMyDeskCore` gets a test first.
- You usually cannot see the screen. For window, menu and Settings behavior, build the app (`scripts/bundle.sh`), open it for the maintainer and ask them to check; say plainly what you could not verify yourself.
- The desk can be drawn without a screen: `swift run OnMyDesk --demo 45 --snapshot out.png --bg "#3a5a80"`, then look at the PNG.
- Every rebuild changes the app's ad-hoc signature, so macOS asks the maintainer for Keychain access again. Batch changes and rebuild once.
