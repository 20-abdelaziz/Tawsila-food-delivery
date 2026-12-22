import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app/config.dart';
import '../app/navigation.dart';
import '../app/theme.dart';
import '../logic/recommender.dart';
import '../logic/voice_commands.dart';
import '../models/food_item.dart';
import '../models/order.dart';
import '../models/restaurant.dart';
import '../pages/cart_page.dart';
import '../pages/edit_profile_page.dart';
import '../pages/help_page.dart';
import '../pages/order_tracking_page.dart';
import '../pages/shell_page.dart';
import '../pages/vouchers_page.dart';
import '../services/auth_service.dart';
import '../services/cart_store.dart';
import '../services/catalog_store.dart';
import '../services/order_service.dart';
import '../services/voice_service.dart';
import 'common.dart';
import 'food_widgets.dart';

/// Opens the voice assistant sheet.
Future<void> openVoiceAssistant(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: AppColors.background,
      builder: (_) => const VoiceAssistantSheet(),
    );

/// Large, always-visible button that starts the voice assistant.
class VoiceFab extends StatelessWidget {
  const VoiceFab({super.key});

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: 'Voice assistant. المساعد الصوتي',
        child: FloatingActionButton.extended(
          heroTag: 'voice-fab',
          onPressed: () => openVoiceAssistant(context),
          backgroundColor: AppColors.brandDark,
          foregroundColor: Colors.white,
          icon: const Icon(Icons.mic_rounded, size: 26, color: AppColors.primary),
          label: const Text('Voice  •  صوت', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
          tooltip: 'Voice assistant',
        ),
      );
}

/// Microphone button for app bars.
class VoiceMicButton extends StatelessWidget {
  const VoiceMicButton({super.key});

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: 'Voice assistant',
        icon: const Icon(Icons.mic_rounded),
        onPressed: () => openVoiceAssistant(context),
      );
}

/// Speaker button that reads [text] aloud (tap again to stop).
class ReadAloudButton extends StatelessWidget {
  final String Function(bool arabic) text;
  const ReadAloudButton({super.key, required this.text});

  @override
  Widget build(BuildContext context) {
    final v = VoiceService.instance;
    return ListenableBuilder(
      listenable: v,
      builder: (context, _) => IconButton(
        tooltip: v.speaking ? 'Stop reading' : 'Read aloud',
        icon: Icon(v.speaking ? Icons.stop_circle_outlined : Icons.volume_up_rounded),
        onPressed: () => v.speaking ? v.stopSpeaking() : v.speak(text(v.language == 'ar'), force: true),
      ),
    );
  }
}

/// Spoken descriptions of catalog content.
class VoiceText {
  VoiceText._();

  static String price(num p, bool ar) {
    final s = p == p.roundToDouble() ? p.toInt().toString() : p.toStringAsFixed(2);
    return ar ? '$s جنيه' : '$s pounds';
  }

  static const _allergensAr = {'gluten': 'جلوتين', 'dairy': 'ألبان', 'nuts': 'مكسرات', 'egg': 'بيض', 'seafood': 'مأكولات بحرية'};
  static const _allergensEn = {'gluten': 'gluten', 'dairy': 'dairy', 'nuts': 'nuts', 'egg': 'egg', 'seafood': 'seafood'};

