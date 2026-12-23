<div align="center">

<a href="../../releases/latest"><img src="docs/logo.svg" width="200" alt="Touch Bar Cat logo: a chonky orange pixel cat with a heart"></a>

<h1>🐈 Touch Bar Cat</h1>

<h3><em>A chonky pixel cat that grooms, naps and purrs on your Mac.</em></h3>

<a href="../../releases/latest"><img src="https://img.shields.io/badge/release-v1.7-1F6F8B" alt="Release v1.7"></a> <a href="#install"><img src="https://img.shields.io/badge/macOS-12%2B-444444?logo=apple&logoColor=white" alt="macOS 12 or later"></a> <a href="#how-its-built"><img src="https://img.shields.io/badge/Swift-AppKit-F05138?logo=swift&logoColor=white" alt="Swift and AppKit"></a> <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-3DA639" alt="MIT license"></a>

<strong><a href="#install">Install</a></strong> · <a href="#connect-whoop-optional">WHOOP</a> · <a href="#on-the-web">Web</a> · <a href="#how-its-built">How it's built</a>

<a href="https://teejay772.github.io" title="Pet me on the website 🐾"><img src="docs/cat-strip.svg" width="100%" alt="The cat walks by, sits, grooms itself, naps and walks on"></a>

</div>

Touch Bar Cat is a small Mac app with one job: keeping you company. The cat lives on your MacBook Pro's Touch Bar, or walks along the top of your Dock on Macs without one. It hops, naps, chases your finger and purrs out loud when you hold it. Whenever it has nothing else to do, it grooms itself.

It can also show your **WHOOP** day: a step ring toward your daily goal, steps, recovery, sleep and strain.

## Choose your cat

