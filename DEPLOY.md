# অনলাইনে সার্ভার ডিপ্লয় গাইড (Render — ফ্রি ২৪/৭)

আপনার পিসি বন্ধ থাকলেও যাতে পৃথিবীর যেকোনো জায়গা থেকে বন্ধুদের সাথে খেলতে ও ভয়েস কল করতে পারেন:

## ধাপ ১: GitHub-এ কোড আপলোড করুন
```bash
cd /Users/dev/.gemini/antigravity/scratch/rummy
git init
git add .
git commit -m "Rummy v2 social card game"
```
GitHub-এ একটি নতুন রিপোজিটরি বানিয়ে এই প্রজেক্টটি পুশ করুন।

## ধাপ ২: Render-এ ডিপ্লয় করুন (ফ্রি)
1. [render.com](https://render.com)-এ গিয়ে GitHub দিয়ে লগইন করুন।
2. **New + → Blueprint** নির্বাচন করে আপনার রিপোজিটরি বেছে নিন।
3. `render.yaml` অটো ডিটেক্ট হবে → **Apply** ক্লিক করুন।
4. ২–৩ মিনিটের মধ্যে একটি স্থায়ী লিংক পাবেন, যেমন:
   `https://rummy-social-server.onrender.com`
5. ব্রাউজারে `https://rummy-social-server.onrender.com/health` খুলে `"ok": true` দেখলেই চালু!

> **টিপস**: ফ্রি Render সার্ভিসে ১৫ মিনিট কোনো ট্রাফিক না থাকলে স্লিপ মোডে যায় (প্রথমবার খুলতে ~৩০ সেকেন্ড লাগে)। প্রোফাইল ও বন্ধুদের ডাটা রিস্টার্টের পরেও স্থায়ী রাখতে **Render Persistent Disk** (`/app/data`) বা **Supabase/Postgres** যুক্ত করতে পারেন।

## ধাপ ৩: APK-তে স্থায়ী লিংক বসান
১. `app/lib/config/app_config.dart`-এ `defaultServerUrl`-এর মান আপনার Render `https://...` লিংক দিন।
২. আবার বিল্ড করুন:
   ```bash
   cd app && flutter build apk --release
   ```
এবার এই APK যেকোনো বন্ধুকে পাঠালেই সরাসরি লগইন, বন্ধু অ্যাড, অনলাইন স্ট্যাটাস, গেম ইনভাইট, চ্যাট ও ভয়েস কল কাজ করবে!

## মোবাইল ডেটায় ভয়েস কল আরও ভালো করতে (ঐচ্ছিক TURN)
ভিন্ন Wi-Fi / মোবাইল ডেটায় WebRTC কলের জন্য একটি ফ্রি TURN সার্ভার (যেমন Metered.ca বা Cloudflare Calls) নিয়ে Render-এর Environment Variables-এ যোগ করুন:
- `TURN_URL`
- `TURN_USERNAME`
- `TURN_CREDENTIAL`
