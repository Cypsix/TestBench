# Test Bench: fake calls and messages for testing WristLink

Test Bench is a small iPhone app. It makes **fake incoming calls** and **fake chat messages** so you can test the WristLink watch app without asking someone to call or text you.

- **Fake calls** use CallKit, the same system call screen that WhatsApp and Messenger calls use. The iPhone rings, the call appears on the lock screen, and the watch should be told about it. Nobody is really calling: there is no sound and no network, and nothing leaves the phone.
- **Fake messages** are normal iPhone notifications laid out like a chat message: the sender is the title, the text is the body, and messages are grouped per chat. iOS doesn't let any app put fake messages into the real Messages app, so these appear as coming from "Test Bench".
- **Log tab:** everything that happens is written here, including what the watch does. For example, "ANSWERED", "DECLINED", "DISMISSED" and replies all appear in the log, so you can see whether the watch buttons really reach the phone. The share button copies the whole log.

---

## 1. Build it (no Mac needed)

GitHub builds the app for you on its own Mac computers.

1. Make a free account on github.com. Then create a **new repository** (the **+** button, then **New repository**). Make it **Public**, because public repositories get free Mac build time. A private repository also works but has fewer free minutes.
2. In the new repository, click **uploading an existing file**. Drag in **everything** from this folder, including the `.github` folder. Then click **Commit changes**.
3. Open the **Actions** tab. If GitHub asks, click to enable workflows. Pick **Build IPA**, then **Run workflow**.
4. Wait about 3–6 minutes until it shows a green tick. Open the run and scroll down to **Artifacts**, then download **TestBench-ipa**. It's a zip file. Unzip it to get `TestBench.ipa`.

If the run shows a red ✗, open it, copy the red error lines and send them to me.

## 2. Put it on your iPhone (from Windows)

1. Install **iTunes from apple.com** (not the Microsoft Store version) and **Sideloadly** (sideloadly.io).
2. Plug the iPhone into the PC with a cable and tap **Trust** on the phone.
3. Open Sideloadly. Drag `TestBench.ipa` in, type your Apple ID, and press **Start**. It may ask for your password and a code.
4. On the iPhone:
   - **Settings › Privacy & Security › Developer Mode**: turn it on. The phone restarts.
   - **Settings › General › VPN & Device Management**: tap your Apple ID, then tap **Trust**.
5. Open Test Bench and allow notifications.

⚠️ With a free Apple ID, the app stops opening after **7 days**. Run Sideloadly again with the same .ipa to make it work for another 7 days.

## 3. Test WristLink

Make sure the watch is connected and WristLink is running. Then try each test below and tick it off.

**Calls tab**
- [ ] Start a call, lock the phone, and wait. Does the watch buzz and show the name and number?
- [ ] Press **Answer** on the watch. Does the log say "ANSWERED"?
- [ ] Press **Decline** on the watch. Does the log say "DECLINED"?
- [ ] Use "Caller gives up" or the ring timeout. Does the watch stop ringing by itself, and do you get a missed-call notice?
- [ ] Answer the call, then wait for "Caller hangs up after…". Does the watch leave the in-call screen?
- [ ] Quick tests: unknown number, very long name, Polish letters, emoji, video call.
- [ ] Focus / Do Not Disturb turned on. The log will say that iOS blocked the call.

**Messages tab**
- [ ] A single message, with and without sound.
- [ ] 5 messages in a row. Do they all arrive? Are they in the right order? Does each one buzz?
- [ ] A long message (scrolling), Polish letters (font), emoji, a group chat (subtitle), and a code message.
- [ ] Clear a message on the watch. Does the log say "DISMISSED"?

## Good to know

- **Lock the phone for real tests.** iOS forwards most alerts to watches only when the phone is locked or not in use.
- If WristLink only shows messages from certain apps, such as Messages or WhatsApp, add Test Bench to its allowed list. Sideloadly may change the app's ID a little, so check which app ID WristLink reports when the notification arrives.
- **Keep awake** plays silence in the background. Without it, iOS pauses the app about 25 seconds after you lock the phone, so a call delayed longer than that might never ring. Messages don't need it, because iOS delivers them by itself.
- The fake call never really connects. When you answer, you get a silent call screen until you hang up or the "caller" hangs up.
