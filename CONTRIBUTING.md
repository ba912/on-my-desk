**English** | [한국어](CONTRIBUTING.ko.md)

# Contributing to On My Desk

Thanks for helping. This page describes how a change gets from an idea into a release. The maintainer and AI coding sessions follow the same steps.

## The short version

1. Every change starts as an **issue**.
2. The issue goes into the **milestone** of the next version.
3. The work happens on a **branch**, never on `main`.
4. The branch becomes a **pull request** that says `Fixes #<issue>`.
5. Checks pass, the maintainer says yes, and the pull request is **squash-merged**.
6. When every issue in the milestone is closed, the version is **released**.

## Step by step

### 1. Open an issue

Use the bug report or feature request form. One problem per issue. For a bug, say what you did, what you expected and what happened instead.

Small fixes to wording or typos still get an issue; it can be one line.

### 2. Put it in a milestone

Milestones are named after the version they will ship in (`v0.1.1`). An issue without a milestone is not scheduled yet.

### 3. Work on a branch

Branch from `main`, and name the branch after the kind of change and the issue number:

| Kind | Branch | Pull request title |
|---|---|---|
| Bug fix | `fix/12-drag-to-top` | `fix: let the desk be dragged up to the menu bar` |
| New feature | `feat/15-aging-paper` | `feat: yellow the sheets of old pull requests` |
| Documentation | `docs/1-contribution-workflow` | `docs: define the contribution workflow` |
| Maintenance | `chore/2-ci` | `chore: run tests on every pull request` |

Write the test first where the change can be tested (everything in `Sources/OnMyDeskCore`). Window and menu behavior cannot be unit tested; check it by hand and say so in the pull request.

### 4. Open a pull request

Fill in the template: the cause, what changed, how you checked it, and what you could not check. Link the issue with `Fixes #<number>` so it closes on merge, and set the same milestone and label as the issue.

One pull request per issue. Keep unrelated changes out.

### 5. Review and merge

- The checks must pass.
- The maintainer decides when to merge. Nobody merges their own pull request without that.
- Pull requests are squash-merged, so each one becomes a single commit on `main` titled like the pull request. The branch is deleted automatically.

### 6. Release

When the milestone has no open issues, the maintainer tags `main` with the version (`v0.1.1`) and pushes the tag. GitHub Actions then builds the app, publishes the release with notes generated from the merged pull requests, and closes the milestone. `main` should always be in a state that could be released.

## Working on the code

```sh
swift test                                   # unit tests
swift run OnMyDesk --demo 45                 # a desk with 45 fake sheets, no GitHub needed
swift run OnMyDesk --demo 45 --snapshot desk.png --bg "#3a5a80"   # render the desk to a PNG
scripts/bundle.sh                            # build build/On My Desk.app
```

Only Apple's command line tools are needed, not Xcode. There are no third-party dependencies; please keep it that way.

## Language

Code, UI text, issues, pull requests and commit messages are in English. `README` and `CONTRIBUTING` also have Korean versions (`*.ko.md`); when you change one, change the other in the same pull request.

## Security

Never put a token in an issue, a pull request or a commit. To report a vulnerability, see [SECURITY.md](SECURITY.md).
