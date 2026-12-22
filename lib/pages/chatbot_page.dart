import 'package:flutter/material.dart';

import '../app/config.dart';
import '../app/theme.dart';
import '../logic/recommender.dart';
import '../models/restaurant.dart';
import '../services/auth_service.dart';
import '../services/catalog_store.dart';
import '../widgets/common.dart';
import '../widgets/food_widgets.dart';
import '../widgets/voice_assistant.dart';
import 'shell_page.dart';

enum _Step { goal, cuisine, craving, budget, restrictions, mode, area, results }

class _Choice {
  final String id;
  final String label;
  final IconData? icon;
  const _Choice(this.id, this.label, [this.icon]);
}

class _Msg {
  final bool fromBot;
  final String text;
  final RecommendationResult? result;
  final bool showRestaurants;
  _Msg.bot(this.text, {this.result, this.showRestaurants = false}) : fromBot = true;
  _Msg.user(this.text)
      : fromBot = false,
        result = null,
        showRestaurants = false;
}

/// Friendly guided assistant that recommends dishes or restaurants.
class ChatbotPage extends StatefulWidget {
  final bool embedded;
  const ChatbotPage({super.key, this.embedded = false});

  @override
  State<ChatbotPage> createState() => _ChatbotPageState();
}

class _ChatbotPageState extends State<ChatbotPage> {
  final _messages = <_Msg>[];
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final Set<String> _multi = {};
  FoodPreferences _prefs = FoodPreferences();
  _Step _step = _Step.goal;
  bool _typing = false;
  int _limit = 6;

  CatalogStore get _catalog => CatalogStore.instance;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  int _session = 0;

  Future<void> _start() async {
    final session = ++_session;
    setState(() {
      _messages.clear();
      _prefs = FoodPreferences();
      _multi.clear();
      _limit = 6;
      _step = _Step.goal;
    });
    final name = AuthService.instance.user?.firstName ?? '';
    await _say("Ahlan${name.isNotEmpty ? ' $name' : ''}! 👋 I'm the ${AppConfig.appName} Assistant. "
        "Answer a few quick questions and I'll find food you'll love. You can also just type something like "
        "\"spicy chicken under 200, delivery to Zamalek\".");
    if (session == _session) await _ask(_Step.goal);
  }

  // ---------------- Conversation engine ----------------

  Future<void> _say(String text, {RecommendationResult? result, bool restaurants = false}) async {
    final session = _session;
    setState(() => _typing = true);
    _scrollDown();
    await Future.delayed(Duration(milliseconds: 350 + (text.length * 4).clamp(0, 500)));
    if (!mounted || session != _session) return;
    setState(() {
      _typing = false;
      _messages.add(_Msg.bot(text, result: result, showRestaurants: restaurants));
    });
    _scrollDown();
  }

