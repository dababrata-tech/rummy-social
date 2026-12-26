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
      backgroundColor: AppTheme.ivory,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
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
        height: MediaQuery.of(context).size.height * 0.84,
        child: Column(
          children: [
            // Solid Crimson Header
            Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [AppTheme.crimsonDark, AppTheme.crimson],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
              ),
              child: Column(
                children: [
                  Container(
                    width: 44,
                    height: 4,
                    decoration: BoxDecoration(color: Colors.white38, borderRadius: BorderRadius.circular(2)),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text('📘 ', style: TextStyle(fontSize: 20)),
                      Text(
                        bn ? 'খেলার নিয়ম ও পয়েন্ট গাইড' : 'Official Rules & Scoring Guide',
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Colors.white),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TabBar(
                    isScrollable: true,
                    tabAlignment: TabAlignment.center,
                    labelColor: Colors.white,
                    unselectedLabelColor: Colors.white70,
                    labelStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                    indicatorColor: AppTheme.goldSoft,
                    indicatorWeight: 3,
                    tabs: [
                      Tab(text: bn ? '♠ ইন্ডিয়ান রামি' : '♠ Indian Rummy'),
                      Tab(text: bn ? '♥ জিন রামি' : '♥ Gin Rummy'),
                      Tab(text: bn ? '♦ হাজারী' : '♦ Hazari'),
                      Tab(text: bn ? '♣ ২৯ (Twenty-Nine)' : '♣ Twenty-Nine'),
                    ],
                  ),
                ],
              ),
            ),
            Expanded(
              child: SafeArea(
                top: false,
                child: TabBarView(
                  children: [
                    _buildIndianRummy(bn),
                    _buildGinRummy(bn),
                    _buildHazari(bn),
                    _buildTwentyNine(bn),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildIndianRummy(bool bn) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
      children: bn
          ? [
              _stepCard(
                '1',
                'মূল ধারণা ও জোকার',
                '২–৪ জন খেলোয়াড়, ১৩টি করে কার্ড (২ ডেক + জোকার)। টেবিলের পাশে খোলা কার্ডটি Wild Joker — ওই মানের সব কার্ড এবং প্রিন্টেড জোকার = ০ পয়েন্ট ও যেকোনো কার্ডের বদলি হতে পারে। (যদি খোলা কার্ডটিই Printed Joker হয়, তবে সব A (Ace) জোকার ও ০ পয়েন্ট হবে।)',
              ),
              _stepCard(
                '2',
                'বৈধ ডিক্লেয়ার (Declare)',
                'কমপক্ষে ২টি সিকোয়েন্স লাগবে — এর মধ্যে অন্তত ১টি Pure Sequence (জোকার ছাড়া একই চিহ্নের পরপর ৩+ কার্ড; যেমন ♥4 ♥5 ♥6 বা ♠Q ♠K ♠A; K-A-2 অবৈধ)। বাকিগুলো Pure/Impure Sequence বা Set (একই মানের ভিন্ন চিহ্নের ৩–৪টি কার্ড) হতে হবে।',
              ),
              _highlightCard(
                '🔥 G — ডাবল পয়েন্ট নিয়ম (×2)',
                'কোনো খেলোয়াড় যদি শুধুমাত্র কালার রান (Pure বা Impure Sequence — কোনো Set ছাড়া) দিয়ে ডিক্লেয়ার করে জিতেন, তবে এটিকে "G" ডিক্লেয়ার বলা হয় এবং পরাজিত সবার খোলা কার্ডের পয়েন্ট ডাবল (×2) যোগ হয়!',
                const Color(0xFFFFF4D6),
                const Color(0xFFB8860B),
              ),
              _highlightCard(
                '🏁 ২৫০ পয়েন্টে ম্যাচ শেষ',
                'রামিতে কম পয়েন্ট = ভালো! রাউন্ড শেষে যার মোট স্কোর আগে ২৫০ বা তার বেশি হবে সে হেরে যাবে এবং সবচেয়ে কম স্কোরধারী ম্যাচ বিজয়ী হবে। খেলা শেষে "সবার কার্ড দেখুন" বাটনে সবার হাত দেখা যাবে!',
                AppTheme.blush,
                AppTheme.crimson,
              ),
              _pointsTable(
                bn ? 'কার্ড ও পেনাল্টি পয়েন্টের তালিকা' : 'Card & Penalty Points',
                [
                  ['A, K, Q, J, 10', '১০ পয়েন্ট'],
                  ['2 – 9', 'নিজ সংখ্যা'],
                  ['Printed / Wild Joker', '০ পয়েন্ট'],
                  ['বিজয়ী (বৈধ ডিক্লেয়ার)', '০ পয়েন্ট'],
                  ['পরাজিত (Pure Sequence ছাড়া)', '৮০ পয়েন্ট'],
                  ['পরাজিত (Pure Sequence থাকলে)', 'শুধু খোলা/ভুল গ্রুপের কার্ড (সর্বোচ্চ ৮০)'],
                  ['G ডিক্লেয়ারে পরাজিত', 'উপরের পয়েন্ট × ২'],
                  ['ভুল ডিক্লেয়ার (Wrong Show)', '৮০ পয়েন্ট'],
                  ['First Drop / Middle Drop', '২০ / ৪০ পয়েন্ট'],
                ],
              ),
              _exampleCard(
                bn ? 'হিসাবের উদাহরণ' : 'Example',
                'আপনার সাজানো গ্রুপে ১টি Pure Sequence (♥2 ♥3 ♥4) ও ১টি Set (♠8 ♥8 ♦8) থাকলে শুধু খোলা কার্ড (যেমন K♠=10, 5♦=5 → ১৫ পয়েন্ট) যোগ হবে। আর কোনো Pure Sequence না থাকলে সরাসরি ৮০ পয়েন্ট (G ডিক্লেয়ার হলে × ২ = ১৬০ পয়েন্ট) যোগ হবে!',
              ),
            ]
          : [
              _stepCard('1', 'Setup & Jokers', '2–4 players, 13 cards each (2 decks + jokers). Wild & printed jokers = 0 pts. If the wild card itself is a printed joker, Aces become wild.'),
              _stepCard('2', 'Valid Declaration', 'At least 2 sequences including 1 Pure Sequence (no joker substitute; Q-K-A and A-2-3 valid, K-A-2 invalid). Remaining groups must be valid sequences or sets.'),
              _highlightCard('🔥 G — All-Runs Double (×2)', 'Winning solely with color runs (pure or impure sequences, ZERO sets) is a "G" declaration — every losing active player pays DOUBLE (×2) their ungrouped card points!', const Color(0xFFFFF4D6), const Color(0xFFB8860B)),
              _highlightCard('🏁 250-Point Match Bust', 'Lower score is better! The first player to reach ≥ 250 loses the match, and the lowest scorer wins! Tap "View All Cards" after any round to reveal every hand.', AppTheme.blush, AppTheme.crimson),
              _pointsTable('Card & Penalty Points', [
                ['A, K, Q, J, 10', '10 pts each'],
                ['2 – 9', 'Face value'],
                ['Printed / Wild Joker', '0 pts'],
                ['Winner', '0 pts'],
                ['Loser (no Pure Sequence)', '80 pts'],
                ['Loser (with Pure Sequence)', 'Open/invalid cards only (cap 80)'],
                ['G Declare Loser', 'Penalty × 2'],
                ['Wrong Show', '80 pts'],
                ['First / Middle Drop', '20 / 40 pts'],
              ]),
            ],
    );
  }

  Widget _buildGinRummy(bool bn) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
      children: bn
          ? [
              _stepCard('1', 'লক্ষ্য ও কার্ড', '২ জন খেলোয়াড়, ১০টি করে কার্ড (জোকার নেই)। Set (একই মানের ৩–৪টি) ও Run (একই চিহ্নের পরপর ৩+; A শুধু নিচে A-2-3) বানিয়ে Deadwood কমান।'),
              _pointsTable('কার্ড ও জয়ের পয়েন্ট (বেশি পয়েন্ট = জয়!)', [
                ['A (Ace)', '১ পয়েন্ট'],
                ['2 – 9', 'নিজ সংখ্যা'],
                ['10, J, Q, K', '১০ পয়েন্ট'],
                ['Gin (Deadwood = 0)', '+২৫ বোনাস + প্রতিপক্ষের Deadwood'],
                ['Knock (Deadwood ≤ 10)', 'Layoff শেষে পার্থক্য পয়েন্ট'],
                ['Undercut (সমান/বেশি)', 'প্রতিপক্ষ পায় পার্থক্য + ২৫'],
                ['ম্যাচ লক্ষ্য', 'প্রথম ১০০ পয়েন্ট'],
              ]),
            ]
          : [
              _stepCard('1', 'Goal & Cards', '2 players, 10 cards each (no jokers). Build Sets & Runs (Ace low) to minimize Deadwood.'),
              _pointsTable('Points (Higher Wins!)', [
                ['Ace', '1 pt'],
                ['2 – 9', 'Face value'],
                ['10, J, Q, K', '10 pts'],
                ['Gin (Deadwood 0)', '+25 + opponent deadwood'],
                ['Knock (≤ 10)', 'Difference after layoffs'],
                ['Undercut', 'Opponent gets diff + 25'],
                ['Match Target', 'First to 100 pts'],
              ]),
            ],
    );
  }

  Widget _buildHazari(bool bn) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
      children: bn
          ? [
              _stepCard('1', 'গ্রুপ সাজানো (৩-৩-৩-৪)', '৪ জন, ১৩টি করে কার্ড। গ্রুপ ১ ≥ গ্রুপ ২ ≥ গ্রুপ ৩ (৩টি করে) এবং বাকি ৪টি গ্রুপ ৪-এ থাকে।'),
              _stepCard('2', 'শক্তির ক্রম (বড় → ছোট)', '১) ট্রয় (Troy)  •  ২) কালার রান (A-K-Q > A-2-3)  •  ৩) রান  •  ৪) কালার  •  ৫) জোড়া (Pair)  •  ৬) ইন্ডি (Indi)'),
              _pointsTable('পয়েন্টের হিসাব (মোট ৩৬০ / রাউন্ড)', [
                ['A, K, Q, J, 10', '১০ পয়েন্ট করে'],
                ['2 – 9', '৫ পয়েন্ট করে'],
                ['ম্যাচ বিজয়ী', 'প্রথম ১০০০ পয়েন্ট'],
              ]),
            ]
          : [
              _stepCard('1', 'Grouping (3-3-3-4)', '4 players, 13 cards each. Order Group 1 ≥ Group 2 ≥ Group 3, remaining 4 cards in Group 4.'),
              _stepCard('2', 'Rankings (High → Low)', 'Troy > Color Run (A-K-Q > A-2-3) > Run > Color > Pair > Indi.'),
              _pointsTable('Scoring (360 pts / round)', [
                ['A, K, Q, J, 10', '10 pts each'],
                ['2 – 9', '5 pts each'],
                ['Match Target', 'First to 1000 pts'],
              ]),
            ],
    );
  }

  Widget _buildTwentyNine(bool bn) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
      children: bn
          ? [
              _stepCard('1', 'টিম ও বিডিং', '৪ জন (২ বনাম ২ টিম: ১ ও ৩ টিম A, ২ ও ৪ টিম B)। প্রথমে ৪টি কার্ড দিয়ে বিড হয় (১৬–২৮ বা Pass)। সর্বোচ্চ বিডার গোপনে ট্রাম্প/রং বেছে নিলে বাকি ৪টি কার্ড দেওয়া হয়।'),
              _stepCard('2', 'খেলা ও রং খোলা', 'লিড স্যুট থাকলে অবশ্যই সেটিই খেলতে হবে। না থাকলে "রং খুলুন" (Reveal Trump) চেপে ট্রাম্প দিয়ে হাত কাটতে পারেন।'),
              _pointsTable('কার্ডের পয়েন্ট ও শক্তি (মোট ২৯!)', [
                ['J (গোলাম)', '৩ পয়েন্ট (সর্বোচ্চ)'],
                ['9 (নয়)', '২ পয়েন্ট'],
                ['A (টেক্কা)', '১ পয়েন্ট'],
                ['10 (দশ)', '১ পয়েন্ট'],
                ['K, Q, 8, 7', '০ পয়েন্ট'],
                ['শেষ হাত (৮ম ট্রিক)', '+১ বোনাস (মোট ২৮+১ = ২৯)'],
              ]),
              _exampleCard('জয়-পরাজয়', 'বিডার টিম অন্তত বিডের সমান পয়েন্ট পেলে +১ গেম পয়েন্ট জিতবে, না পারলে বিপক্ষ টিম +১ জিতবে!'),
            ]
          : [
              _stepCard('1', 'Teams & Bidding', '4 players (2v2 partnership). Deal 4 cards → bid 16–28 (or Pass) → highest bidder hides Trump → deal remaining 4 cards.'),
              _stepCard('2', 'Tricks & Trump', 'Follow lead suit if held; if void you may Reveal Trump and play a trump card.'),
              _pointsTable('Card Points (Total = 29)', [
                ['J (Jack)', '3 pts (highest)'],
                ['9', '2 pts'],
                ['A (Ace)', '1 pt'],
                ['10', '1 pt'],
                ['K, Q, 8, 7', '0 pts'],
                ['Last Trick (8th)', '+1 bonus (28 + 1 = 29)'],
              ]),
            ],
    );
  }

  Widget _stepCard(String num, String title, String body) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 13,
              backgroundColor: AppTheme.crimson,
              child: Text(num, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w900)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: AppTheme.ink)),
                  const SizedBox(height: 4),
                  Text(body, style: const TextStyle(fontSize: 12.5, height: 1.48, color: AppTheme.inkMuted)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _highlightCard(String title, String body, Color bg, Color accent) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accent, width: 1.6),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: accent)),
          const SizedBox(height: 4),
          Text(body, style: const TextStyle(fontSize: 12.5, height: 1.48, color: AppTheme.ink)),
        ],
      ),
    );
  }

  Widget _pointsTable(String title, List<List<String>> rows) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: AppTheme.crimson)),
            const Divider(height: 14),
            ...rows.map((r) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(child: Text(r[0], style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppTheme.ink))),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(color: AppTheme.blush, borderRadius: BorderRadius.circular(8)),
                        child: Text(r[1], style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: AppTheme.crimsonDark)),
                      ),
                    ],
                  ),
                )),
          ],
        ),
      ),
    );
  }

  Widget _exampleCard(String title, String body) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFEEF7F1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF16A34A).withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('💡 $title', style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w900, color: Color(0xFF15803D))),
          const SizedBox(height: 4),
          Text(body, style: const TextStyle(fontSize: 12.5, height: 1.48, color: AppTheme.ink)),
        ],
      ),
    );
  }
}
