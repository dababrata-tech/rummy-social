enum AppLang { bn, en }

class AppStrings {
  final AppLang lang;
  const AppStrings(this.lang);

  bool get isBn => lang == AppLang.bn;

  String get appTitle => isBn ? 'রামি' : 'Rummy';
  String get subtitle =>
      isBn ? 'খেলুন, চ্যাট করুন, ভয়েস কলে আড্ডা দিন' : 'Play, Chat & Voice Call Together';
  String get playerName => isBn ? 'আপনার নাম' : 'Your Name';
  String get serverUrl => isBn ? 'সার্ভার ঠিকানা' : 'Server URL';
  String get save => isBn ? 'সেভ' : 'Save';
  String get saved => isBn ? 'সেভ হয়েছে!' : 'Saved!';
  String get selectGame => isBn ? 'গেম বেছে নিন' : 'Choose a Game';
  String get createRoom => isBn ? 'প্রাইভেট রুম তৈরি করুন' : 'Create Private Room';
  String get joinRoom => isBn ? 'যোগ দিন' : 'Join';
  String get roomCode => isBn ? 'রুম কোড (৬ অক্ষর)' : '6-char Code';
  String get quickMatch => isBn ? 'কুইক ম্যাচ' : 'Quick Match';
  String get searching => isBn ? 'খেলোয়াড় খোঁজা হচ্ছে...' : 'Finding players...';
  String get cancel => isBn ? 'বাতিল' : 'Cancel';
  String get startGame => isBn ? 'খেলা শুরু করুন' : 'Start Game';
  String get waitingPlayers => isBn ? 'অন্য খেলোয়াড়দের অপেক্ষায়...' : 'Waiting for players...';
  String get copyCode => isBn ? 'কোড কপি' : 'Copy Code';
  String get copied => isBn ? 'কপি হয়েছে!' : 'Copied!';
  String get leaveRoom => isBn ? 'রুম ছাড়ুন' : 'Leave';
  String get host => isBn ? 'হোস্ট' : 'Host';

  // Navigation tabs
  String get tabGames => isBn ? 'গেমস' : 'Games';
  String get tabFriends => isBn ? 'বন্ধুরা' : 'Friends';
  String get tabProfile => isBn ? 'প্রোফাইল' : 'Profile';

  // Auth
  String get login => isBn ? 'লগইন' : 'Login';
  String get register => isBn ? 'নতুন অ্যাকাউন্ট' : 'Sign Up';
  String get username => isBn ? 'ইউজারনেম (a-z, 0-9)' : 'Username (a-z, 0-9)';
  String get password => isBn ? 'পাসওয়ার্ড' : 'Password';
  String get displayName => isBn ? 'প্রদর্শিত নাম' : 'Display Name';
  String get pickAvatar => isBn ? 'অ্যাভাটার বেছে নিন' : 'Pick Avatar';
  String get logout => isBn ? 'লগআউট' : 'Logout';
  String get playAsGuest => isBn ? 'সার্ভার সেটিং' : 'Server Settings';
  String get connected => isBn ? 'অনলাইনে যুক্ত' : 'Connected';
  String get offline => isBn ? 'সার্ভার সংযোগ নেই' : 'Not Connected';

  // Friends & presence
  String get searchPlayers => isBn ? 'নাম, ইউজারনেম বা RM-ID দিয়ে খুঁজুন' : 'Search name, username or RM-ID';
  String get addFriend => isBn ? 'যোগ করুন' : 'Add';
  String get requestSent => isBn ? 'পাঠানো' : 'Sent';
  String get friendRequests => isBn ? 'ফ্রেন্ড রিকোয়েস্ট' : 'Friend Requests';
  String get myFriends => isBn ? 'আমার বন্ধুরা' : 'My Friends';
  String get accept => isBn ? 'গ্রহণ' : 'Accept';
  String get decline => isBn ? 'বাদ দিন' : 'Decline';
  String get noFriendsYet => isBn ? 'এখনো কোনো বন্ধু নেই। উপরে খুঁজে যোগ করুন!' : 'No friends yet. Search above to add!';
  String get invite => isBn ? 'ডাকুন' : 'Invite';
  String get invitedTitle => isBn ? 'খেলার আমন্ত্রণ!' : 'Game Invite!';
  String get statusOnline => isBn ? 'অনলাইন' : 'Online';
  String get statusInRoom => isBn ? 'রুমে আছে' : 'In Room';
  String get statusPlaying => isBn ? 'খেলছে' : 'Playing';
  String get statusOffline => isBn ? 'অফলাইন' : 'Offline';
  String get onlineNow => isBn ? 'অনলাইন' : 'online';
  String get inviteFriends => isBn ? 'বন্ধু ডাকুন' : 'Invite Friends';
  String get inviteSent => isBn ? 'ইনভাইট পাঠানো হয়েছে!' : 'Invite sent!';