  void _scrollDown() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent + 200, duration: const Duration(milliseconds: 350), curve: Curves.easeOut);
      }
    });
  }

  String _question(_Step s) => switch (s) {
        _Step.goal => 'What are you looking for today?',
        _Step.cuisine => 'Which cuisines are you in the mood for? Pick as many as you like.',
        _Step.craving => 'Anything specific you\'re craving?',
        _Step.budget => 'What\'s your budget per dish?',
        _Step.restrictions => 'Any dietary restrictions or allergies I should know about?',
        _Step.mode => 'Delivery, takeaway or dining in?',
        _Step.area => _prefs.mode == ServiceMode.delivery
            ? 'Where should we deliver?'
            : _prefs.mode == ServiceMode.dineIn
                ? 'Which area would you like to dine in?'
                : 'Which area is convenient for pickup?',
        _Step.results => '',
      };

  bool _isMulti(_Step s) => s == _Step.cuisine || s == _Step.craving || s == _Step.restrictions;

  List<_Choice> _choices(_Step s) {
    switch (s) {
      case _Step.goal:
        return const [
          _Choice('meal', 'A specific meal', Icons.lunch_dining_rounded),
          _Choice('restaurant', 'Restaurant ideas', Icons.storefront_rounded),
          _Choice('surprise', 'Surprise me!', Icons.auto_awesome_rounded),
        ];
      case _Step.cuisine:
        return [for (final c in _catalog.cuisines) _Choice(c, c)];
      case _Step.craving:
        return const [
          _Choice('chicken', 'Chicken 🍗'),
          _Choice('beef', 'Meat 🥩'),
          _Choice('seafood', 'Seafood 🦐'),
          _Choice('vegetarian', 'Veggie 🥗'),
          _Choice('spicy', 'Spicy 🌶️'),
          _Choice('light', 'Something light'),
          _Choice('sweet', 'Something sweet 🍰'),
          _Choice('drink', 'A drink 🥤'),
        ];
      case _Step.budget:
        return const [
          _Choice('100', 'Up to EGP 100'),
          _Choice('200', 'Up to EGP 200'),
          _Choice('400', 'Up to EGP 400'),
          _Choice('any', 'No limit'),
        ];
      case _Step.restrictions:
        return [for (final e in Restriction.labels.entries) _Choice(e.key, e.value)];
      case _Step.mode:
        return const [
          _Choice(ServiceMode.delivery, 'Delivery', Icons.delivery_dining_rounded),
          _Choice(ServiceMode.takeaway, 'Takeaway', Icons.shopping_bag_outlined),
          _Choice(ServiceMode.dineIn, 'Dine-in', Icons.table_restaurant_outlined),
        ];
      case _Step.area:
        final mine = AuthService.instance.user?.area ?? '';
        final areas = _prefs.mode == ServiceMode.delivery
            ? _catalog.areas
            : (_catalog.restaurants.map((r) => r.area).where((a) => a.isNotEmpty).toSet().toList()..sort());
        return [
          if (mine.isNotEmpty && areas.contains(mine)) _Choice(mine, 'My area ($mine)', Icons.home_rounded),
          for (final a in areas)
            if (a != mine) _Choice(a, a),
          const _Choice('any', 'Anywhere', Icons.public_rounded),
        ];
      case _Step.results:
        return const [
          _Choice('more', 'Show more', Icons.expand_more_rounded),
          _Choice('switch', 'Switch meals / restaurants', Icons.swap_horiz_rounded),
          _Choice('browse', 'Browse the full menu', Icons.restaurant_menu_rounded),
          _Choice('restart', 'Start over', Icons.refresh_rounded),
        ];
    }
  }

  bool _answered(_Step s) => switch (s) {
        _Step.goal => _prefs.goal != null,
        _Step.cuisine => _prefs.cuisines.isNotEmpty,
        _Step.craving => _prefs.cravings.isNotEmpty,
        _Step.budget => _prefs.budget != null,
        _Step.restrictions => _prefs.restrictions.isNotEmpty,
        _Step.mode => _prefs.mode != null,
        _Step.area => _prefs.area != null,
        _Step.results => false,
      };

  _Step _nextStep(_Step from) {
    const order = _Step.values;
    for (var i = order.indexOf(from) + 1; i < order.length; i++) {
      final s = order[i];
      if (s == _Step.results) return s;
      if (_prefs.goal == 'surprise' && (s == _Step.cuisine || s == _Step.craving)) continue;
      if (_prefs.goal == 'restaurant' && s == _Step.craving) continue;
      if (_answered(s)) continue;
      return s;
    }
    return _Step.results;
  }

  Future<void> _ask(_Step s) async {
    setState(() {
      _step = s;
      _multi.clear();
    });
    if (s == _Step.results) {
      await _showResults();
      return;
    }
    await _say(_question(s));
  }

  Future<void> _answer(_Step s, List<String> ids, String userText) async {
    setState(() => _messages.add(_Msg.user(userText)));
    _scrollDown();
    switch (s) {
      case _Step.goal:
        _prefs.goal = ids.first;
        await _say(switch (ids.first) {
          'meal' => 'Great, let\'s find you the perfect dish! 😋',
          'restaurant' => 'Nice — I\'ll suggest restaurants that suit you.',
          _ => 'I love surprises! Just a few essentials first.',
        });
      case _Step.cuisine:
        _prefs.cuisines = ids.where((i) => i != 'any').toSet();
      case _Step.craving:
        _prefs.cravings = ids.where((i) => i != 'any').toSet();
      case _Step.budget:
        _prefs.budget = ids.first == 'any' ? null : double.tryParse(ids.first);
      case _Step.restrictions:
        _prefs.restrictions = ids.where((i) => i != 'none').toSet();
        if (_prefs.restrictions.isNotEmpty) await _say('Got it — I\'ll only show dishes that fit. ✅');
      case _Step.mode:
        _prefs.mode = ids.first;
      case _Step.area:
        _prefs.area = ids.first == 'any' ? null : ids.first;
      case _Step.results:
        await _handleResultAction(ids.first);
        return;
    }
    // Mark "skipped" multi steps as answered so we don't ask again.
    await _ask(_nextStepAfterAnswer(s));
  }

  _Step _nextStepAfterAnswer(_Step s) {
    const order = _Step.values;
    for (var i = order.indexOf(s) + 1; i < order.length; i++) {
      final st = order[i];
      if (st == _Step.results) return st;
      if (_prefs.goal == 'surprise' && (st == _Step.cuisine || st == _Step.craving)) continue;
      if (_prefs.goal == 'restaurant' && st == _Step.craving) continue;
      if (_answered(st) && st != _Step.restrictions) continue;
      if (st == _Step.restrictions && _prefs.restrictions.isNotEmpty) continue;
      return st;
    }
    return _Step.results;
  }

  Future<void> _handleResultAction(String id) async {
    switch (id) {
      case 'more':
        _limit += 6;
        await _showResults(more: true);
      case 'switch':
        _prefs.goal = _prefs.goal == 'restaurant' ? 'meal' : 'restaurant';
        await _showResults();
      case 'browse':
        if (widget.embedded) {
          ShellPage.switchTab(context, 0);
        } else {
          Navigator.of(context).popUntil((r) => r.isFirst);
        }
      case 'restart':
        _start();
    }
  }

  Future<void> _showResults({bool more = false}) async {
    setState(() => _step = _Step.results);
    final engine = Recommender(restaurants: _catalog.restaurants, items: _catalog.items);
    final result = engine.recommend(_prefs, limit: _limit);
    final wantsRestaurants = _prefs.goal == 'restaurant';
    if (result.isEmpty) {
      await _say("I couldn't find anything that fits all of that 😔. Your dietary restrictions are the tightest filter — "
          "try a different area or service option, or tap \"Start over\".");
      return;
    }
    final summary = _summary();
    final relaxedNote = result.relaxed.isEmpty
        ? ''
        : '\n\nNo exact match, so I loosened ${result.relaxed.join(', ')}.';
    await _say(
      more
          ? 'Here are more options:'
          : wantsRestaurants
              ? 'Based on $summary, these restaurants are a great fit 🍽️$relaxedNote'
              : 'Based on $summary, here\'s what I recommend 😋$relaxedNote',
      result: result,
      restaurants: wantsRestaurants,
    );
    await _say('Tap a card to see details or add it to your cart. Want to keep exploring?');
  }

  String _summary() {
    final parts = <String>[
      if (_prefs.cuisines.isNotEmpty) _prefs.cuisines.join(' / '),
      if (_prefs.cravings.isNotEmpty) _prefs.cravings.join(', '),
      if (_prefs.budget != null) 'up to ${formatMoney(_prefs.budget!)}',
      if (_prefs.restrictions.isNotEmpty) _prefs.restrictions.map((r) => Restriction.labels[r]!.toLowerCase()).join(', '),
      if (_prefs.mode != null) ServiceMode.label(_prefs.mode!).toLowerCase(),
      if (_prefs.area != null) 'in ${_prefs.area}',
    ];
    return parts.isEmpty ? 'what\'s popular right now' : parts.join(' · ');
  }

  Future<void> _sendText() async {
    final text = _input.text.trim();
    if (text.isEmpty || _typing) return;
    _input.clear();
    final lower = text.toLowerCase();
    if (RegExp(r'^(restart|start over|reset|من الاول|ابدأ من جديد)').hasMatch(lower)) {
      _start();
      return;
    }
    setState(() => _messages.add(_Msg.user(text)));
    _scrollDown();

    // Free-text answers for the current step.
    if (_step == _Step.goal) {
      if (RegExp(r'restaurant|مطعم|place').hasMatch(lower)) _prefs.goal = 'restaurant';
      if (RegExp(r'surprise|anything|اي حاجة|أي حاجة').hasMatch(lower)) _prefs.goal = 'surprise';
    }
    if (_step == _Step.restrictions && RegExp(r'^(no|none|nothing|لا|مفيش|no restrictions)\b').hasMatch(lower)) {
      _prefs.restrictions = {};
      await _ask(_nextStepAfterAnswer(_Step.restrictions));
      return;
    }
    if (_step == _Step.area && RegExp(r'anywhere|any|اي مكان|أي مكان').hasMatch(lower)) {
      _prefs.area = null;
      await _ask(_Step.results);
      return;
    }

    final parser = FreeTextParser(knownCuisines: _catalog.cuisines, knownAreas: _catalog.areas);
    final found = parser.applyTo(_prefs, text);
    _prefs.goal ??= 'meal';

    if (found.isEmpty && _step != _Step.goal) {
      await _say("Sorry, I didn't quite get that 🤔. You can tap one of the options below, or type things like "
          "\"pizza\", \"under 150\", \"no nuts\", \"delivery\" or an area name.");
      return;
    }
    if (found.isNotEmpty) {
      await _say('Noted: ${_summary()} 👍');
    }
    if (_step == _Step.results) {
      await _showResults();
    } else {
      await _ask(_nextStep(_Step.goal));
    }
  }

  // ---------------- UI ----------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: !widget.embedded,
        titleSpacing: widget.embedded ? 20 : 0,
        title: Row(children: [
          Container(
            width: 40,
            height: 40,
            decoration: const BoxDecoration(gradient: AppColors.brandGradient, shape: BoxShape.circle),
            child: const Icon(Icons.smart_toy_rounded, color: Colors.white, size: 22),
          ),
          const SizedBox(width: 10),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Tawsila Assistant', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            Row(children: [
              Container(width: 8, height: 8, decoration: const BoxDecoration(color: AppColors.success, shape: BoxShape.circle)),
              const SizedBox(width: 5),
              Text(_typing ? 'typing…' : 'Online', style: const TextStyle(fontSize: 12, color: AppColors.muted, fontWeight: FontWeight.w500)),
            ]),
          ]),
        ]),
        actions: [
          const VoiceMicButton(),
          IconButton(tooltip: 'Start over', onPressed: () => _start(), icon: const Icon(Icons.refresh_rounded)),
          const CartIconButton(),
        ],
      ),
      body: Column(children: [
        Expanded(
          child: ListView.builder(
            controller: _scroll,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            itemCount: _messages.length + (_typing ? 1 : 0),
            itemBuilder: (context, i) {
              if (i == _messages.length) return const _TypingBubble();
              final m = _messages[i];
              return MaxWidth(maxWidth: 820, child: _Bubble(msg: m));
            },
          ),
        ),
        if (!_typing) MaxWidth(maxWidth: 820, child: _quickReplies()),
        SafeArea(
          top: false,
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 8, 10, 10),
            color: AppColors.background,
            child: MaxWidth(
              maxWidth: 820,
              child: Row(children: [
                Expanded(
                  child: TextField(
                    controller: _input,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _sendText(),
                    decoration: InputDecoration(
                      hintText: 'Type a message…',
                      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(30), borderSide: BorderSide.none),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(30), borderSide: BorderSide.none),
                      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(30), borderSide: const BorderSide(color: AppColors.primary)),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Material(
                  color: AppColors.primary,
                  shape: const CircleBorder(),
                  child: IconButton(
                    tooltip: 'Send',
                    onPressed: _sendText,
                    icon: const Icon(Icons.send_rounded, color: Colors.white),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ]),
    );
  }

  Widget _quickReplies() {
    final choices = _choices(_step);
    if (choices.isEmpty) return const SizedBox.shrink();
    final multi = _isMulti(_step);
    return FadeInUp(
      key: ValueKey('qr-$_step-${_messages.length}'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 150),
            child: SingleChildScrollView(
              child: Wrap(spacing: 8, runSpacing: 8, children: [
                for (final c in choices)
                  multi
                      ? FilterChip(
                          avatar: c.icon == null ? null : Icon(c.icon, size: 18),
                          label: Text(c.label),
                          selected: _multi.contains(c.id),
                          selectedColor: AppColors.primary.withValues(alpha: 0.16),
                          checkmarkColor: AppColors.primary,
                          onSelected: (v) => setState(() => v ? _multi.add(c.id) : _multi.remove(c.id)),
                        )
                      : ActionChip(
                          avatar: c.icon == null ? null : Icon(c.icon, size: 18, color: AppColors.primary),
                          label: Text(c.label),
                          onPressed: () => _answer(_step, [c.id], c.label),
                        ),
              ]),
            ),
          ),
          if (multi) ...[
            const SizedBox(height: 8),
            Row(children: [
              TextButton(
                onPressed: () => _answer(_step, [_step == _Step.restrictions ? 'none' : 'any'],
                    _step == _Step.restrictions ? 'No restrictions' : 'No preference'),
                child: Text(_step == _Step.restrictions ? 'None' : 'No preference'),
              ),
              const Spacer(),
              FilledButton.icon(
                onPressed: _multi.isEmpty
                    ? null
                    : () => _answer(_step, _multi.toList(), choices.where((c) => _multi.contains(c.id)).map((c) => c.label).join(', ')),
                icon: const Icon(Icons.check_rounded),
                label: Text('Done${_multi.isEmpty ? '' : ' (${_multi.length})'}'),
              ),
            ]),
          ],
        ]),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  final _Msg msg;
  const _Bubble({required this.msg});

  @override
  Widget build(BuildContext context) {
    final bot = msg.fromBot;
    final bubble = Container(
      constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.78),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: bot ? Colors.white : null,
        gradient: bot ? null : AppColors.brandGradient,
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(18),
          topRight: const Radius.circular(18),
          bottomLeft: Radius.circular(bot ? 4 : 18),
          bottomRight: Radius.circular(bot ? 18 : 4),
        ),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 8, offset: const Offset(0, 2))],
      ),
      child: Text(msg.text, style: TextStyle(color: bot ? AppColors.ink : Colors.white, height: 1.4, fontSize: 14.5)),
    );
    return FadeInUp(
      offset: 10,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Column(crossAxisAlignment: bot ? CrossAxisAlignment.start : CrossAxisAlignment.end, children: [
          bubble,
          if (msg.result != null) ...[
            const SizedBox(height: 10),
            SizedBox(
              height: msg.showRestaurants ? 210 : 290,
              child: msg.showRestaurants
                  ? ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        for (final (i, r) in msg.result!.restaurants.indexed)
                          FadeInUp(delay: FadeInUp.stagger(i, stepMs: 80), child: _RestaurantRecCard(rec: r)),
                      ],
                    )
                  : ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        for (final (i, r) in msg.result!.items.indexed)
                          FadeInUp(delay: FadeInUp.stagger(i, stepMs: 80), child: _ItemRecCard(rec: r)),
                      ],
                    ),
            ),
          ],
        ]),
      ),
    );
  }
}

