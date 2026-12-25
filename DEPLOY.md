# অনলাইনে সার্ভার, স্থায়ী ডাটাবেস (Supabase/Postgres) ও TURN সেটআপ গাইড

আপনার সার্ভার ইতিমধ্যেই Render-এ লাইভ:
`https://rummy-social-server.onrender.com/health`

---

## ১. স্থায়ী ডাটাবেস যুক্ত করুন (Supabase — ফ্রি, ডাটা কখনো হারাবে না!)
ফ্রি Render-এ সার্ভার রিস্টার্ট হলে `store.json` মুছে যায়। **Supabase (PostgreSQL)** যুক্ত করলে ইউজার, বন্ধু, ফ্রেন্ড রিকোয়েস্ট, DM ও স্কোর চিরস্থায়ীভাবে সেভ থাকবে:

1. [supabase.com](https://supabase.com)-এ গিয়ে GitHub দিয়ে লগইন করুন → **New Project** বানান।
2. প্রজেক্ট তৈরি হলে উপরে **Connect** → **Session pooler** (IPv4 compatible) → কানেকশন স্ট্রিং কপি করুন (যেমন `postgresql://postgres.xxxx:PASSWORD@aws-0-ap-southeast-1.pooler.supabase.com:5432/postgres`)।
3. **Render Dashboard** → `rummy-social-server` → **Environment** → নতুন Variable যোগ করুন:
   - **Key**: `DATABASE_URL`
   - **Value**: কপি করা Supabase কানেকশন স্ট্রিং
4. **Save Changes** দিন — সার্ভার অটো রিস্টার্ট হয়ে টেবিলগুলো নিজেই তৈরি করে নেবে (`server/src/schema.sql`)!
5. যাচাই করুন: `https://rummy-social-server.onrender.com/health` খুললে `"storage": "postgres"` দেখতে পাবেন!

> বিকল্প: যেকোনো PostgreSQL (`Neon`, `Railway Postgres`, `Render Postgres`) এর `DATABASE_URL` একইভাবে কাজ করবে।

---

## ২. মোবাইল ডেটায় ভয়েস কল (TURN সার্ভার — ফ্রি অপশন)
একই Wi-Fi ছাড়া ভিন্ন মোবাইল ডেটায় `WebRTC` ভয়েস কল যেন সবসময় কানেক্ট হয়:

1. [metered.ca](https://www.metered.ca/tools/openrelay/) (বা Cloudflare Calls)-এ ফ্রি অ্যাকাউন্ট বানিয়ে TURN credentials নিন।
2. **Render Dashboard** → `rummy-social-server` → **Environment**-এ যোগ করুন:
   - `TURN_URLS` (কমা দিয়ে একাধিক দিতে পারেন, যেমন `turn:a.relay.metered.ca:80,turns:a.relay.metered.ca:443`)
   - `TURN_USERNAME`
   - `TURN_CREDENTIAL`
   *(অথবা সরাসরি পুরো JSON অ্যারে `ICE_SERVERS_JSON` হিসেবে দিতে পারেন।)*
3. **Save Changes** দিলে `/health`-এ `"turnEnabled": true` দেখাবে এবং অ্যাপের ভয়েস কল স্বয়ংক্রিয়ভাবে TURN ব্যবহার করবে!

---

## ৩. নতুন Android APK তৈরি (সার্ভার URL বদলালে)
১. `app/lib/config/app_config.dart`-এ `defaultServerUrl` আপডেট করুন।
২. বিল্ড করুন:
   ```bash
   cd app && flutter build apk --debug
   ```
