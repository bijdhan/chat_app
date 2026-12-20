# Hangout for mobile and web

The Flutter clients share a theme and room API. On a wide screen the game sits next to the chat. Phones stack them. Live rooms support text, tic-tac-toe, Word Chain, group votes and spectators. Practice chats use browser or device storage only.

## Internal beta

Rooms are the home screen. Chats opens the live chat-only view and temporary room shortcuts. A copied invite link includes the selected activity. Everyone can change their own view. Use Chats > Practice chats for device-only examples.

For Android on Windows install Android Studio, Java 17 or its bundled JDK, Android SDK Platform 36, Platform-Tools, Build-Tools and Command-line Tools. With Node 24+ and the ignored two-field Supabase client config below, run Build-Android-Beta.cmd. Review the SDK licenses at the prompt. This creates an internal APK under build/app/outputs/flutter-apk using the debug signing key. Do not publish this APK or add it to Git.

For a browser package build the unconfigured local web client with --output=../work/test-release-local/web, then the configured client in build/web. Run node tool/package-test.mjs --beta. Use Start-Hangout.cmd for local testing. The Supabase launchers connect to the live project.

## Play Word Chain

Choose Word Chain on the home screen or switch via the activity menu in a room. Each player chooses their own activity. Take turns building a chain of ten different words. Try ant, tree, egg. Every word must begin with the previous word's last letter. English letters only, 2–24 per turn. Players judge spelling. There is no dictionary lookup. Tap New chain after ten turns. The local server resets the game after everyone leaves. Supabase preserves a chain between visits.

## Run the web app

Use Node 24 or newer. On this laptop double-click start-hangout.cmd. It opens http://127.0.0.1:8080 and serves the Flutter web client. Without cloud configuration, live rooms use the local SQLite service. Keep that terminal open and press Ctrl+C to stop. For an existing build run node server/start.mjs --no-open to skip opening a browser.

After source changes rebuild with the following commands. The local SDK and dependencies are already available on this laptop.

```powershell
.\flutter-local.cmd build web --no-pub --no-web-resources-cdn --no-wasm-dry-run
node --test server/rooms.test.mjs server/web.test.mjs
node server/start.mjs
```

For a fresh checkout run flutter pub get and flutter build web --no-web-resources-cdn before starting Node. Use flutter run -d chrome for development. Both clients accept the same build configuration.

## Supabase

For cloud mode create an ignored hangout.local.json containing SUPABASE_URL and SUPABASE_PUBLISHABLE_KEY from your own Supabase dashboard. Pass --dart-define-from-file=hangout.local.json to flutter run or flutter build web and rebuild after changes. Only use a publishable key. Client builds expose the configured value. Keep passwords, service keys, local databases and generated builds out of source control.

The Hangout project stores rooms, current guests, votes, boards and messages in the private hangout schema. The app calls public.hangout_play through the Supabase Data API with a publishable key. Guest display names are unverified. Anyone with a code can join and read the latest 60 messages. History persists beyond that display window. The client polls once a second. Guest sessions expire after a minute without updates. Add authentication, abuse controls and a retention policy before a public rollout.

Use node server/cloud-check.mjs on a networked machine for a no-write HTTP check. The database setup is in supabase/migrations. Apply the SQL migrations in filename order on a fresh project. The existing Hangout project already has both migrations. The test in supabase/tests runs inside a rollback-only transaction.

Create a live room and share the code with another device running Hangout. If using localhost, invite links only open on machines serving the app at that same address. Use a different browser profile and a different display name for local two-player testing. The controller icon switches activities.

For optional local-only testing run node server/rooms.mjs and flutter run -d chrome --dart-define=ROOM_SERVER=http://127.0.0.1:8787. The SQLite server has its own data. No local chat history was uploaded.

## Try practice chats

Open Practice chats from the header (speech bubble on phones). Choose a local name. Search for football to find Rahul. Open the conversation, send a message, return and clear search. Create a chat with a new name. Switch to Hangouts and join a sample group or create one. Leaving keeps the local history. Return home to rename your profile or switch theme. Reopen on the same device and origin to check persistence.

## Practice storage limits

One local profile per installation or browser origin. Editing the name renames that same profile. Practice data is stored in browser local storage or an app support JSON file. Do not enter sensitive information. Clearing app or site data removes local history. Browser development ports can change between launches. For consistent web storage use flutter run -d chrome --dart-define=ROOM_SERVER=http://127.0.0.1:8787 with the same browser profile.

For a networked version, add an identity provider, server-enforced membership and message access, synchronization and durable storage before inviting real users.
