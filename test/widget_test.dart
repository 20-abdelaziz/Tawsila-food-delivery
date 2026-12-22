import 'package:flutter_test/flutter_test.dart';
import 'package:food_delivery/data/seed_data.dart';
import 'package:food_delivery/logic/pricing.dart';
import 'package:food_delivery/logic/recommender.dart';
import 'package:food_delivery/logic/voice_commands.dart';
import 'package:food_delivery/models/order.dart';
import 'package:food_delivery/models/voucher.dart';

void main() {
  final restaurants = {for (final r in seedRestaurants) r.id: r};

  group('Seed catalog', () {
    test('has the original 10 restaurants and 70 dishes with valid links', () {
      expect(seedRestaurants.length, 10);
      expect(seedItems.length, 70);
      for (final i in seedItems) {
        expect(restaurants.containsKey(i.restaurantId), isTrue, reason: i.id);
        expect(i.price, greaterThan(0));
        expect(i.imgUrl.contains('&amp;'), isFalse, reason: 'HTML entity in ${i.id}');
      }
      expect(seedItems.map((i) => i.id).toSet().length, 70, reason: 'ids are unique');
    });
  });

  group('Pricing', () {
    test('subtotal, delivery per restaurant, service fee and total', () {
      final p = computePrice(
        lines: const [
          PriceLine(unitPrice: 155, quantity: 2, restaurantId: 'r1'), // 310
          PriceLine(unitPrice: 80, quantity: 1, restaurantId: 'r1'), // 80
          PriceLine(unitPrice: 42, quantity: 3, restaurantId: 'r2'), // 126
        ],
        restaurants: restaurants,
        mode: 'delivery',
      );
      expect(p.subtotal, 516);
      expect(p.deliveryFee, 20 + 12); // r1 + r2, each once
      expect(p.serviceFee, 5);
      expect(p.discount, 0);
      expect(p.total, 553);
    });

    test('no delivery fee for takeaway', () {
      final p = computePrice(
        lines: const [PriceLine(unitPrice: 100, quantity: 1, restaurantId: 'r1')],
        restaurants: restaurants,
        mode: 'takeaway',
      );
      expect(p.deliveryFee, 0);
      expect(p.total, 105);
    });

    test('empty cart is zero', () {
      expect(computePrice(lines: const [], restaurants: restaurants, mode: 'delivery').total, 0);
    });

    test('voucher percent, cap and minimum order', () {
      const v = Voucher(code: 'WELCOME20', percent: 20, maxDiscount: 100, minOrder: 150);
      expect(v.discountFor(100), 0); // below minimum
      expect(v.whyNotApplicable(100), isNotNull);
      expect(v.discountFor(200), 40);
      expect(v.discountFor(1000), 100); // capped
      final p = computePrice(
        lines: const [PriceLine(unitPrice: 250, quantity: 1, restaurantId: 'r2')],
        restaurants: restaurants,
        mode: 'delivery',
        voucher: v,
      );
      expect(p.discount, 50);
      expect(p.total, 250 + 12 + 5 - 50);
    });

    test('inactive or expired vouchers give no discount', () {
      expect(const Voucher(code: 'X', percent: 10, active: false).discountFor(500), 0);
      expect(Voucher(code: 'Y', percent: 10, expiresAt: DateTime(2000)).discountFor(500), 0);
    });

    test('decimal amounts are rounded to 2 places', () {
      final p = computePrice(
        lines: const [PriceLine(unitPrice: 10.1, quantity: 3, restaurantId: 'r1')],
        restaurants: restaurants,
        mode: 'takeaway',
      );
      expect(p.subtotal, 30.3);
      expect(p.total, 35.3);
    });
  });

  group('Order status flow', () {
    test('delivery goes through on the way; takeaway does not', () {
      expect(OrderStatus.next('ready', 'delivery'), 'on_the_way');
      expect(OrderStatus.next('ready', 'takeaway'), 'delivered');
      expect(OrderStatus.next('delivered', 'delivery'), isNull);
    });
  });

  group('Recommender', () {
    final engine = Recommender(restaurants: seedRestaurants, items: seedItems);

    test('respects allergies, budget and diet', () {
      final p = FoodPreferences()
        ..goal = 'meal'
        ..budget = 150
        ..restrictions = {Restriction.vegetarian, Restriction.noGluten};
      final r = engine.recommend(p, limit: 50);
      expect(r.items, isNotEmpty);
      for (final rec in r.items) {
        expect(rec.item.price, lessThanOrEqualTo(150));
        expect(rec.item.has('gluten'), isFalse);
        expect(rec.item.has('vegetarian') || rec.item.has('vegan'), isTrue);
      }
    });

    test('cuisine + craving + delivery area', () {
      final p = FoodPreferences()
        ..goal = 'meal'
        ..cuisines = {'Pizza & Italian'}
        ..cravings = {'chicken'}
        ..mode = 'delivery'
        ..area = 'Heliopolis';
      final r = engine.recommend(p);
      expect(r.items, isNotEmpty);
      expect(r.relaxed, isEmpty);
      for (final rec in r.items) {
        expect(rec.restaurant.cuisines, contains('Pizza & Italian'));
        expect(rec.item.has('chicken'), isTrue);
        expect(rec.restaurant.deliversTo('Heliopolis'), isTrue);
      }
    });

    test('restaurant recommendations for dine-in respect location', () {
      final p = FoodPreferences()
        ..goal = 'restaurant'
        ..mode = 'dine_in'
        ..area = 'Downtown';
      final r = engine.recommend(p);
      expect(r.restaurants, isNotEmpty);
      for (final rec in r.restaurants) {
        expect(rec.restaurant.area, 'Downtown');
        expect(rec.restaurant.offers('dine_in'), isTrue);
      }
    });

    test('relaxes soft preferences but never allergies', () {
      final p = FoodPreferences()
        ..goal = 'meal'
        ..cuisines = {'Desserts & Bakery'}
        ..cravings = {'seafood'}
        ..restrictions = {Restriction.noNuts};
      final r = engine.recommend(p);
      expect(r.relaxed, isNotEmpty);
      for (final rec in r.items) {
        expect(rec.item.has('nuts'), isFalse);
      }
    });

    test('free text parsing (English and Arabic)', () {
      final parser = FreeTextParser(
        knownCuisines: seedRestaurants.expand((r) => r.cuisines).toSet().toList(),
        knownAreas: const ['Zamalek', 'Heliopolis'],
      );
      final p = FoodPreferences();
      parser.applyTo(p, 'spicy chicken under 200, delivery to Zamalek, no nuts please');
      expect(p.cravings, containsAll(['chicken', 'spicy']));
      expect(p.budget, 200);
      expect(p.mode, 'delivery');
      expect(p.area, 'Zamalek');
      expect(p.restrictions, contains(Restriction.noNuts));

      final q = FoodPreferences();
      parser.applyTo(q, 'عايز بيتزا فراخ');
      expect(q.cuisines, contains('Pizza & Italian'));
      expect(q.cravings, contains('chicken'));
    });
  });

  group('Voice commands', () {
    const p = VoiceCommandParser();
    VoiceIntent parse(String t) => p.parse(t);

    test('navigation in Arabic and English', () {
      expect(parse('افتح طلباتي').target, VoiceTarget.orders);
      expect(parse('روح على المفضلة').target, VoiceTarget.favorites);
      expect(parse('Open my orders').type, VoiceIntentType.navigate);
      expect(parse('go to my account').target, VoiceTarget.account);
      expect(parse('ارجع').target, VoiceTarget.back);
      expect(parse('الكوبونات').target, VoiceTarget.vouchers);
    });

    test('search, recommendations and Arabic food words', () {
      final s = parse('دور على بيتزا');
      expect(s.type, VoiceIntentType.search);
      expect(s.arabic, isTrue);
      expect(VoiceCommandParser.searchTerms(s.query!), contains('pizza'));
      expect(parse('search for burger').query, 'burger');
      expect(parse('عايز فراخ بأقل من ٢٠٠').type, VoiceIntentType.recommend);
      expect(parse('suggest something spicy').type, VoiceIntentType.recommend);
      expect(parse('كشري').type, VoiceIntentType.search);
    });

    test('cart, order status, reading, adding and FAQs', () {
      expect(parse('السلة فيها ايه').type, VoiceIntentType.cart);
      expect(parse('ضيف للسلة').type, VoiceIntentType.addToCart);
      expect(parse('add to cart').type, VoiceIntentType.addToCart);
      expect(parse('طلبي فين').type, VoiceIntentType.orderStatus);
      expect(parse('where is my order?').type, VoiceIntentType.orderStatus);
      expect(parse('اقرأ التفاصيل').type, VoiceIntentType.readPage);
      expect(parse('التوصيل بكام').target, VoiceFaq.deliveryFee);
      expect(parse('How can I pay?').target, VoiceFaq.payment);
      expect(parse('تقدر تعمل ايه').type, VoiceIntentType.help);
      expect(parse('اسكت').type, VoiceIntentType.stop);
    });

    test('voice search finds dishes in the catalog', () {
      final r = VoiceCommandParser.search('بيتزا', items: seedItems, restaurants: seedRestaurants);
      expect(r.items, isNotEmpty);
      expect(r.items.first.name.toLowerCase(), contains('pizza'));
      final none = VoiceCommandParser.search('zzzz', items: seedItems, restaurants: seedRestaurants);
      expect(none.items, isEmpty);
    });
  });
}
