# Quietfeed

A personal iPhone app that opens a few sites with everything but the useful parts
taken out.

| Site | What you get | What's blocked |
|---|---|---|
| Instagram | Posts from people you follow, messages, reels friends send you, profiles, posting | Reels feed, Explore and its search, stories, suggested posts |
| Marketplace | Facebook Marketplace and chats with buyers and sellers | The rest of Facebook |
| LinkedIn Games | The puzzle games | The rest of LinkedIn |
| YouTube | Search, subscriptions, videos | Home feed, Shorts, related videos |
| Reddit | Subreddits, posts, comments | Home, r/popular, r/all, ads |

Every site also has a scroll limit: 12 screens, then a 30-minute break. You can
change both in Settings.

**NSFW block:** always on. It removes anything Reddit marks NSFW, and blocks pages,
searches, posts and outside links with adult words in them. It's strict, so some
harmless things get hidden too. It can't judge a picture or video that has no
telling words or label, and it doesn't check comments or messages. For more
cover, also turn on:

- **iPhone:** Screen Time > Content & Privacy Restrictions > Limit Adult Websites
  (iOS 27 may word this differently). This also covers Safari.
- **Instagram:** the "less" setting for sensitive content
- **YouTube:** Restricted Mode

The word list is under "NSFW BLOCK" in `Sources/sites.js`.

**This is stage 1.** Other sites, "Add site" and the pause screen for other apps
come in later stages.

Quietfeed never reads, records or sends your logins. You sign in on each site's
own page, and iOS keeps you signed in, as Safari does.

## 1. Get the app file

GitHub builds the app each time code is pushed. You don't need a Mac.

To push a change you made on your PC, run these in the project folder:

```
git add -A
git commit -m "Describe the change"
git push
```

To download the app:

1. Sign in to GitHub and open this repository.
2. Click **Actions**, then the newest run with a green check mark.
3. Under **Artifacts**, click **Quietfeed**. A zip file downloads.
4. Unzip it. Inside is `Quietfeed.ipa`.

To build without changing anything, click **Actions > Build > Run workflow**.

## 2. Install it on your iPhone

A sideloader signs the app with your Apple ID and installs it.

| | Sideloadly | SideStore | AltStore Classic |
|---|---|---|---|
| Runs on | Your PC | Your iPhone, after setup from a PC | Your iPhone and PC |
| Says it supports iOS 27 | "Should support" iOS 27+ | Not stated | Not stated; an iOS 27 install bug is still open |
| Also needs | iTunes and iCloud from Apple's website | iTunes and the LocalDevVPN app | iTunes |
| Takes one of your 3 app slots | No, it stays on the PC | Yes | Not stated |
| Weekly refresh | By the PC, over Wi-Fi or USB | On the iPhone | Not checked |

**Use Sideloadly** for iOS 27.2.1 with a Windows 11 PC. It's the only one of the
three that mentions iOS 27. When checked on 25 December 2026, the US App Store
link for LocalDevVPN, which SideStore needs, wasn't working.
Sources: [Sideloadly](https://sideloadly.io/faq.html),
[SideStore](https://docs.sidestore.io/docs/installation/prerequisites),
[AltStore](https://faq.altstore.io/altstore-classic/how-to-install-altstore-windows),
[AltStore's iOS 27 bug](https://github.com/altstoreio/AltStore/issues/1751).

### Steps

1. Connect the iPhone to the PC with a cable. Unlock it and tap **Trust**.
2. Open Sideloadly and drag `Quietfeed.ipa` onto it.
3. Choose your iPhone, enter your Apple ID and click **Start**.
4. On the iPhone, turn on **Settings > Privacy & Security > Developer Mode**. The
   phone restarts. The switch may only appear after the first install attempt.
5. Open **Settings > General > VPN & Device Management**, tap your Apple ID and
   tap **Trust**.
6. Open Quietfeed.

### Limits of a free Apple ID

- **The app stops opening after 7 days** unless it's refreshed. Turn on automatic
  refresh in Sideloadly, keep the PC on, and keep the iPhone on the same Wi-Fi or
  plugged in. If it does expire, install it again over the old copy. Don't delete
  the old copy first, or you lose your sign-ins and settings.
- **3 sideloaded apps** can be on the iPhone at once.
- Always use the same Apple ID, so updates replace the old copy.

## 3. Send the real apps to Quietfeed

Make one automation for each app. iOS may word these slightly differently.

1. Open **Shortcuts > Automation** and tap **+**.
2. Choose **App**, pick **Instagram**, and select **Is Opened**.
3. Select **Run Immediately**, then tap **Next**.
4. Create a new blank automation and add the **Open URLs** action.
5. Enter the link and save.

| When this opens | Open this |
|---|---|
| Instagram | `quietfeed://open/instagram` |
| Facebook | `quietfeed://open/facebook` |
| LinkedIn | `quietfeed://open/linkedin` |
| YouTube | `quietfeed://open/youtube` |
| Reddit | `quietfeed://open/reddit` |

You'll see the real app for a moment before Quietfeed opens.

## 4. Pause screen for other apps

This comes in stage 4. It will have one limit that iOS sets: it can't push you out
of an app mid-scroll when a pass ends.

Stage 1 includes a test for it. In Shortcuts, make a new shortcut, add the
**Quietfeed Test** action and run it. It should return **Yes**.

## 5. When you need the real app

To post from the real app, open **Shortcuts > Automation**, tap the automation and
turn it off. Turn it back on when you're done.

## 6. When a site changes and something shows up again

Site rules are in `Sources/sites.js`, with one labeled block per site. The scroll
and video limits are in `Sources/universal.js` and keep working even if
`sites.js` breaks.

1. On a PC, open the site in Chrome. Press **F12**, then **Ctrl+Shift+M** for
   phone view.
2. Right-click the part you want gone and choose **Inspect**. Look for a steady
   name, such as `shreddit-feed` or `href="/reels/"`. Skip random-looking names
   like `x1lliihq`, because they change often.
3. In `sites.js`, find the site and add the name:
   - `homeCSS` hides it on the home feed only
   - `always` hides it on every page
   - `only` lists the pages a site may open; everything else is blocked
   - `route` blocks or changes an address
4. On GitHub you can edit the file with the pencil button. Commit it, wait for the
   green check mark, then download and install the new `.ipa`.

If only the home feed is wrong and you need the site now, set it to **Show** in
Quietfeed's Settings.