  static String item(FoodItem i, bool ar) {
    final r = CatalogStore.instance.restaurantById(i.restaurantId);
    final allergens = i.tags.where(_allergensEn.containsKey).toList();
    if (ar) {
      final b = StringBuffer('${i.name}${r != null ? ' من ${r.name}' : ''}. السعر ${price(i.price, true)}. ');
      if (i.description.isNotEmpty) b.write('${i.description}. ');
      if (i.calories > 0) b.write('فيها ${i.calories} سعر حراري. ');
      if (i.prepMinutes > 0) b.write('بتتحضر في حوالي ${i.prepMinutes} دقيقة. ');
      b.write(allergens.isEmpty
          ? 'مفيهاش مسببات حساسية معروفة. '
          : 'فيها ${allergens.map((a) => _allergensAr[a]).join(' و ')}. ');
      if (!i.available) b.write('للأسف مش متاحة دلوقتي. ');
      b.write('لو عايزها قول: ضيف للسلة.');
      return b.toString();
    }
    final b = StringBuffer('${i.name}${r != null ? ' from ${r.name}' : ''}. Price ${price(i.price, false)}. ');
    if (i.description.isNotEmpty) b.write('${i.description}. ');
    if (i.calories > 0) b.write('${i.calories} calories. ');
    if (i.prepMinutes > 0) b.write('Ready in about ${i.prepMinutes} minutes. ');
    b.write(allergens.isEmpty
        ? 'No common allergens listed. '
        : 'Contains ${allergens.map((a) => _allergensEn[a]).join(', ')}. ');
    if (!i.available) b.write('It is not available right now. ');
    b.write('To order it, say: add to cart.');
    return b.toString();
  }

  static String restaurant(Restaurant r, bool ar) {
    final items = CatalogStore.instance.items.where((i) => i.restaurantId == r.id).toList()
      ..sort((a, b) => a.price.compareTo(b.price));
    final top = items.take(3).map((i) => '${i.name} ${ar ? 'بـ' : 'for'} ${price(i.price, ar)}').join(ar ? '، ' : ', ');
    if (ar) {
      return '${r.name}. ${r.cuisines.join(' و ')}. التوصيل ${price(r.deliveryFee, true)} وبياخد حوالي ${r.deliveryMinutes} دقيقة. '
          'المنيو فيه ${items.length} صنف${top.isNotEmpty ? '، منهم $top' : ''}.';
    }
    return '${r.name}. ${r.cuisines.join(', ')}. Delivery costs ${price(r.deliveryFee, false)} and takes about ${r.deliveryMinutes} minutes. '
        'The menu has ${items.length} dishes${top.isNotEmpty ? ', including $top' : ''}.';
  }

  static String status(String s, bool ar, String mode) {
    if (!ar) return OrderStatus.label(s, mode: mode);
    return switch (s) {
      OrderStatus.placed => 'المطعم استلم طلبك',
      OrderStatus.preparing => 'طلبك بيتحضر دلوقتي',
      OrderStatus.ready => mode == 'delivery' ? 'طلبك جاهز ومستني الطيار' : 'طلبك جاهز تستلمه',
      OrderStatus.onTheWay => 'الطيار في الطريق ليك',
      OrderStatus.delivered => 'طلبك وصل',
      OrderStatus.cancelled => 'الطلب اتلغى',
      _ => s,
    };
  }
}

class VoiceAssistantSheet extends StatefulWidget {
  const VoiceAssistantSheet({super.key});

  @override
  State<VoiceAssistantSheet> createState() => _VoiceAssistantSheetState();
}

