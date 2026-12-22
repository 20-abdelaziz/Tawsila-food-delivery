import '../models/food_item.dart';
import '../models/restaurant.dart';

/// What a spoken (or typed) voice command asks for.
enum VoiceIntentType {
  navigate,
  search,
  recommend,
  cart,
  checkout,
  orderStatus,
  readPage,
  addToCart,
  faq,
  help,
  stop,
  unknown,
}

/// Screens the voice assistant can open.
class VoiceTarget {
  VoiceTarget._();
  static const home = 'home';
  static const assistant = 'assistant';
  static const favorites = 'favorites';
  static const orders = 'orders';
  static const account = 'account';
  static const vouchers = 'vouchers';
  static const help = 'help';
  static const profile = 'profile';
  static const back = 'back';
}

/// Topics the voice assistant answers directly.
class VoiceFaq {
  VoiceFaq._();
  static const deliveryFee = 'delivery_fee';
  static const payment = 'payment';
  static const deliveryTime = 'delivery_time';
  static const cancel = 'cancel';
  static const contact = 'contact';
}

class VoiceIntent {
  final VoiceIntentType type;

  /// Screen for [VoiceIntentType.navigate], topic for [VoiceIntentType.faq].
  final String? target;

  /// Words to search for, or the full request for recommendations.
  final String? query;

  /// True when the command was spoken in Arabic (reply in Arabic).
  final bool arabic;

  const VoiceIntent(this.type, {this.target, this.query, this.arabic = false});

  @override
  String toString() => 'VoiceIntent($type, target: $target, query: $query, arabic: $arabic)';
}

/// Turns Arabic (MSA + Egyptian) and English commands into [VoiceIntent]s.
class VoiceCommandParser {
  const VoiceCommandParser();

  static final _arabicChars = RegExp(r'[\u0600-\u06FF]');