  // Profile stats
  String get gamesPlayed => isBn ? 'মোট খেলা' : 'Played';
  String get wins => isBn ? 'জয়' : 'Wins';
  String get totalPoints => isBn ? 'পয়েন্ট' : 'Points';
  String get winRate => isBn ? 'জয়ের হার' : 'Win %';
  String get playerId => isBn ? 'প্লেয়ার আইডি' : 'Player ID';
  String get language => isBn ? 'ভাষা' : 'Language';
  String get serverTip => isBn
      ? 'ফোনে পিসির সার্ভারের জন্য Mac-এর Wi-Fi IP (http://192.168.x.x:3000) বা অনলাইন Render লিংক দিন।'
      : 'Use your PC Wi-Fi IP (http://192.168.x.x:3000) or online Render https:// URL.';

  // Chat & Voice
  String get chat => isBn ? 'চ্যাট' : 'Chat';
  String get typeMessage => isBn ? 'বার্তা লিখুন...' : 'Type a message...';
  String get send => isBn ? 'পাঠান' : 'Send';
  String get voiceOn => isBn ? 'কল চালু' : 'Join Call';
  String get voiceOff => isBn ? 'কল শেষ' : 'Leave Call';
  String get mute => isBn ? 'মিউট' : 'Mute';
  String get unmute => isBn ? 'আনমিউট' : 'Unmute';
  String get speaker => isBn ? 'স্পিকার' : 'Speaker';

  // Table
  String get yourTurn => isBn ? 'আপনার পালা!' : 'Your turn!';
  String get waitTurn => isBn ? 'অন্য খেলোয়াড়ের পালা' : 'Opponent turn';
  String get closedDeck => isBn ? 'বদ্ধ তাস' : 'Closed';
  String get openDeck => isBn ? 'খোলা তাস' : 'Open';
  String get wildJoker => isBn ? 'জোকার' : 'Wild';
  String get discard => isBn ? 'ফেলুন' : 'Discard';
  String get declare => isBn ? 'ডিক্লেয়ার' : 'Declare';
  String get drop => isBn ? 'ড্রপ' : 'Drop';
  String get group => isBn ? 'গ্রুপ করুন' : 'Group';
  String get knock => isBn ? 'নক' : 'Knock';
  String get gin => isBn ? 'জিন!' : 'Gin!';
  String get pass => isBn ? 'পাস' : 'Pass';
  String get autoArrange => isBn ? 'অটো সাজান ও জমা দিন' : 'Auto Arrange & Submit';
  String get nextRound => isBn ? 'পরের রাউন্ড' : 'Next Round';
  String get deadwood => isBn ? 'ডেডউড' : 'Deadwood';
  String get score => isBn ? 'স্কোর' : 'Score';
  String get winner => isBn ? 'বিজয়ী!' : 'Winner!';
  String get comingSoon => isBn ? 'শীঘ্রই আসছে' : 'Coming soon';

  String gameName(String id) {
    switch (id) {
      case 'indian_rummy':
        return isBn ? 'ইন্ডিয়ান রামি' : 'Indian Rummy';
      case 'gin_rummy':
        return isBn ? 'জিন রামি' : 'Gin Rummy';
      case 'hazari':
        return isBn ? 'হাজারী' : 'Hazari';
      case 'twenty_nine':
        return isBn ? 'টুয়েন্টি নাইন (২৯)' : 'Twenty-Nine (29)';
      default:
        return isBn ? 'কাস্টম গেম' : 'Custom Game';
    }
  }

  String gameDesc(String id) {
    switch (id) {
      case 'indian_rummy':
        return isBn ? '১৩ কার্ড • ২-৪ জন' : '13 Cards • 2-4 Players';
      case 'gin_rummy':
        return isBn ? '১০ কার্ড • ২ জন' : '10 Cards • 2 Players';
      case 'hazari':
        return isBn ? '৪ জন • ১০০০ পয়েন্ট' : '4 Players • 1000 Pts';
      case 'twenty_nine':
        return isBn ? '৮ কার্ড • ৪ জন (২v২)' : '8 Cards • 4P (2v2)';
      default:
        return isBn ? 'শীঘ্রই আসছে' : 'Your rules soon';
    }
  }

  List<String> get quickChats => isBn
      ? const [
          'শুভকামনা! 🍀',
          'দারুণ চাল! 👏',
          'তাড়াতাড়ি খেলো ভাই 😄',
          'আবার খেলব?',
          'হাহা! 😂',
          'অসাধারণ! 🔥',
        ]
      : const [
          'Good luck! 🍀',
          'Nice move! 👏',
          'Play fast! 😄',
          'Rematch?',
          'Haha! 😂',
          'Awesome! 🔥',
        ];

  List<String> get emojis => const ['😂', '🔥', '👏', '😎', '😱', '❤️', '🍀', '👍'];
}