class _VoiceAssistantSheetState extends State<VoiceAssistantSheet> with SingleTickerProviderStateMixin {
  final VoiceService _v = VoiceService.instance;
  final _input = TextEditingController();
  late final AnimationController _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 1300));

  String? _heard;
  String? _reply;
  bool _replyArabic = true;
  List<FoodItem> _items = const [];
  List<Restaurant> _restaurants = const [];
  FoodOrder? _order;
  bool _showCartButton = false;

  bool get _ar => _v.language == 'ar';

  @override
  void initState() {
    super.initState();
    _v.addListener(_onVoice);
    _v.prepare().then((_) {
      if (mounted && _v.speechAvailable) _listen();
    });
  }

  void _onVoice() {
    if (!mounted) return;
    if (_v.isListening && !_pulse.isAnimating) _pulse.repeat();
    if (!_v.isListening && _pulse.isAnimating) _pulse.stop();
    setState(() {});
  }

  @override
  void dispose() {
    _v.removeListener(_onVoice);
    _v.stopListening();
    _pulse.dispose();
    _input.dispose();
    super.dispose();
  }

  void _listen() {
    if (_v.isListening) {
      _v.stopListening();
      return;
    }
    _v.listen((text) => _handle(text));
  }

  void _sendTyped() {
    final t = _input.text.trim();
    if (t.isEmpty) return;
    _input.clear();
    FocusScope.of(context).unfocus();
    _handle(t);
  }

  void _say(String ar, String en, {required bool arabic}) {
    final text = arabic ? ar : en;
    setState(() {
      _reply = text;
      _replyArabic = arabic;
    });
    _v.speak(text, lang: arabic ? 'ar' : 'en');
  }

  /// Closes the sheet, then runs [action] on the app navigator.
  void _closeThen(void Function(NavigatorState nav) action, {required String ar, required String en, required bool arabic}) {
    _v.speak(arabic ? ar : en, lang: arabic ? 'ar' : 'en');
    Navigator.of(context).pop();
    final nav = appNavigatorKey.currentState;
    if (nav != null) action(nav);
  }

  void _goTab(NavigatorState nav, int tab) {
    nav.popUntil((r) => r.isFirst);
    ShellPage.goTo(tab);
  }

  Future<void> _handle(String raw) async {
    final intent = const VoiceCommandParser().parse(raw);
    final ar = intent.arabic || (_ar && !RegExp('[a-zA-Z]').hasMatch(raw));
    _v.clearError();
    setState(() {
      _heard = raw;
      _items = const [];
      _restaurants = const [];
      _order = null;
      _showCartButton = false;
    });
    final catalog = CatalogStore.instance;
    final cart = CartStore.instance;

    switch (intent.type) {
      case VoiceIntentType.stop:
        await _v.stopSpeaking();
        setState(() => _reply = ar ? 'تمام.' : 'Okay.');

      case VoiceIntentType.help:
        _say(
          'تقدر تقولّي مثلاً: دوّر على بيتزا، اقترح أكلة فراخ بأقل من ٢٠٠ جنيه، افتح طلباتي، طلبي فين، السلة فيها إيه، اقرا التفاصيل، أو ضيف للسلة وانت فاتح أكلة.',
          'You can say, for example: search for pizza, suggest a chicken meal under 200, open my orders, where is my order, what is in my cart, read the details, or add to cart while a meal is open.',
          arabic: ar,
        );

      case VoiceIntentType.navigate:
        switch (intent.target) {
          case VoiceTarget.back:
            _closeThen((n) => n.maybePop(), ar: 'رجعتك للصفحة اللي فاتت.', en: 'Going back.', arabic: ar);
          case VoiceTarget.home:
            _closeThen((n) => _goTab(n, 0), ar: 'دي الصفحة الرئيسية.', en: 'Here is the home page.', arabic: ar);
          case VoiceTarget.assistant:
            _closeThen((n) => _goTab(n, 1), ar: 'فتحتلك مساعد الأكل.', en: 'Opening the food assistant.', arabic: ar);
          case VoiceTarget.favorites:
            _closeThen((n) => _goTab(n, 2), ar: 'دي الأكلات المفضلة عندك.', en: 'Here are your favorites.', arabic: ar);
          case VoiceTarget.orders:
            _closeThen((n) => _goTab(n, 3), ar: 'دي طلباتك.', en: 'Here are your orders.', arabic: ar);
          case VoiceTarget.account:
            _closeThen((n) => _goTab(n, 4), ar: 'ده حسابك.', en: 'Here is your account.', arabic: ar);
          case VoiceTarget.profile:
            _closeThen((n) {
              n.popUntil((r) => r.isFirst);
              n.push(MaterialPageRoute(builder: (_) => const EditProfilePage()));
            }, ar: 'دي بياناتك الشخصية.', en: 'Here are your personal details.', arabic: ar);
          case VoiceTarget.vouchers:
            _closeThen((n) {
              n.popUntil((r) => r.isFirst);
              n.push(MaterialPageRoute(builder: (_) => const VouchersPage()));
            }, ar: 'دي الكوبونات المتاحة ليك.', en: 'Here are your vouchers.', arabic: ar);
          case VoiceTarget.help:
            _closeThen((n) {
              n.popUntil((r) => r.isFirst);
              n.push(MaterialPageRoute(builder: (_) => const HelpPage()));
            }, ar: 'دي صفحة المساعدة.', en: 'Here is the help page.', arabic: ar);
        }

      case VoiceIntentType.search:
        final q = intent.query ?? '';
        if (q.isEmpty) {
          _say('تحب تدوّر على إيه؟ قول مثلاً: دوّر على كشري.', 'What would you like to find? Say, for example: search for burger.',
              arabic: ar);
          break;
        }
        final r = VoiceCommandParser.search(q, items: catalog.items, restaurants: catalog.restaurants);
        setState(() {
          _items = r.items;
          _restaurants = r.restaurants;
        });
        if (r.items.isEmpty && r.restaurants.isEmpty) {
          _say('مالقيتش حاجة لـ "$q". جرّب كلمة تانية زي بيتزا أو فراخ أو كشري.',
              'I couldn\'t find anything for "$q". Try another word like pizza, chicken or koshary.',
              arabic: ar);
        } else {
          _say(_listItems(r.items, true, intro: 'لقيت ${r.items.length} أكلة.'),
              _listItems(r.items, false, intro: 'I found ${r.items.length} dishes.'),
              arabic: ar);
        }

      case VoiceIntentType.recommend:
        final prefs = FoodPreferences()..goal = 'meal';
        FreeTextParser(knownCuisines: catalog.cuisines, knownAreas: catalog.areas).applyTo(prefs, raw);
        final result = Recommender(restaurants: catalog.restaurants, items: catalog.items).recommend(prefs, limit: 6);
        final items = result.items.map((e) => e.item).toList();
        setState(() => _items = items);
        if (items.isEmpty) {
          _say('مالقيتش أكلة مناسبة. جرّب تغيّر الميزانية أو نوع الأكل.',
              "I couldn't find a good match. Try a different budget or type of food.",
              arabic: ar);
        } else {
          _say(_listItems(items, true, intro: 'دي أحسن اقتراحات ليك.'),
              _listItems(items, false, intro: 'Here are my best suggestions for you.'),
              arabic: ar);
        }

      case VoiceIntentType.cart:
      case VoiceIntentType.checkout:
        if (cart.isEmpty) {
          _say('سلتك فاضية. قول مثلاً: دوّر على بيتزا.', 'Your cart is empty. Try saying: search for pizza.', arabic: ar);
          break;
        }
        final lines = cart.lines;
        final total = cart.price.total;
        final arList = lines.map((l) => '${l.quantity} ${l.item.name}').join('، ');
        final enList = lines.map((l) => '${l.quantity} ${l.item.name}').join(', ');
        if (intent.type == VoiceIntentType.checkout) {
          _closeThen((n) => n.push(MaterialPageRoute(builder: (_) => const CartPage())),
              ar: 'سلتك فيها $arList. الإجمالي ${VoiceText.price(total, true)}. راجع الطلب ودوس على Checkout.',
              en: 'Your cart has $enList. The total is ${VoiceText.price(total, false)}. Review it and tap Checkout.',
              arabic: ar);
        } else {
          setState(() => _showCartButton = true);
          _say('سلتك فيها $arList. الإجمالي ${VoiceText.price(total, true)}. قول ادفع علشان تكمّل الطلب.',
              'Your cart has $enList. The total is ${VoiceText.price(total, false)}. Say checkout to continue.',
              arabic: ar);
        }

      case VoiceIntentType.orderStatus:
        final uid = AuthService.instance.firebaseUser?.uid;
        if (uid == null) break;
        try {
          final orders = await OrderService.instance.watchForUser(uid).first.timeout(const Duration(seconds: 10));
          final active = orders.where((o) => OrderStatus.isActive(o.status)).toList();
          if (!mounted) return;
          if (active.isEmpty) {
            _say('مفيش طلبات شغّالة دلوقتي.', 'You have no active orders right now.', arabic: ar);
          } else {
            final o = active.first;
            setState(() => _order = o);
            final eta = o.mode == 'delivery' && o.etaMinutes > 0;
            _say(
              '${VoiceText.status(o.status, true, o.mode)}. ${eta ? 'الوقت المتوقع حوالي ${o.etaMinutes} دقيقة. ' : ''}الإجمالي ${VoiceText.price(o.total, true)}.',
              '${VoiceText.status(o.status, false, o.mode)}. ${eta ? 'Estimated time is about ${o.etaMinutes} minutes. ' : ''}The total is ${VoiceText.price(o.total, false)}.',
              arabic: ar,
            );
          }
        } catch (_) {
          if (mounted) _say('مقدرتش أجيب حالة الطلب دلوقتي.', "I couldn't check your order right now.", arabic: ar);
        }

      case VoiceIntentType.readPage:
        final item = VoiceContext.item;
        final rest = VoiceContext.restaurant;
        if (item != null) {
          _say(VoiceText.item(item, true), VoiceText.item(item, false), arabic: ar);
        } else if (rest != null) {
          _say(VoiceText.restaurant(rest, true), VoiceText.restaurant(rest, false), arabic: ar);
        } else if (_items.isNotEmpty) {
          _say(_listItems(_items, true), _listItems(_items, false), arabic: ar);
        } else {
          _say('افتح أكلة أو مطعم وقول "اقرا التفاصيل"، أو قول "دوّر على" وبعدها اسم الأكلة.',
              'Open a meal or a restaurant and say "read the details", or say "search for" and a dish name.',
              arabic: ar);
        }

      case VoiceIntentType.addToCart:
        final item = VoiceContext.item;
        if (item == null) {
          _say('افتح الأكلة الأول، وبعدين قول ضيف للسلة.', 'Open the meal first, then say add to cart.', arabic: ar);
        } else if (!item.available) {
          _say('${item.name} مش متاحة دلوقتي.', '${item.name} is not available right now.', arabic: ar);
        } else {
          cart.add(item);
          setState(() => _showCartButton = true);
          _say('ضفت ${item.name} للسلة. السلة فيها ${cart.count} صنف بإجمالي ${VoiceText.price(cart.price.total, true)}.',
              'Added ${item.name} to your cart. You have ${cart.count} items, total ${VoiceText.price(cart.price.total, false)}.',
              arabic: ar);
        }

      case VoiceIntentType.faq:
        final fee = catalog.restaurants.map((r) => r.deliveryFee).toList()..sort();
        final feeAr = fee.isEmpty ? '' : 'من ${VoiceText.price(fee.first, true)} لـ ${VoiceText.price(fee.last, true)} حسب المطعم';
        final feeEn = fee.isEmpty ? '' : 'between ${VoiceText.price(fee.first, false)} and ${VoiceText.price(fee.last, false)} depending on the restaurant';
        switch (intent.target) {
          case VoiceFaq.deliveryFee:
            _say('مصاريف التوصيل $feeAr، وفيه رسوم خدمة ${VoiceText.price(AppConfig.serviceFee, true)} على كل طلب.',
                'Delivery costs $feeEn, plus a ${VoiceText.price(AppConfig.serviceFee, false)} service fee per order.',
                arabic: ar);
          case VoiceFaq.payment:
            _say('تقدر تدفع كاش أو بالكارت عند الاستلام.', 'You can pay cash or by card when you receive your order.', arabic: ar);
          case VoiceFaq.deliveryTime:
            _say('التوصيل بياخد عادة من ٢٥ لـ ٥٠ دقيقة حسب المطعم، وتقدر تتابع طلبك لايف من صفحة طلباتي.',
                'Delivery usually takes 25 to 50 minutes depending on the restaurant. You can track it live from My orders.',
                arabic: ar);
          case VoiceFaq.cancel:
            _say('تقدر تلغي الطلب من صفحة تتبع الطلب طالما المطعم لسه مابدأش يحضّره.',
                'You can cancel from the order tracking page as long as the restaurant has not started preparing it.',
                arabic: ar);
          default:
            _say('تقدر تكلّم خدمة العملاء على ${AppConfig.supportPhone}، أو تبعت إيميل على ${AppConfig.supportEmail}.',
                'You can call customer service on ${AppConfig.supportPhone}, or email ${AppConfig.supportEmail}.',
                arabic: ar);
        }

      case VoiceIntentType.unknown:
        _say('مفهمتش قصدك. قول مثلاً: دوّر على بيتزا، أو قول مساعدة.', "Sorry, I didn't get that. Try: search for pizza, or say help.",
            arabic: ar);
    }
    _v.done();
  }

  String _listItems(List<FoodItem> items, bool ar, {String intro = ''}) {
    final catalog = CatalogStore.instance;
    final top = items.take(3).map((i) {
      final r = catalog.restaurantById(i.restaurantId);
      return ar
          ? '${i.name}${r != null ? ' من ${r.name}' : ''} بـ ${VoiceText.price(i.price, true)}'
          : '${i.name}${r != null ? ' from ${r.name}' : ''} for ${VoiceText.price(i.price, false)}';
    }).join(ar ? '، ' : '; ');
    final tail = ar ? ' دوس على أي أكلة علشان تفتحها.' : ' Tap any dish to open it.';
    return '${intro.isEmpty ? '' : '$intro '}$top.$tail';
  }

  // ---------------------------------------------------------------- UI

  List<(String, String)> get _examples => _ar
      ? const [
          ('دوّر على بيتزا', 'search'),
          ('اقترح أكلة فراخ بأقل من ٢٠٠', 'recommend'),
          ('طلبي فين', 'status'),
          ('السلة فيها إيه', 'cart'),
          ('افتح طلباتي', 'nav'),
          ('التوصيل بكام', 'faq'),
          ('تقدر تعمل إيه', 'help'),
        ]
      : const [
          ('Search for burger', 'search'),
          ('Suggest a chicken meal under 200', 'recommend'),
          ('Where is my order', 'status'),
          ("What's in my cart", 'cart'),
          ('Open my orders', 'nav'),
          ('How much is delivery', 'faq'),
          ('What can you do', 'help'),
        ];

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.sizeOf(context).height;
    return Directionality(
      textDirection: _ar ? TextDirection.rtl : TextDirection.ltr,
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: height * 0.9),
          child: MaxWidth(
            maxWidth: 640,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              _header(),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                  children: [
                    _micArea(),
                    if (_heard != null) _bubble(_heard!, user: true),
                    if (_reply != null) _bubble(_reply!, user: false),
                    if (_v.error != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Text(_v.error!, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.danger, fontSize: 15)),
                      ),
                    if (!_v.hasVoiceFor(_v.language))
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          _ar
                              ? 'ملحوظة: الجهاز ده مفيهوش صوت عربي، فالردود هتظهر مكتوبة.'
                              : 'Note: this device has no English voice installed, so replies are shown as text.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: AppColors.muted, fontSize: 13),
                        ),
                      ),
                    if (_order != null) _orderCard(_order!),
                    if (_showCartButton)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: OutlinedButton.icon(
                          onPressed: () {
                            Navigator.of(context).pop();
                            appNavigatorKey.currentState?.push(MaterialPageRoute(builder: (_) => const CartPage()));
                          },
                          icon: const Icon(Icons.shopping_bag_outlined),
                          label: Text(_ar ? 'افتح السلة' : 'Open cart'),
                        ),
                      ),
                    for (final r in _restaurants) _restaurantTile(r),
                    for (final i in _items) _itemTile(i),
                    if (_items.isEmpty && _restaurants.isEmpty && _order == null) ...[
                      const SizedBox(height: 16),
                      Text(_ar ? 'جرّب تقول:' : 'Try saying:',
                          style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.muted)),
                      const SizedBox(height: 8),
                      Wrap(spacing: 8, runSpacing: 8, children: [
                        for (final e in _examples)
                          ActionChip(
                            label: Text(e.$1, style: const TextStyle(fontSize: 15)),
                            onPressed: () => _handle(e.$1),
                          ),
                      ]),
                    ],
                  ],
                ),
              ),
              _inputBar(),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _header() => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 8, 4),
        child: Row(children: [
          const Icon(Icons.record_voice_over_rounded, color: AppColors.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(_ar ? 'المساعد الصوتي' : 'Voice assistant',
                style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
          ),
          SegmentedButton<String>(
            showSelectedIcon: false,
            style: const ButtonStyle(visualDensity: VisualDensity.compact),
            segments: const [
              ButtonSegment(value: 'ar', label: Text('عربي')),
              ButtonSegment(value: 'en', label: Text('EN')),
            ],
            selected: {_v.language},
            onSelectionChanged: (s) {
              _v.stopListening();
              _v.setLanguage(s.first);
            },
          ),
          IconButton(
            tooltip: _v.speakReplies ? 'Mute spoken replies' : 'Turn on spoken replies',
            icon: Icon(_v.speakReplies ? Icons.volume_up_rounded : Icons.volume_off_rounded),
            onPressed: _v.toggleSpeakReplies,
          ),
        ]),
      );

  Widget _micArea() {
    final listening = _v.isListening;
    final thinking = _v.state == VoiceState.thinking;
    final level = (_v.soundLevel.clamp(-2, 12) + 2) / 14; // 0..1
    final status = listening
        ? (_ar ? 'بسمعك… اتكلم دلوقتي' : 'Listening… speak now')
        : thinking
            ? (_ar ? 'ثانية واحدة…' : 'One moment…')
            : _v.speaking
                ? (_ar ? 'بتكلم… دوس على الميكروفون علشان تقاطعني' : 'Speaking… tap the mic to interrupt')
                : (_ar ? 'دوس على الميكروفون واتكلم' : 'Tap the microphone and speak');
    return Column(children: [
      const SizedBox(height: 8),
      SizedBox(
        width: 150,
        height: 150,
        child: Stack(alignment: Alignment.center, children: [
          if (listening)
            AnimatedBuilder(
              animation: _pulse,
              builder: (_, __) => Stack(alignment: Alignment.center, children: [
                for (final phase in [0.0, 0.5])
                  Builder(builder: (_) {
                    final t = (_pulse.value + phase) % 1.0;
                    return Container(
                      width: 96 + 54 * t + 10 * level,
                      height: 96 + 54 * t + 10 * level,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.primary.withValues(alpha: 0.28 * (1 - t)),
                      ),
                    );
                  }),
              ]),
            ),
          Semantics(
            button: true,
            label: listening ? 'Stop listening' : 'Start listening',
            child: GestureDetector(
              onTap: _listen,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 96,
                height: 96,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: listening ? AppColors.primary : AppColors.brandDark,
                  boxShadow: [BoxShadow(color: AppColors.primary.withValues(alpha: 0.35), blurRadius: 18, offset: const Offset(0, 6))],
                ),
                child: thinking
                    ? const Padding(
                        padding: EdgeInsets.all(32), child: CircularProgressIndicator(strokeWidth: 3, color: Colors.white))
                    : Icon(listening ? Icons.stop_rounded : Icons.mic_rounded, size: 46, color: Colors.white),
              ),
            ),
          ),
        ]),
      ),
      const SizedBox(height: 4),
      Text(status, textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
      if (listening && _v.transcript.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text('"${_v.transcript}"',
              textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, color: AppColors.muted, fontStyle: FontStyle.italic)),
        ),
      const SizedBox(height: 8),
    ]);
  }

  Widget _bubble(String text, {required bool user}) {
    final rtl = user ? VoiceCommandParser.isArabic(text) : _replyArabic;
    return Align(
      alignment: user ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
      child: Container(
        margin: const EdgeInsets.only(top: 10),
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
        constraints: const BoxConstraints(maxWidth: 520),
        decoration: BoxDecoration(
          color: user ? AppColors.primary : Colors.white,
          borderRadius: BorderRadius.circular(18),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 8, offset: const Offset(0, 2))],
        ),
        child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Flexible(
            child: Text(
              text,
              textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
              style: TextStyle(fontSize: 17, height: 1.45, color: user ? Colors.white : AppColors.ink),
            ),
          ),
          if (!user)
            IconButton(
              tooltip: 'Read again',
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.replay_rounded, size: 20, color: AppColors.primary),
              onPressed: () => _v.speak(text, lang: _replyArabic ? 'ar' : 'en', force: true),
            )
          else
            const SizedBox(width: 8),
        ]),
      ),
    );
  }

  Widget _itemTile(FoodItem i) {
    final r = CatalogStore.instance.restaurantById(i.restaurantId);
    return Card(
      margin: const EdgeInsets.only(top: 10),
      child: ListTile(
        contentPadding: const EdgeInsetsDirectional.fromSTEB(10, 6, 4, 6),
        leading: SmartImage(i.imgUrl, width: 56, height: 56, borderRadius: BorderRadius.circular(12)),
        title: Text(i.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
        subtitle: Text('${r?.name ?? ''} • ${formatMoney(i.price)}', style: const TextStyle(fontSize: 14)),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          IconButton(
            tooltip: 'Read aloud',
            icon: const Icon(Icons.volume_up_rounded, color: AppColors.primary),
            onPressed: () => _v.speak(VoiceText.item(i, _ar), force: true),
          ),
          IconButton.filled(
            tooltip: 'Add to cart',
            onPressed: i.available
                ? () {
                    CartStore.instance.add(i);
                    setState(() => _showCartButton = true);
                    _say('ضفت ${i.name} للسلة.', 'Added ${i.name} to your cart.', arabic: _ar);
                  }
                : null,
            // Explicit white: ListTile's icon colour would otherwise paint it orange-on-orange.
            icon: const Icon(Icons.add_rounded, color: Colors.white),
          ),
        ]),
        onTap: () {
          Navigator.of(context).pop();
          final ctx = appNavigatorKey.currentContext;
          if (ctx != null) openFood(ctx, i);
        },
      ),
    );
  }

  Widget _restaurantTile(Restaurant r) => Card(
        margin: const EdgeInsets.only(top: 10),
        child: ListTile(
          leading: SmartImage(r.imgUrl, width: 56, height: 56, fit: BoxFit.contain, borderRadius: BorderRadius.circular(12)),
          title: Text(r.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          subtitle: Text('${r.cuisines.join(', ')} • ${r.deliveryMinutes} min', style: const TextStyle(fontSize: 14)),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () {
            Navigator.of(context).pop();
            final ctx = appNavigatorKey.currentContext;
            if (ctx != null) openRestaurant(ctx, r);
          },
        ),
      );

  Widget _orderCard(FoodOrder o) => Card(
        margin: const EdgeInsets.only(top: 12),
        child: ListTile(
          leading: const Icon(Icons.delivery_dining_rounded, color: AppColors.primary, size: 32),
          title: Text('#${o.id.substring(0, math.min(6, o.id.length)).toUpperCase()} • ${formatMoney(o.total)}',
              style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text(VoiceText.status(o.status, _ar, o.mode)),
          trailing: TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              appNavigatorKey.currentState?.push(MaterialPageRoute(builder: (_) => OrderTrackingPage(orderId: o.id)));
            },
            child: Text(_ar ? 'تتبع' : 'Track'),
          ),
        ),
      );

  Widget _inputBar() => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
          child: Row(children: [
            Expanded(
              child: TextField(
                controller: _input,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _sendTyped(),
                style: const TextStyle(fontSize: 16),
                decoration: InputDecoration(
                  hintText: _ar ? 'أو اكتب طلبك هنا…' : 'Or type your request…',
                  isDense: true,
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(tooltip: 'Send', onPressed: _sendTyped, icon: const Icon(Icons.send_rounded)),
          ]),
        ),
      );
}
