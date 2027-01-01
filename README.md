<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/logo-dark.png">
    <img src="assets/logo-light.png" width="128" alt="Atrium's icon: a white envelope on violet, with a sun above its flap">
  </picture>
</p>

<h1 align="center">Atrium</h1>

<p align="center">
  Fast, native mail and calendar for your Mac.<br>
  Your inbox keeps up with your keyboard.
</p>

<p align="center">
  <a href="#get-started">Get started</a> ·
  <a href="#connect-your-account">Connect your account</a> ·
  <a href="#keys">Keys</a> ·
  <a href="#your-data">Your data</a>
</p>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/inbox-dark.png">
  <img src="docs/images/inbox-light.png" alt="Atrium's inbox, with one line for each conversation and mailboxes on the left">
</picture>

<p align="center"><sub>The invented inbox of the demo.</sub></p>

Atrium is a real desktop app and not a website in a window. It is written in
[Blood](https://github.com/anomalyco/blood), and works with Gmail and Outlook. In an inbox of 10,000
conversations, the next mail is on the screen in about **9 milliseconds**.

> [!NOTE]
> Atrium is a few days old and changes every day. It has only run on a Mac so far, with a real Gmail
> account. Outlook is built, but has only been tried against a pretend server.

## What it does

- **Speed:** hold J and fly through your mail, even when it is full of heavy HTML
- **Mail as it was designed:** the web engine of your Mac draws it, and its scripts never run
- **Encryption:** your mail is unreadable on the disk, with a key that the Secure Enclave locks
- **Offline:** recent mail is there before you open it, and what you send waits for the connection
- **Calendar:** day, week, month and agenda, with guests, invitations and repeating events
- **Instant mail:** Gmail can tell Atrium the moment a mail arrives, if you turn that on
- **Search:** mail and commands in one place, with ⌘ K
- **Light and dark:** like your Mac, or as you choose, and mail turns dark as well

Not there yet: several accounts at once, snooze, editing labels, signatures and an installer.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/calendar-dark.png">
  <img src="docs/images/calendar-light.png" alt="A week in Atrium's calendar, with a small month and the calendars on the left">
</picture>

## Get started

You need a Mac with macOS 15 or later, and Xcode.

1. [Install Blood](https://github.com/anomalyco/blood#get-started), version 0.0.23.
2. Get Atrium and make the app:

   ```sh
   git clone https://github.com/JoAz111/atrium.git
   cd atrium
   blood pkg fetch
   blood run bundle.main
   open out/Atrium.app
   ```

3. [Connect your account](#connect-your-account).

**Only want to look?** This needs no account, and stores nothing:

```sh
blood run --release app.main -- --demo
```

## Connect your account

You make your own free registration with Google or Microsoft, and paste its ID into Atrium. The ID
is not a secret, and Atrium never asks for one.

<details>
<summary><strong>Gmail</strong></summary>

1. Make a project in [Google Cloud](https://console.cloud.google.com/auth/overview). While it is in
   testing, add yourself as a test user. Google then asks you to sign in again every seven days.
2. Turn on the [Gmail API](https://console.cloud.google.com/apis/library/gmail.googleapis.com) and
   the [Calendar API](https://console.cloud.google.com/apis/library/calendar-json.googleapis.com).
3. Make an OAuth client of the type **iOS**, with the bundle ID `app.atrium.mac`.
4. Paste the client ID into Atrium. It ends in `.apps.googleusercontent.com`.

Atrium asks for new mail every 30 seconds. To get it at once, turn on **Instant mail** in the
settings. Google only offers that together with full access to your mail, so it asks you once more.

</details>

<details>
<summary><strong>Outlook</strong></summary>

1. Register an app in [Microsoft Entra](https://entra.microsoft.com), for the types of account that
   include yours.
2. Add the platform iOS/macOS with the bundle ID `app.atrium.mac`. The redirect URI has to be
   `msauth.app.atrium.mac://auth`.
3. Add the delegated Graph permissions `User.Read`, `Mail.ReadWrite`, `Mail.Send` and
   `Calendars.ReadWrite`.
4. Paste the application ID into Atrium.

</details>

## Keys

| Key | What it does |
| --- | --- |
| J and K | Next or previous conversation |
| Return | Open it. Once it is open, reply to all |
| Escape | Back to the list |
| E | Archive |
| # | Move to the trash |
| S and U | Star, or mark as unread |
| C, R and F | Write, reply or forward |
| ⌘ Return | Send |
| ⌘ Z | Take back what you just sent |
| ⌘ K | Search mail and commands |
| G, then I, S, D, T or A | Inbox, starred, drafts, sent or all mail |
| ⌘ 1 and ⌘ 2 | Mail or calendar |
| ⌘ , | Settings, with a list of all keys |
| D, W, M, A and T | In the calendar: day, week, month, agenda or today |
| The red button | Hide Atrium. New mail still comes in |

Swipe a mail left to archive it, or right to mark it as read or unread. Right-click anything for a
menu of what you can do with it.

## Your data

Atrium has no server and collects nothing. It talks to your mail service, and asks Google for the
icons of companies, which tells Google their domain and nothing of the mail. You can turn that off in
the settings. Your sign-in stays in the Mac's keychain.

- **Pictures in a mail** load when you open it, and never before. The sender can then tell that you
  did, as in most mail apps. In the settings, you can have them wait until you ask for them.
- **Instant mail** is off until you turn it on. Google's permission for it also allows deleting mail
  for good. Atrium only uses it to hear that something changed, and never to read or change mail.
- **Encryption** helps when somebody copies your disk, but not against a harmful program that runs as
  you. An attachment you open stays readable until you quit Atrium. Nobody has audited it yet.
- **A lost key** cannot be brought back. Atrium then fetches your mail again, and drafts that were
  only on your Mac are gone.

## Work on it

```sh
git config core.hooksPath .githooks
blood run check.main
```

The second command runs every check and test. Scenarios play the real window from end to end, against
mail that is all invented.

<sub>The time above is typical for an Apple M1, in an optimized build, from opening a mail to its
picture on the screen. Measure yours with
<code>blood run scenarios.main --release -- --speed</code>.</sub>

## License

[MIT](LICENSE), with artwork from [other places](NOTICE.md). Atrium grew out of
[SwiftMail](https://github.com/JoAz111/SwiftMail). It is not made or endorsed by Google or Microsoft.
