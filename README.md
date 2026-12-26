# Tally: put it on your iPhone

You need a Mac with Xcode 16 or later, a cable, and an iPhone on iOS 17 or later.

## First install

1. Install **Xcode** from the Mac App Store and open it once. If it offers platforms to download, tick **iOS**.
2. In Xcode, open **Settings > Accounts** (Apple Accounts in newer versions) and add your Apple ID.
3. Unzip this folder somewhere permanent, such as Documents, and open `Tally.xcodeproj`.
4. Click the blue **Tally** icon at the top left, then **Signing & Capabilities**. Under Targets, select **Tally** and set **Team** to your name (Personal Team). Do the same for **TallyWidget**.
5. Connect your iPhone, unlock it and tap **Trust**.
6. On the iPhone, turn on **Settings > Privacy & Security > Developer Mode**. It restarts.
7. In the bar at the top of Xcode, pick the **Tally** scheme and your iPhone, then press the **Run** button (Cmd+R).
8. If the iPhone says the developer isn't trusted, go to **Settings > General > VPN & Device Management**, tap your Apple ID and trust it. Run again.

To add a widget, press and hold the Home Screen, tap **Edit > Add Widget** and search for Tally.

## Every 7 days

With a free Apple ID, the app stops opening after 7 days. Connect the iPhone, open the project and press Run again.
Your streaks stay. **Don't delete the app from the iPhone, because that deletes your data.**

## If signing fails

- "Bundle identifier is not available": click the project (not a target), open **Build Settings**, search for `APP_ID` and change the last part to anything else. Do this before you start using the app, because a new ID starts with empty data.
- Anything else: copy the red error text and send it to Claude.