class _ItemRecCard extends StatelessWidget {
  final ItemRecommendation rec;
  const _ItemRecCard({required this.rec});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 12),
      child: SizedBox(
        width: 200,
        child: Pressable(
          onTap: () => openFood(context, rec.item),
          child: Ink(
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SmartImage(rec.item.imgUrl, height: 120, width: 200, borderRadius: const BorderRadius.vertical(top: Radius.circular(16))),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(rec.item.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text(rec.restaurant.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                  const SizedBox(height: 4),
                  Text(rec.reasons.take(2).join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.success, fontSize: 11.5, fontWeight: FontWeight.w600)),
                ]),
              ),
              const Spacer(),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 8, 10),
                child: Row(children: [
                  Expanded(child: Text(formatMoney(rec.item.price), style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700))),
                  FilledButton(
                    style: FilledButton.styleFrom(minimumSize: const Size(0, 34), padding: const EdgeInsets.symmetric(horizontal: 12)),
                    onPressed: () => addToCartWithFeedback(context, rec.item),
                    child: const Text('Add'),
                  ),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _RestaurantRecCard extends StatelessWidget {
  final RestaurantRecommendation rec;
  const _RestaurantRecCard({required this.rec});

  @override
  Widget build(BuildContext context) {
    final r = rec.restaurant;
    return Padding(
      padding: const EdgeInsets.only(right: 12),
      child: SizedBox(
        width: 220,
        child: Pressable(
          onTap: () => openRestaurant(context, r),
          child: Ink(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                SmartImage(r.imgUrl, width: 52, height: 52, fit: BoxFit.contain, borderRadius: BorderRadius.circular(12)),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(r.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                    Text(r.area, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                  ]),
                ),
              ]),
              const SizedBox(height: 10),
              Text(r.cuisines.join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5)),
              const SizedBox(height: 4),
              Text(rec.reasons.join(' · '), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.success, fontSize: 12, fontWeight: FontWeight.w600)),
              const Spacer(),
              Row(children: [
                Expanded(child: Text('From ${formatMoney(rec.fromPrice)}', style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700))),
                const Text('Menu ›', style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700)),
              ]),
            ]),
          ),
        ),
      ),
    );
  }
}

class _TypingBubble extends StatefulWidget {
  const _TypingBubble();

  @override
  State<_TypingBubble> createState() => _TypingBubbleState();
}

class _TypingBubbleState extends State<_TypingBubble> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 5),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(18),
            topRight: Radius.circular(18),
            bottomRight: Radius.circular(18),
            bottomLeft: Radius.circular(4),
          ),
        ),
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, __) => Row(mainAxisSize: MainAxisSize.min, children: [
            for (var i = 0; i < 3; i++)
              Transform.translate(
                offset: Offset(0, -4 * (1 - ((_c.value * 3 - i).abs().clamp(0.0, 1.0)))),
                child: Container(
                  width: 8,
                  height: 8,
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  decoration: BoxDecoration(color: AppColors.muted.withValues(alpha: 0.7), shape: BoxShape.circle),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}
