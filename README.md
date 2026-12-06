**English** | [한국어](README.ko.md)

<img src="docs/assets/icon.png" alt="Icon" width="128"/>

# On My Desk
### Your PR? Yeah, it's on my desk.

AI-assisted coding has made writing code much faster. Pull requests arrive faster too, and the ones waiting for review pile up.

The trouble is that this work is invisible. Paper stacks up on a real desk where you can see it; pull requests hide behind a browser tab.

On My Desk brings that work back into view. It puts a desk on your Mac desktop and drops one sheet of paper on it for every open pull request.

<img src="docs/assets/desk.png" alt="A desk covered in sheets of paper" width="640"/>

### Installation

Requires macOS 14 or later. Pick either way.

**Download the app** (Apple Silicon Macs)

1. Download `OnMyDesk.zip` from the [latest release](https://github.com/ba912/on-my-desk/releases/latest) and open it to unzip.
2. Drag `On My Desk.app` into your Applications folder and double-click it.
3. The first time, macOS says it cannot verify the app, because it is not signed with a paid Apple developer certificate. Click Done, open System Settings → Privacy & Security, scroll down and click **Open Anyway**. You only do this once.

**Or install with one command** (any Mac, no warning)

```sh
curl -fsSL https://raw.githubusercontent.com/ba912/on-my-desk/main/scripts/install.sh | sh
```

This builds the app on your Mac and puts it in Applications. It takes about a minute and needs Apple's command line tools (`xcode-select --install`), not Xcode. Run it again to update.

### Usage

The first time you open it, the Settings window appears. Add a filter and the desk fills up.

**Filters.** A filter is a name, a color and a [GitHub search query](https://docs.github.com/search-github/searching-on-github/searching-issues-and-pull-requests). Every pull request the query finds becomes one sheet in that color. Three are ready to pick from the `Add filter` menu in Settings:

| Filter | Query |
|---|---|
| Open PRs in a repo | `is:pr is:open repo:OWNER/REPO` |
| Review requested from me | `is:pr is:open review-requested:@me` |
| My open PRs | `is:pr is:open author:@me` |

Anything GitHub search understands works: labels, organizations, `draft:false`, and so on. If a pull request matches several filters it appears once, in the color of the filter highest in the list.

**The desk.** Drag it anywhere. Right-click it for a menu that lists your filters with their counts; choosing one opens exactly that list on GitHub. The pile refreshes every five minutes.

<img src="docs/assets/menu.png" alt="The desk with its menu open" width="548"/>

**The count.** The number of sheets is also shown next to the menu bar icon and, if you turn the Dock icon on, as a red badge.

<img src="docs/assets/menubar.png" alt="The menu bar icon showing 13" width="225"/>

**Settings.** Size, desk width (a narrower desk piles up sooner), opacity, always on top, menu bar icon, Dock icon, launch at login. If you hide both icons, open On My Desk again from Applications to get the Settings window back.

**GitHub token.** Public repositories work without one. For private repositories, or for filters that say `@me`, paste a personal access token under Settings → General. Read-only access to pull requests is enough. After you press Save, Settings shows "Connected as @you" if GitHub accepts it. The token is stored in your macOS Keychain and nowhere else.

### FAQ

##### Why is it called On My Desk?

"It's on my desk" is what you say when someone asks about the review you haven't done. Now it's true.

##### macOS says the app can't be opened.

The downloaded app isn't signed with an Apple developer certificate. Open System Settings → Privacy & Security, scroll down and click "Open Anyway". Installing with the one-line command avoids this.

##### It keeps asking for my Keychain password.

Each time the app is updated or rebuilt, macOS sees a new app and asks again before handing over the saved token. Choose "Always Allow".

##### My organization's private repositories don't show up.

Your organization may need to approve the token: fine-grained tokens can require owner approval, and classic tokens need "Configure SSO → Authorize" when the organization uses single sign-on. The menu shows GitHub's reason when a filter fails.

If a filter shows 0 with no error, the token probably cannot see those repositories. GitHub silently leaves out whatever a token is not allowed to read. For a fine-grained token, check that the organization is its resource owner and that the repositories are selected.

##### How many sheets can it show?

Up to 100 per filter. The menu still shows the real count.

### Support

Questions, ideas and bug reports are welcome in this repository's issues. To change the code, see [CONTRIBUTING.md](CONTRIBUTING.md).

### Development

```sh
swift test                                   # unit tests
swift run OnMyDesk --demo 45                 # a desk with 45 fake sheets, no GitHub needed
swift run OnMyDesk --demo 45 --snapshot desk.png --bg "#3a5a80"   # render to a PNG
```

MIT licensed.