  /// Lower-cases and unifies Arabic letter forms and digits.
  static String normalize(String input) {
    var t = input.toLowerCase().trim();
    t = t.replaceAll(RegExp(r'[\u064B-\u0652\u0640]'), ''); // diacritics, tatweel
    t = t.replaceAll(RegExp('[أإآ]'), 'ا').replaceAll('ة', 'ه').replaceAll('ى', 'ي').replaceAll('ؤ', 'و').replaceAll('ئ', 'ي');
    const eastern = '٠١٢٣٤٥٦٧٨٩';
    for (var i = 0; i < 10; i++) {
      t = t.replaceAll(eastern[i], '$i');
    }
    t = t.replaceAll(RegExp(r'[؟?!.,،]'), ' ');
    return t.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  static bool isArabic(String text) => _arabicChars.hasMatch(text);

  static bool _any(String t, List<String> words) => words.any((w) => _has(t, w));

  /// Whole-word match for short Latin words, substring match otherwise.
  static bool _has(String t, String w) {
    if (RegExp(r'^[a-z]{1,4}$').hasMatch(w)) return RegExp('\\b$w\\b').hasMatch(t);
    return t.contains(w);
  }

  static const _stop = ['stop', 'be quiet', 'cancel that', 'اسكت', 'كفايه', 'وقف', 'بطل'];
  static const _help = [
    'help me', 'what can you do', 'what can i say', 'commands', 'how do i use',
    'تقدر تعمل ايه', 'اقول ايه', 'الاوامر', 'بتعمل ايه', 'اعمل ايه', 'ساعدني',
  ];
  static const _read = [
    'read', 'tell me about', 'details', 'describe', 'what is this',
    'اقرا', 'احكيلي', 'التفاصيل', 'تفاصيل', 'ده ايه', 'قولي عن',
  ];
  static const _add = [
    'add to cart', 'add this', 'add it', 'i will take', 'order this', 'add one',
    'ضيف', 'اضيف', 'اضف', 'حط في السله', 'حطه في السله', 'اطلب ده', 'اطلبه', 'عايز ده', 'عاوز ده', 'هاخد ده',
  ];
  static const _orderStatus = [
    'where is my order', 'order status', 'track', 'status of my order', 'is my order',
    'طلبي فين', 'الاوردر فين', 'الطلب فين', 'حاله الطلب', 'حاله الاوردر', 'تتبع', 'الاوردر وصل', 'طلبي وصل',
  ];
  static const _checkout = ['checkout', 'check out', 'place order', 'place my order', 'اكمل الطلب', 'اكمل الاوردر', 'ادفع', 'تاكيد الطلب'];
  static const _cart = ['cart', 'basket', 'السله', 'سله', 'الكارت', 'العربيه'];
  static const _recommend = [
    'recommend', 'suggest', 'what should i eat', 'surprise me', 'something to eat', 'hungry',
    'اقترح', 'رشحلي', 'رشح', 'اكل ايه', 'ناكل ايه', 'مش عارف اكل', 'جعان', 'جعانه', 'فاجئني',
  ];
  static const _searchTriggers = [
    'search for', 'search', 'look for', 'find me', 'find', 'show me', 'i want', 'i would like', 'get me',
    'دور علي', 'دورلي علي', 'ابحث عن', 'ابحث', 'دور', 'عايز', 'عاوز', 'عايزه', 'عاوزه', 'نفسي في', 'هاتلي', 'هات', 'فين', 'وريني',
  ];

  static const Map<String, List<String>> _faq = {
    VoiceFaq.deliveryFee: ['delivery fee', 'delivery cost', 'how much is delivery', 'مصاريف التوصيل', 'سعر التوصيل', 'التوصيل بكام', 'الدليفري بكام', 'مصاريف الدليفري'],
    VoiceFaq.deliveryTime: ['how long', 'delivery time', 'when will', 'هيوصل امتي', 'وقت التوصيل', 'بياخد قد ايه', 'امتي يوصل', 'هياخد وقت'],
    VoiceFaq.payment: ['payment', 'pay with', 'pay by', 'how can i pay', 'cash', 'credit card', 'visa', 'الدفع', 'ادفع ازاي', 'كاش', 'فيزا', 'طرق الدفع'],
    VoiceFaq.cancel: ['cancel my order', 'cancel order', 'how to cancel', 'الغي الطلب', 'الغاء الطلب', 'الغي الاوردر', 'الغاء'],
    VoiceFaq.contact: ['customer service', 'contact', 'call you', 'phone number', 'support', 'خدمه العملاء', 'اكلم حد', 'رقم التليفون', 'اتصل', 'الدعم'],
  };

  static const Map<String, List<String>> _targets = {
    VoiceTarget.back: ['go back', 'back', 'previous', 'ارجع', 'رجوع', 'الصفحه اللي فاتت'],
    VoiceTarget.vouchers: ['voucher', 'coupon', 'promo', 'discount', 'offers', 'كوبون', 'الكوبونات', 'خصم', 'الخصومات', 'العروض'],
    VoiceTarget.favorites: ['favorite', 'favourite', 'saved', 'المفضله', 'المفضلات', 'مفضلتي'],
    VoiceTarget.orders: ['my orders', 'orders', 'order history', 'طلباتي', 'الطلبات', 'اوردراتي', 'الاوردرات'],
    VoiceTarget.profile: ['edit profile', 'personal details', 'my address', 'بياناتي', 'عنواني', 'تعديل البيانات'],
    VoiceTarget.account: ['account', 'profile', 'settings', 'حسابي', 'الحساب', 'البروفايل', 'الاعدادات'],
    VoiceTarget.assistant: ['chat', 'food assistant', 'chatbot', 'المساعد', 'الشات', 'الدردشه'],
    VoiceTarget.help: ['help page', 'faq', 'المساعده', 'الاسئله'],
    VoiceTarget.home: ['home', 'main page', 'start page', 'الرئيسيه', 'الصفحه الرئيسيه', 'البدايه', 'الهوم'],
  };
  static const _openWords = ['open', 'go to', 'take me', 'show', 'navigate', 'افتح', 'روح', 'خدني', 'وديني', 'وريني', 'ادخل', 'افتحلي'];

  /// Food words that make an unknown phrase a food request.
  static const Map<String, String> foodTerms = {
    'بيتزا': 'pizza', 'برجر': 'burger', 'برغر': 'burger', 'فراخ': 'chicken', 'دجاج': 'chicken', 'فرخه': 'chicken',
    'كشري': 'koshary', 'فول': 'foul', 'طعميه': 'falafel', 'فلافل': 'falafel', 'شاورما': 'shawarma', 'شاورمه': 'shawarma',
    'حواوشي': 'hawawshi', 'كريب': 'crepe', 'مكرونه': 'pasta', 'باستا': 'pasta', 'سلطه': 'salad', 'بطاطس': 'fries',
    'حلويات': 'dessert', 'حلو': 'dessert', 'كيك': 'cake', 'تورته': 'cake', 'شوكولاته': 'chocolate', 'ايس كريم': 'ice cream',
    'عصير': 'juice', 'قهوه': 'coffee', 'سمك': 'fish', 'جمبري': 'shrimp', 'لحمه': 'beef', 'كفته': 'kofta', 'كباب': 'kebab',
    'فطار': 'breakfast', 'ساندوتش': 'sandwich', 'سندوتش': 'sandwich', 'رز': 'rice', 'ملوخيه': 'molokhia', 'سجق': 'sausage',
    'جبنه': 'cheese', 'مشويات': 'grill', 'سوشي': 'sushi', 'بان كيك': 'pancake', 'وافل': 'waffle', 'دونات': 'donut',
  };

  VoiceIntent parse(String input) {
    final ar = isArabic(input);
    final t = normalize(input);
    if (t.isEmpty) return VoiceIntent(VoiceIntentType.unknown, arabic: ar);

    if (t.split(' ').length <= 3 && _any(t, _stop)) return VoiceIntent(VoiceIntentType.stop, arabic: ar);
    if (_any(t, _help)) return VoiceIntent(VoiceIntentType.help, arabic: ar);

    for (final e in _faq.entries) {
      if (_any(t, e.value)) return VoiceIntent(VoiceIntentType.faq, target: e.key, arabic: ar);
    }
    if (_any(t, _orderStatus)) return VoiceIntent(VoiceIntentType.orderStatus, arabic: ar);
    if (_any(t, _add)) return VoiceIntent(VoiceIntentType.addToCart, arabic: ar);
    if (_any(t, _checkout)) return VoiceIntent(VoiceIntentType.checkout, arabic: ar);
    if (_any(t, _cart)) return VoiceIntent(VoiceIntentType.cart, arabic: ar);
    if (_any(t, _read)) return VoiceIntent(VoiceIntentType.readPage, arabic: ar);
    if (_any(t, _recommend)) return VoiceIntent(VoiceIntentType.recommend, query: t, arabic: ar);

    // Screens: "open my orders", "روح المفضلة", or just "favorites".
    final opening = _any(t, _openWords);
    for (final e in _targets.entries) {
      if (_any(t, e.value)) {
        final words = t.split(' ').length;
        if (opening || words <= 3) return VoiceIntent(VoiceIntentType.navigate, target: e.key, arabic: ar);
      }
    }

    // "search for pizza", "عايز كشري", "دور على برجر".
    for (final trig in _searchTriggers) {
      final i = t.indexOf(trig);
      if (i >= 0 && (i == 0 || t[i - 1] == ' ')) {
        final q = t.substring(i + trig.length).replaceFirst(RegExp(r'^(for|a|an|some|the|علي|عن|في)\s+'), '').trim();
        if (q.isNotEmpty) {
          // Budgets and diets ("pizza under 100", "بدون لحمة") are better served by recommendations.
          if (RegExp(r'\d{2,}|under|less than|cheap|vegan|vegetarian|بدون|من غير|اقل من|رخيص|نباتي').hasMatch(q)) {
            return VoiceIntent(VoiceIntentType.recommend, query: t, arabic: ar);
          }
          return VoiceIntent(VoiceIntentType.search, query: q, arabic: ar);
        }
        return VoiceIntent(VoiceIntentType.search, query: '', arabic: ar);
      }
    }

    if (RegExp(r'\d{2,}|under|less than|vegan|vegetarian|بدون|من غير|اقل من|نباتي|حراق|spicy').hasMatch(t)) {
      return VoiceIntent(VoiceIntentType.recommend, query: t, arabic: ar);
    }
    // A bare food word ("pizza", "كشري") is a search.
    return VoiceIntent(VoiceIntentType.search, query: t, arabic: ar);
  }

  /// Search words for [query]: the original words plus English equivalents
  /// of Arabic food names, without filler words.
  static List<String> searchTerms(String query) {
    final q = normalize(query);
    final terms = <String>{};
    foodTerms.forEach((ar, en) {
      if (q.contains(ar)) terms.add(en);
    });
    const filler = {
      'a', 'an', 'the', 'some', 'me', 'please', 'want', 'from', 'with', 'and', 'of', 'to', 'for', 'restaurant', 'food',
      'من', 'في', 'علي', 'عن', 'و', 'لو', 'سمحت', 'مطعم', 'اكل', 'حاجه', 'واحد', 'ايه',
    };
    for (final w in q.split(' ')) {
      if (w.length >= 2 && !filler.contains(w) && !foodTerms.containsKey(w)) terms.add(w);
    }
    return terms.toList();
  }

  /// Ranks catalog matches for [query] (best first).
  static ({List<FoodItem> items, List<Restaurant> restaurants}) search(
    String query, {
    required List<FoodItem> items,
    required List<Restaurant> restaurants,
    int limit = 8,
  }) {
    final terms = searchTerms(query);
    if (terms.isEmpty) return (items: <FoodItem>[], restaurants: <Restaurant>[]);
    final rById = {for (final r in restaurants) r.id: r};

    int scoreText(String text, int weight) {
      final t = text.toLowerCase();
      return terms.where((w) => t.contains(w)).length * weight;
    }

    final rScored = <(Restaurant, int)>[];
    for (final r in restaurants) {
      final s = scoreText(r.name, 5) + scoreText(r.cuisines.join(' '), 2);
      if (s > 0) rScored.add((r, s));
    }
    rScored.sort((a, b) => b.$2.compareTo(a.$2));

    final iScored = <(FoodItem, int)>[];
    for (final i in items) {
      final r = rById[i.restaurantId];
      if (r == null) continue;
      final s = scoreText(i.name, 5) + scoreText(i.tags.join(' '), 2) + scoreText(i.description, 1) + scoreText(r.name, 2);
      if (s > 0) iScored.add((i, s));
    }
    iScored.sort((a, b) => b.$2 != a.$2 ? b.$2.compareTo(a.$2) : a.$1.price.compareTo(b.$1.price));

    return (
      items: iScored.take(limit).map((e) => e.$1).toList(),
      restaurants: rScored.take(4).map((e) => e.$1).toList(),
    );
  }
}
