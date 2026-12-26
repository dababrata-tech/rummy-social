import 'package:flutter/material.dart';
import '../l10n/app_strings.dart';
import '../theme/app_theme.dart';

class RulesSheet extends StatelessWidget {
  final AppStrings strings;
  final String initialGameId;

  const RulesSheet({
    super.key,
    required this.strings,
    this.initialGameId = 'indian_rummy',
  });

  static void show(BuildContext context, AppStrings strings, {String gameId = 'indian_rummy'}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.cardSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => RulesSheet(strings: strings, initialGameId: gameId),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bn = strings.isBn;
    final initialIndex = initialGameId == 'gin_rummy'
        ? 1
        : initialGameId == 'hazari'
            ? 2
            : initialGameId == 'twenty_nine'
                ? 3
                : 0;

    return DefaultTabController(
      length: 4,
      initialIndex: initialIndex,
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.78,
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(color: Colors.black26, borderRadius: BorderRadius.circular(2)),
            ),
            const SizedBox(height: 10),
            Text(
              bn ? 'খেলার নিয়ম ও পয়েন্টের হিসাব' : 'Rules & Scoring Guide',
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: AppTheme.crimson),
            ),
            TabBar(
              isScrollable: true,
              labelColor: AppTheme.crimson,
              unselectedLabelColor: AppTheme.inkMuted,
              indicatorColor: AppTheme.crimson,
              tabs: [
                Tab(text: bn ? 'ইন্ডিয়ান রামি' : 'Indian Rummy'),
                Tab(text: bn ? 'জিন রামি' : 'Gin Rummy'),
                Tab(text: bn ? 'হাজারী' : 'Hazari'),
                Tab(text: bn ? 'টুয়েন্টি নাইন' : 'Twenty-Nine'),
              ],
            ),
            Expanded(
              child: TabBarView(
                children: [
                  _buildIndianRummy(bn),
                  _buildGinRummy(bn),
                  _buildHazari(bn),
                  _buildTwentyNine(bn),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildIndianRummy(bool bn) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: bn
          ? [
              _section('লক্ষ্য ও কার্ড', '২–৪ জন, ১৩টি কার্ড করে (২ ডেক + প্রিন্টেড ও ওয়াইল্ড জোকার)। জোকার কার্ড = ০ পয়েন্ট এবং যেকোনো কার্ডের বদলি হতে পারে। খোলা Wild Joker নিজেই Printed Joker হলে সব A (Ace) জোকার ও ০ পয়েন্ট হয়!'),
              _section('জিততে (Declare) কী লাগবে?', '১) কমপক্ষে ২টি সিকোয়েন্স, যার মধ্যে অন্তত ১টি Pure Sequence (জোকার ছাড়া একই চিহ্নের পরপর ৩+ কার্ড; যেমন ♥4 ♥5 ♥6 বা ♠Q ♠K ♠A; K-A-2 চলে না)।\n২) বাকিগুলো Pure/Impure Sequence বা Set (একই মানের ভিন্ন চিহ্নের ৩–৪টি কার্ড)।\n*টিপস*: গ্রুপে সাজিয়ে রাখলে সহজ হয়, তবে এখন অটো-ডিটেক্টও হয়!'),
              _section('পয়েন্টের হিসাব (কম পয়েন্ট = ভালো!)', '• A, K, Q, J, 10 = ১০ পয়েন্ট করে\n• 2 – 9 = কার্ডের নিজ মান\n• Printed ও Wild Joker = ০ পয়েন্ট\n• জয়ী (বৈধ ডিক্লেয়ার) = ০ পয়েন্ট\n• হেরে গেলে: Pure Sequence থাকলে শুধু অমেলানো কার্ডের যোগফল (সর্বোচ্চ ৮০); না থাকলে সব ১৩টি কার্ডের যোগফল (সর্বোচ্চ ৮০)।\n• ভুল ডিক্লেয়ার = ৮০ পয়েন্ট\n• ড্রপ: প্রথম পালায় (কার্ড না তুলে) ২০, মাঝপথে ৪০।'),
              _section('উদাহরণ', 'অন্যজন জিতলে আপনার কাছে অমেলানো K♠ (10), 7♥ (7), 4♦ (4), Wild Joker (0) থাকলে মোট = ২১ পয়েন্ট যোগ হবে।'),
            ]
          : [
              _section('Goal & Cards', '2–4 players, 13 cards each (2 decks + jokers). Jokers = 0 pts and substitute any card. If the wild card is a printed joker, Aces become wild (0 pts).'),
              _section('To Declare (Win)', 'At least 2 sequences including 1 Pure Sequence (no joker substitute; Q-K-A or A-2-3 valid, K-A-2 invalid). Remaining groups must be valid sequences or sets. Auto-detect now verifies valid hands too!'),
              _section('Scoring (Lower is Better!)', '• A, K, Q, J, 10 = 10 pts each\n• 2 – 9 = face value\n• Printed & Wild Jokers = 0 pts\n• Winner = 0 pts\n• Loser (capped at 80): with ≥1 Pure Sequence, only unmelded cards count; otherwise all cards count.\n• Wrong Declare = 80 pts\n• First Drop = 20 pts, Middle Drop = 40 pts.'),
            ],
    );
  }

  Widget _buildGinRummy(bool bn) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: bn
          ? [
              _section('লক্ষ্য ও কার্ড', '২ জন, ১০টি করে কার্ড (জোকার নেই)। Set (একই মানের ৩–৪টি) ও Run (একই চিহ্নের পরপর ৩+; A শুধু নিচে A-2-3) বানিয়ে Deadwood কমান।'),
              _section('পয়েন্টের হিসাব (বেশি পয়েন্ট = জয়!)', '• A = ১ পয়েন্ট (রামির মতো ১০ নয়!)\n• 2 – 9 = নিজ মান\n• 10, J, Q, K = ১০ পয়েন্ট করে\n• জিন (Gin — Deadwood ০) = ২৫ বোনাস + প্রতিপক্ষের Deadwood!\n• নক (Knock — Deadwood ≤ ১০) = Layoff-এর পর তুলনা। আপনার কম হলে পার্থক্য পাবেন; সমান বা বেশি হলে Undercut (প্রতিপক্ষ পায় পার্থক্য + ২৫ বোনাস)।\n• যে আগে ১০০ পয়েন্ট পাবে সে বিজয়ী!'),
            ]
          : [
              _section('Goal & Cards', '2 players, 10 cards each (no jokers). Build Sets & Runs (Ace low: A-2-3) to minimize Deadwood.'),
              _section('Scoring (Higher Wins!)', '• A = 1 pt\n• 2 – 9 = face value\n• 10, J, Q, K = 10 pts each\n• Gin (Deadwood 0) = +25 bonus + opponent deadwood\n• Knock (Deadwood ≤ 10) = lower deadwood after layoffs wins difference; tie/higher is Undercut (opponent wins difference + 25).\n• First to 100 points wins!'),
            ],
    );
  }

  Widget _buildHazari(bool bn) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: bn
          ? [
              _section('লক্ষ্য ও গ্রুপ সাজানো', '৪ জন, ১৩টি কার্ড করে। ৪টি গ্রুপে ভাগ করুন: ৩ – ৩ – ৩ – ৪ (গ্রুপ ১ ≥ গ্রুপ ২ ≥ গ্রুপ ৩, বাকি ৪টি গ্রুপ ৪)।'),
              _section('গ্রুপের শক্তি (বড় → ছোট)', '১) ট্রয় (Troy): এক মানের ৩টি\n২) কালার রান (Color Run): এক চিহ্নের পরপর ৩টি (A-K-Q > A-2-3)\n৩) রান (Run): ভিন্ন চিহ্নের পরপর ৩টি\n৪) কালার (Color): একই চিহ্নের ৩টি\n৫) জোড়া (Pair): একই মানের ২টি\n৬) ইন্ডি (Indi): সবচেয়ে বড় কার্ড'),
              _section('পয়েন্টের হিসাব (বেশি পয়েন্ট = জয়!)', '• A, K, Q, J, 10 = ১০ পয়েন্ট করে\n• 2 – 9 = ৫ পয়েন্ট করে\n• পুরো ডেক মিলে প্রতি রাউন্ড = ৩৬০ পয়েন্ট!\n• প্রতিটি গ্রুপে যার কার্ড সবচেয়ে বড়, সে ওই গ্রুপের ৪ জনের সব কার্ডের পয়েন্ট জিতে নেয়।\n• যে সবার আগে ১০০০ পয়েন্ট পাবে সে বিজয়ী!'),
            ]
          : [
              _section('Goal & Grouping', '4 players, 13 cards each. Arrange into 3-3-3-4 (Group 1 ≥ Group 2 ≥ Group 3, remaining 4 cards in Group 4).'),
              _section('Rankings (High → Low)', 'Troy > Color Run (A-K-Q > A-2-3) > Run > Color > Pair > Indi.'),
              _section('Scoring (Higher Wins!)', '• A, K, Q, J, 10 = 10 pts each\n• 2 – 9 = 5 pts each\n• Total per round = 360 pts!\n• Group winner collects all 4 players’ points in that group. First to 1000 wins!'),
            ],
    );
  }

  Widget _buildTwentyNine(bool bn) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: bn
          ? [
              _section('খেলোয়াড় ও টিম', '৪ জন, ২ বনাম ২ টিম (১ ও ৩ নম্বর = টিম A, ২ ও ৪ নম্বর = টিম B)। মোট ৩২টি কার্ড (J, 9, A, 10, K, Q, 8, 7 × ৪ রঙ)।'),
              _section('বিড ও ট্রাম্প (রং)', 'প্রথমে ৪টি করে কার্ড দেওয়া হয়। বিড করুন ১৬ থেকে ২৮ (বা Pass)। সর্বোচ্চ বিডার গোপনে ট্রাম্প/রং বেছে নেয় → তারপর আরও ৪টি করে কার্ড (মোট ৮টি) দেওয়া হয়।'),
              _section('পয়েন্টের হিসাব (মোট ২৯!)', '• J (গোলাম) = ৩ পয়েন্ট (সবচেয়ে বড়)\n• 9 (নয়) = ২ পয়েন্ট\n• A (টেক্কা) = ১ পয়েন্ট\n• 10 (দশ) = ১ পয়েন্ট\n• K, Q, 8, 7 = ০ পয়েন্ট\n• ৮টি কার্ডের পয়েন্ট = ২৮, শেষ হাত (৮ম ট্রিক) জেতার বোনাস = +১ → মোট ২৯ পয়েন্ট!'),
              _section('খেলা ও জয়', 'লিড স্যুট থাকলে অবশ্যই সেটিই খেলতে হবে। না থাকলে ট্রাম্প খুলে (Reveal Trump) রং কাটতে পারেন। বিডার টিম অন্তত বিডের সমান পয়েন্ট পেলে জিতবে (+১ গেম পয়েন্ট), নাহলে বিপক্ষ টিম জিতবে!'),
            ]
          : [
              _section('Teams & Deck', '4 players, 2v2 partnership (seats 0 & 2 = Team A, seats 1 & 3 = Team B). 32-card deck: J, 9, A, 10, K, Q, 8, 7 of each suit.'),
              _section('Bidding & Hidden Trump', '4 cards dealt first. Bid 16–28 (or Pass). Highest bidder privately selects the Trump suit, then remaining 4 cards are dealt (8 each).'),
              _section('Scoring (Total = 29!)', '• J = 3 pts (highest)\n• 9 = 2 pts\n• A = 1 pt\n• 10 = 1 pt\n• K, Q, 8, 7 = 0 pts\n• Last trick bonus = +1 pt (28 + 1 = 29 total!).'),
              _section('Winning a Round', 'Follow lead suit if held; if void you may Reveal Trump. Bidding team wins (+1) if it captures ≥ its bid; otherwise opponents win (+1)!'),
            ],
    );
  }

  Widget _section(String title, String body) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      color: AppTheme.ivory,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppTheme.crimson)),
            const SizedBox(height: 6),
            Text(body, style: const TextStyle(fontSize: 13, height: 1.5, color: AppTheme.ink)),
          ],
        ),
      ),
    );
  }
}
