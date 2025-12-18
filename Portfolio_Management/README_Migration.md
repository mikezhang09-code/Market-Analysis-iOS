Migration notes: embedding Market-Indices-Analysis web site into the Xcode app

Overview
- This Xcode target bundles a static copy of the Market-Indices-Analysis web site inside the app and serves it to a WKWebView using a custom URL scheme handler (app-bundle://).
- The `WebView.swift` file registers an `AppBundleURLSchemeHandler` that serves files from `WebContent/` inside the app bundle and provides an SPA fallback to `index.html`.

Keeping the web content up-to-date
1. Ensure the web repo is cloned at: /Users/admin/Documents/Portfolio/Market-Indices-Analysis

2. From Xcode, or from the terminal, run the sync script which will (a) run a web build if applicable and (b) copy web asset files into the app's `WebContent/` folder:

```bash
cd /Users/admin/Documents/Portfolio/Portfolio_Management/Portfolio_Management
./scripts/sync_build.sh
```

3. Add a Run Script build phase to your app target (recommended) that runs the same script before the app bundle is assembled. In Xcode -> Target -> Build Phases -> + -> New Run Script. Put this command in the script field:

```bash
bash "${SRCROOT}/Portfolio_Management/scripts/sync_build.sh"
```

(This will run on every build; you can guard it to run only for Debug by wrapping it in an if statement using $CONFIGURATION.)

Notes & troubleshooting
- The script copies only common web asset types (HTML/CSS/JS/images/fonts). If your web project needs additional file types, add them to the rsync include list in `scripts/sync_build.sh`.
- If your web app uses a service worker and you need it active, consider switching to a local HTTP server approach (e.g., embed GCDWebServer) instead of the custom scheme. The custom scheme approach unregisters service workers to avoid stale cached content.
- If your web app expects absolute paths (starting with /), ensure assets/references are relative or rebuild the web app with the correct base path.

Native messaging
- The `WebView` registers a `native` script message handler. From JS you can call:

```js
window.webkit.messageHandlers.native.postMessage({ cmd: 'ping' })
```

- The handler responds to `cmd === 'ping'` with a JS callback example. Adapt the handler in `WebView.swift` for additional commands.

To test
1. Run `./scripts/sync_build.sh` (from the project directory).
2. Open the Xcode workspace and run the app in Simulator. The app should display the bundled `index.html` content.
3. Use Safari Web Inspector (Develop menu) to inspect the WKWebView on the Simulator/device for debugging.
