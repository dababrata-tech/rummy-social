# রামি (Rummy) — মাল্টি-গেম অ্যান্ড্রয়েড কার্ড অ্যাপ (চ্যাট + ভয়েস কল)

একটি সম্পূর্ণ মাল্টিপ্লেয়ার অ্যান্ড্রয়েড কার্ড গেম প্রজেক্ট, যেখানে রয়েছে:
- **৩টি কার্ড গেম** (এবং ৪র্থ কাস্টম গেম সহজে যোগ করার মডুলার ইঞ্জিন):
  1. **১৩ কার্ড ইন্ডিয়ান রামি (Indian Rummy)** — ২–৪ জন, ২ ডেক + জোকার, Pure/Impure Sequence, Set, Valid Declare, Drop
  2. **জিন রামি (Gin Rummy)** — ২ জন, ১০ কার্ড, Optimal Deadwood, Knock, Gin ও Undercut
  3. **হাজারী (Hazari)** — ৪ জন, ৩-৩-৩-৪ গ্রুপ, Troy / Color Run / Run / Color / Pair / Indi, ৩৬০-পয়েন্ট ডেক, ১০০০ পয়েন্ট রেস
- **রিয়েল-টাইম যোগাযোগ**:
  - `WebRTC` গ্রুপ ভয়েস কল (মিউট/আনমিউট, স্পিকার, কে কথা বলছে তার গ্রিন ইন্ডিকেটর)
  - টেক্সট চ্যাট, বাংলা/ইংরেজি কুইক চ্যাট ও অ্যানিমেটেড ইমোজি বার্স্ট
- **রুম ও ম্যাচমেকিং**: প্রাইভেট রুম (৬-অক্ষরের কোড) + কুইক ম্যাচ
- **বাংলা ও ইংরেজি** UI টগল

## প্রজেক্ট স্ট্রাকচার
```text
rummy/
├── server/   # Node.js + Express + Socket.IO + WebRTC সিগন্যালিং + গেম ইঞ্জিন
└── app/      # Flutter Android অ্যাপ (UI, চ্যাট, WebRTC ভয়েস কল)
```

## ১. প্রয়োজনীয় টুল ইনস্টল (macOS Homebrew)
```bash
brew install node
brew install --cask flutter
flutter doctor
```

## ২. ব্যাকএন্ড সার্ভার চালানো ও টেস্ট করা
```bash
cd server
npm install
npm test      # গেম রুলস ও রুম টেস্ট
npm start     # http://0.0.0.0:3000 এ চালু হবে
```
হেলথ চেক: `http://localhost:3000/health`

## ৩. অ্যান্ড্রয়েড অ্যাপ (Flutter) চালানো
```bash
cd app
flutter create . --platforms=android   # Android Gradle/wrapper ফাইলগুলো তৈরি করতে
flutter pub get
flutter run
```
> **সার্ভার ঠিকানা (Server URL)**:
> - Android Emulator থেকে: `http://10.0.2.2:3000` (ডিফল্ট সেট করা আছে)
> - আসল Android ফোন (একই Wi-Fi) থেকে: অ্যাপের লবিতে সার্ভার আইকনে (DNS icon) ট্যাপ করে আপনার কম্পিউটারের IP দিন, যেমন `http://192.168.0.105:3000`
> - অনলাইন/ইন্টারনেট থেকে খেলতে সার্ভারটি Render / Railway / VPS-এ হোস্ট করে সেই `https://` লিংক দিন। (মোবাইল ডেটা/ভিন্ন নেটওয়ার্কে ভয়েস কলের জন্য একটি TURN সার্ভার `ICE_SERVERS`-এ যোগ করা ভালো।)

## ৪. ৪র্থ কাস্টম গেম কীভাবে যোগ করবেন
1. `server/src/games/` ফোল্ডারে নতুন ফাইল তৈরি করুন (`createInitialState`, `handleAction`, `getClientView` এক্সপোর্ট করে)।
2. `server/src/games/index.js` এবং `server/src/config.js`-এ রেজিস্টার করুন।
3. `app/lib/l10n/app_strings.dart` ও `app/lib/screens/lobby_screen.dart`-এ গেমের নাম ও কার্ড যোগ করুন।
