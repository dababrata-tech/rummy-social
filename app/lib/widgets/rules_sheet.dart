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
            : 0;

    return DefaultTabController(
      length: 3,
      initialIndex: initialIndex,
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.72,
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2)),
            ),
            const SizedBox(height: 10),
            Text(
              bn ? 'খেলার নিয়ম' : 'How to Play',
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: AppTheme.crimson),
            ),
            TabBar(
              labelColor: AppTheme.crimson,
              unselectedLabelColor: AppTheme.inkMuted,
              indicatorColor: AppTheme.crimson,
              tabs: [
                Tab(text: bn ? 'ইন্ডিয়ান রামি' : 'Indian Rummy'),
                Tab(text: bn ? 'জিন রামি' : 'Gin Rummy'),
                Tab(text: bn ? 'হাজারী' : 'Hazari'),
              ],
            ),
            Expanded(
              child: TabBarView(
                children: [
                  _buildIndianRummy(bn),
                  _buildGinRummy(bn),
                  _buildHazari(bn),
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
              _section('লক্ষ্য ও কার্ড', '২–৪ জন, ১৩টি কার্ড করে (২ ডেক + জোকার)। Wild Joker ও প্রিন্টেড জোকার = ০ পয়েন্ট, যেকোনো কার্ডের বদলি হতে পারে।'),
              _section('প্রতি পালায়', 'বদ্ধ বা খোলা তাস থেকে ১টি নিন → হাতে ১৪টি হলে ১টি ফেলুন (Discard)।'),
              _section('জিততে (Declare) কী লাগবে?', '১) কমপক্ষে ২টি সিকোয়েন্স (Sequence), যার মধ্যে অন্তত ১টি খাঁটি (Pure — জোকার ছাড়া একই চিহ্নের পরপর ৩+ কার্ড, যেমন ♥4 ♥5 ♥6 বা ♠Q ♠K ♠A; K-A-2 চলে না)।\n২) বাকিগুলো Pure/Impure Sequence বা Set (একই মানের ভিন্ন চিহ্নের ৩–৪টি কার্ড, যেমন ♠8 ♥8 ♦8)।'),
              _section('অ্যাপে কীভাবে খেলবেন?', 'কার্ড ট্যাপ করে সিলেক্ট করুন → "গ্রুপ করুন" চাপুন → সব গ্রুপ ঠিক হলে ১টি ফিনিশ কার্ড সিলেক্ট করে "ডিক্লেয়ার" চাপুন!'),
              _section('পয়েন্ট ও ড্রপ', 'A, K, Q, J, 10 = ১০, 2–9 = নিজ মান, জোকার = ০। জয়ী = ০; ভুল ডিক্লেয়ার = ৮০ পেনাল্টি। ড্রপ: প্রথম পালায় ২০, পরে ৪০।'),
            ]
          : [
              _section('Goal & Cards', '2–4 players, 13 cards each (2 decks + jokers). Wild & printed jokers = 0 pts and can substitute any card.'),
              _section('Each Turn', 'Draw 1 card from Closed or Open pile → Discard 1 card.'),
              _section('To Declare (Win)', '1) At least 2 sequences, with at least 1 Pure Sequence (same suit consecutive 3+ cards, no joker substitute; e.g. ♥4 ♥5 ♥6 or ♠Q ♠K ♠A; K-A-2 invalid).\n2) Remaining groups must be valid sequences or sets (3–4 cards same rank, different suits).'),
              _section('In the App', 'Tap cards → press "Group" to see live Pure/Impure/Set badges → pick 1 finish card → press "Declare".'),
              _section('Scoring & Drop', 'A/K/Q/J/10 = 10, 2–9 = face value, jokers = 0. Winner gets 0; wrong declare = 80 penalty. First drop = 20, middle drop = 40.'),
            ],
    );
  }

  Widget _buildGinRummy(bool bn) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: bn
          ? [
              _section('লক্ষ্য ও কার্ড', '২ জন খেলোয়াড়, ১০টি করে কার্ড (জোকার নেই)। কার্ডগুলোকে Set (একই মান) ও Run (একই চিহ্নের পরপর ৩+; A শুধু নিচে A-2-3) বানিয়ে Deadwood কমান।'),
              _section('পয়েন্ট', 'A = ১, 2–9 = নিজ মান, 10, J, Q, K = ১০।'),
              _section('খেলা ও শেষ করা', 'শুরুতে খোলা কার্ড নিতে পারেন বা "পাস" করুন। প্রতি পালায় ১টি নিন, ১টি ফেলুন।'),
              _section('নক ও জিন', '• জিন (Gin): Deadwood = ০ হলে → ২৫ বোনাস + প্রতিপক্ষের Deadwood!\n• নক (Knock): Deadwood ≤ ১০ হলে → তুলনা হয়। আপনার কম হলে পার্থক্য পাবেন; সমান/বেশি হলে Undercut (প্রতিপক্ষ পায় পার্থক্য + ২৫)।'),
              _section('ম্যাচ জয়', 'যে আগে ১০০ পয়েন্ট পাবে সে বিজয়ী!'),
            ]
          : [
              _section('Goal & Cards', '2 players, 10 cards each (no jokers). Build Sets & Runs (Ace low A-2-3) to lower unmelded Deadwood.'),
              _section('Point Values', 'A = 1, 2–9 = face value, 10/J/Q/K = 10.'),
              _section('Knock & Gin', '• Gin: Deadwood = 0 → +25 bonus + opponent deadwood.\n• Knock: Deadwood ≤ 10 → compare after layoffs. Lower wins difference; tie/higher is Undercut (opponent wins difference + 25).'),
              _section('Match Target', 'First player to 100 points wins!'),
            ],
    );
  }

  Widget _buildHazari(bool bn) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: bn
          ? [
              _section('লক্ষ্য ও কার্ড', '৪ জন খেলোয়াড়, ১৩টি করে কার্ড (জোকার নেই)। কার্ডগুলো ৪টি গ্রুপে সাজান: ৩ – ৩ – ৩ – ৪ (গ্রুপ ১ সবচেয়ে শক্তিশালী ≥ গ্রুপ ২ ≥ গ্রুপ ৩, বাকি ৪টি গ্রুপ ৪)।'),
              _section('গ্রুপের শক্তি (বড় → ছোট)', '১) ট্রয় (Troy): এক মানের ৩টি\n২) কালার রান (Color Run): এক চিহ্নের পরপর ৩টি (A-K-Q > A-2-3)\n৩) রান (Run): ভিন্ন চিহ্নের পরপর ৩টি\n৪) কালার (Color): একই চিহ্নের ৩টি\n৫) জোড়া (Pair): একই মানের ২টি\n৬) ইন্ডি (Indi): সবচেয়ে বড় কার্ড'),
              _section('পয়েন্ট ও বিজয়', 'A, K, Q, J, 10 = ১০, 2–9 = ৫ (মোট ৩৬০ পয়েন্ট/রাউন্ড)। প্রতি গ্রুপের বিজয়ী সবার পয়েন্ট নেয়। যে আগে ১০০০ পয়েন্ট পাবে সে বিজয়ী!'),
            ]
          : [
              _section('Goal & Cards', '4 players, 13 cards each. Split into 4 ordered groups: 3-3-3-4 (Group 1 ≥ Group 2 ≥ Group 3, remaining 4 cards in Group 4).'),
              _section('Rankings (High → Low)', '1) Troy (three of a kind)\n2) Color Run (straight flush, A-K-Q > A-2-3)\n3) Run (straight)\n4) Color (flush)\n5) Pair\n6) Indi (high card)'),
              _section('Scoring & Win', 'A/K/Q/J/10 = 10, 2–9 = 5 (360 pts per round). Group winner collects all 4 players’ card points in that group. First to 1000 wins!'),
            ],
    );
  }

  Widget _section(String title, String body) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppTheme.crimson)),
            const SizedBox(height: 6),
            Text(body, style: const TextStyle(fontSize: 13, height: 1.45, color: AppTheme.textPrimary)),
          ],
        ),
      ),
    );
  }
}