| What you have | Where the cat lives | What it does there |
|---|---|---|
| A MacBook Pro with a Touch Bar | [On the Touch Bar](#on-the-touch-bar) | Stays there in every app, purrs when you hold it and chases your finger |
| Any other Mac | [Above the Dock](#on-macs-without-a-touch-bar) | Walks along the Dock on every desktop and purrs when you click it |
| A WHOOP band | [Next to the cat](#connect-whoop-optional) | Fills a step ring and shows recovery, sleep and strain |
| A website or GitHub profile | [On your page](#on-the-web) | Walks, grooms and naps; on a website, visitors can pet it |

![The cat's animation frames: walking, sitting, blinking, purring, grooming, sleeping, and a heart](docs/sprites.png)

## On the Touch Bar

![Touch Bar strip: step ring, 5,214 steps, 44% recovery, 7h 36m sleep, 5.3 strain, and the cat](docs/touchbar.png)

When you reach your step goal, the ring turns green with a ✓ and the cat celebrates with a hop and a heart:

![Touch Bar strip with the step goal reached](docs/touchbar-goal.png)

- **Tap the cat** and it purrs (it vibrates, says "prr" and sends up hearts). **Tap anywhere else** and it chases your finger.
- The cat stays on the Touch Bar whichever app you're in. Press ✕ to hide it, and 🐈 in the Control Strip to bring it back.

## On Macs without a Touch Bar

The cat walks along the top edge of the Dock, a little bigger, on every desktop. Click it to make it purr. Clicks anywhere else go to whatever is underneath. The WHOOP numbers go in the menu bar:

![Menu bar summary in light and dark mode, and the cat over a light and a dark wallpaper](docs/desktop.png)

## Install

1. Download `TouchBarCat.zip` from [Releases](../../releases), unzip it and drag **TouchBarCat** into **Applications**.
2. Open it. The app isn't signed by Apple, so macOS blocks it the first time: open **System Settings → Privacy & Security**, scroll down and click **Open Anyway**.
3. Click **🐈** in the menu bar for everything else: WHOOP, step goal, purr sound, Open at Login and Quit.

Needs macOS 12 or later. Open at Login needs macOS 13 or later.

### Build it yourself

You only need Apple's Command Line Tools (`xcode-select --install`), not Xcode:

```bash
./build.sh
open build/TouchBarCat.app
```

## Connect WHOOP (optional)

Each person uses their own free WHOOP developer app, so your data only ever travels between your Mac and WHOOP.

1. Go to [developer.whoop.com](https://developer.whoop.com), sign in with your WHOOP account and create a **Team**, then an **App**.
2. Fill in the app:
   - **Scopes:** `read:recovery`, `read:cycles`, `read:sleep`
   - **Redirect URL:** `http://localhost:8787/callback` (exactly this)
   - **Privacy policy URL:** WHOOP requires one. Any page you own will do, since only you use the app.
3. In Touch Bar Cat, click **🐈 → Connect WHOOP…**, paste the app's **Client ID** and **Client Secret**, and approve access in the browser page that opens.

The numbers refresh every 5 minutes. Set your goal with **🐈 → Step Goal…** (7,500 by default).

**Privacy:** the Client ID, Client Secret and login token are kept in your Mac's Keychain. The app talks only to WHOOP's API, and while you log in, it listens for WHOOP's reply on `localhost:8787`, reachable only from your own Mac. **Disconnect WHOOP** also revokes the app's access on WHOOP's side.

## Good to know

- **The Touch Bar part uses private macOS features.** macOS has no public way to keep something on the Touch Bar across all apps, so this app uses the same hidden methods as other Touch Bar utilities. A future macOS update could break that part. The app keeps running, and the cat can still walk above the Dock.
- **Something not working?** Start the app from Terminal to see what it's doing:
  ```bash
  /Applications/TouchBarCat.app/Contents/MacOS/TouchBarCat
  ```
- Not affiliated with or endorsed by WHOOP.

## How it's built

A small AppKit menu bar app in Swift, with no Xcode project and no dependencies.

| File | What it does |
|---|---|
| `Sources/Cat.swift` | The cat's personality: what it does next, hops, hearts, purring, chasing |
| `Sources/Sprites.swift` | The pixel art, drawn as letter grids |
| `Sources/CatView.swift` | Draws the cat, the step ring and the WHOOP numbers; handles touches and clicks |
| `Sources/TouchBarController.swift` | Puts the cat on the Touch Bar for every app (private APIs) |
| `Sources/DockCat.swift` | The see-through window above the Dock |
| `Sources/MenuBarSummary.swift` | The WHOOP numbers in the menu bar |
| `Sources/PurrSound.swift` | A purr made from filtered noise, generated as it plays |
| `Sources/Whoop.swift`, `WhoopLogin.swift`, `Keychain.swift` | WHOOP login (OAuth), data and Keychain storage |
| `icon/make_icon.swift` | Turns `docs/logo.svg` into the app icon, `icon/AppIcon.icns` |
| `Sources/AppDelegate.swift` | Menus, settings window, animation clock |

Self-tests, which draw pictures instead of opening the app:

```bash
build/TouchBarCat.app/Contents/MacOS/TouchBarCat --snapshot cats.png
build/TouchBarCat.app/Contents/MacOS/TouchBarCat --whoop-selftest bar.png
build/TouchBarCat.app/Contents/MacOS/TouchBarCat --desktop-selftest desktop.png
```

## On the web

The same cat can live on a website or a GitHub profile. `./web/build.sh` builds both from the app's pixel art:

- **`web/out/touchbar-cat.svg`:** an animated strip for a GitHub profile README. GitHub allows no scripts there, so it's a 28-second CSS loop: the cat waddles in, sits, grooms, naps and waddles off. Add it with `<img src="touchbar-cat.svg" width="100%">`.
- **`web/out/cat.js`:** an interactive cat for a website, with the same behavior as the app. Click and hold it to make it purr. Add it with `<script src="cat.js" defer></script>`. It walks wherever you put `<div class="tbcat"></div>`, or at the bottom of the page if there isn't one.

Both sit still for visitors who prefer reduced motion. To change how they look or behave, edit `web/make_svg.py` and `web/cat.template.js`.

## Licence

MIT. See [LICENSE](LICENSE).
