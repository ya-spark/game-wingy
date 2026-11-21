import 'package:wingy/core/config/app_config.dart';
import 'package:wingy/core/config/products.dart';
import 'package:wingy/core/profile/profile_store.dart';
import 'package:wingy/core/purchase/purchase_service.dart';
import 'package:wingy/core/save/save_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_wingy/wingy.dart';

const _catalog = ProductCatalog([
  ProductDef(
    id: 'remove_ads_all',
    type: ProductType.nonConsumable,
    title: 'Remove Ads',
    description: '',
    grants: 'remove_ads',
  ),
  ProductDef(
    id: 'coins_500',
    type: ProductType.consumable,
    title: 'Coins',
    description: '',
    coins: 500,
  ),
]);

void main() {
  late DateTime now;
  late MemorySaveService saves;

  ProfileStore make({RetentionConfig retention = const RetentionConfig()}) =>
      ProfileStore(saves: saves, retention: retention, clock: () => now);

  setUp(() {
    now = DateTime(2026, 3, 1, 10);
    saves = MemorySaveService();
  });

  test('daily reward: claim once per day, then again next day', () async {
    final p = make();
    await p.init();
    expect(p.dailyRewardAvailable, isTrue);
    expect(await p.claimDailyReward(), 30);
    expect(p.dailyRewardAvailable, isFalse);
    expect(await p.claimDailyReward(), isNull);
    now = now.add(const Duration(days: 1));
    await p.onAppOpened();
    expect(p.dailyRewardAvailable, isTrue);
    expect(await p.claimDailyReward(), 40);
    expect(p.data.coins, 70);
  });

  test('setting the clock back does not allow a second claim', () async {
    final p = make();
    await p.init();
    await p.claimDailyReward();
    now = now.subtract(const Duration(days: 2));
    await p.onAppOpened();
    expect(p.clockTampered, isTrue);
    expect(p.dailyRewardAvailable, isFalse);
    expect(await p.claimDailyReward(), isNull);
  });

  test('clock guard survives an app restart (persisted last seen)', () async {
    var p = make();
    await p.init();
    await p.claimDailyReward();
    now = now.subtract(const Duration(days: 2));
    p = make();
    await p.init();
    expect(p.dailyRewardAvailable, isFalse);
  });

  test('streak grows over consecutive days', () async {
    final p = make();
    await p.init();
    for (var i = 0; i < 3; i++) {
      now = now.add(const Duration(days: 1));
      await p.onAppOpened();
    }
    expect(p.displayStreak, 4);
  });

  test('finishing a game updates stats, best score and challenges', () async {
    final p = make();
    await p.init();
    final unlocked = await p.recordGameFinished(
      const GameSummary(
        score: 60,
        pairsPassed: 30,
        orbs: 5,
        perfectStreak: 7,
        coins: 17,
      ),
    );
    expect(p.data.bestScore, 60);
    expect(p.data.stats.gamesPlayed, 1);
    expect(p.data.stats.totalOrbs, 5);
    expect(
      unlocked.map((a) => a.id),
      containsAll(['ach_first_flight', 'ach_night_owl', 'ach_perfectionist']),
    );
    // run coins plus achievement rewards
    expect(p.data.coins, greaterThan(17));
    expect(p.data.challenges.challenges, hasLength(3));
  });

  test('features can be switched off by config', () async {
    final p = make(
      retention: const RetentionConfig(
        dailyReward: false,
        streaks: false,
        dailyChallenges: false,
        achievements: false,
      ),
    );
    await p.init();
    expect(p.dailyRewardAvailable, isFalse);
    expect(await p.claimDailyReward(), isNull);
    expect(p.challenges, isEmpty);
    final unlocked = await p.recordGameFinished(
      const GameSummary(score: 5, pairsPassed: 2),
    );
    expect(unlocked, isEmpty);
  });

  test('palette start persists and advances at game over', () async {
    final p = make();
    await p.init();
    expect(p.data.paletteStart, 0);
    // Score 45 ends on the third palette (midnight); the next run starts after it.
    await p.recordGameFinished(const GameSummary(score: 45));
    expect(p.data.paletteStart, 3);
    final again = make();
    await again.init();
    expect(again.data.paletteStart, 3);
    await again.recordGameFinished(const GameSummary(score: 0));
    expect(again.data.paletteStart, 4);
  });

  test('remove-ads purchase sets the flag; restore is idempotent', () async {
    final p = make();
    await p.init();
    const u = PurchaseUpdate('remove_ads_all', PurchaseStatus.purchased);
    await p.deliverPurchase(u, _catalog);
    await p.deliverPurchase(u, _catalog);
    expect(p.data.adsRemoved, isTrue);
  });

  test(
    'a restore of the retired remove_ads id still counts as owned',
    () async {
      final p = make();
      await p.init();
      await p.deliverPurchase(
        const PurchaseUpdate('remove_ads', PurchaseStatus.restored),
        _catalog,
      );
      expect(p.data.adsRemoved, isTrue);
    },
  );

  group('flyer skins', () {
    test('buying deducts the price, owns and equips the skin', () async {
      final p = make();
      await p.init();
      await p.addCoins(1000);
      expect(await p.buySkin('butterfly'), isTrue);
      expect(p.data.coins, 700);
      expect(p.ownsSkin('butterfly'), isTrue);
      expect(p.equippedSkin, 'butterfly');
      expect(await p.buySkin('butterfly'), isFalse); // already owned
      expect(p.data.coins, 700);
    });

    test('not enough coins is refused', () async {
      final p = make();
      await p.init();
      await p.addCoins(299);
      expect(await p.buySkin('butterfly'), isFalse);
      expect(p.data.coins, 299);
      expect(p.ownsSkin('butterfly'), isFalse);
      expect(await p.buySkin('nope'), isFalse);
    });

    test('owned skins can be equipped, unowned cannot; persists', () async {
      final p = make();
      await p.init();
      await p.addCoins(2000);
      await p.buySkin('firefly');
      expect(await p.equipSkin('moth'), isTrue);
      expect(p.equippedSkin, 'moth');
      expect(await p.equipSkin('star_sprite'), isFalse);
      await p.equipSkin('firefly');
      final again = make();
      await again.init();
      expect(again.equippedSkin, 'firefly');
      expect(again.ownsSkin('firefly'), isTrue);
      expect(again.ownsSkin('moth'), isTrue);
    });
  });

  test('consumable is granted once per purchase id', () async {
    final p = make();
    await p.init();
    const u = PurchaseUpdate(
      'coins_500',
      PurchaseStatus.purchased,
      purchaseId: 'order-1',
    );
    await p.deliverPurchase(u, _catalog);
    await p.deliverPurchase(u, _catalog); // replay
    expect(p.data.coins, 500);
    await p.deliverPurchase(
      const PurchaseUpdate(
        'coins_500',
        PurchaseStatus.purchased,
        purchaseId: 'order-2',
      ),
      _catalog,
    );
    expect(p.data.coins, 1000);
  });

  test('canceled purchases grant nothing', () async {
    final p = make();
    await p.init();
    await p.deliverPurchase(
      const PurchaseUpdate('remove_ads_all', PurchaseStatus.canceled),
      _catalog,
    );
    expect(p.data.adsRemoved, isFalse);
  });

  test('spendCoins refuses to go negative', () async {
    final p = make();
    await p.init();
    await p.addCoins(10);
    expect(await p.spendCoins(11), isFalse);
    expect(await p.spendCoins(10), isTrue);
    expect(p.data.coins, 0);
  });

  test('state is persisted after changes', () async {
    final p = make();
    await p.init();
    await p.addCoins(5);
    expect(saves.data.coins, 5);
  });

  test('7-day reward cycle: coins, Dash Refills and a streak freeze', () async {
    final p = make();
    await p.init();
    const coins = [30, 40, 50, 0, 70, 0, 150];
    for (var d = 0; d < 7; d++) {
      expect(await p.claimDailyReward(), coins[d], reason: 'day ${d + 1}');
      now = now.add(const Duration(days: 1));
      await p.onAppOpened();
    }
    expect(p.data.coins, 340 + 150); // plus the Daily Devotee reward
    expect(p.dashRefills, 2);
    expect(p.data.streak.freezes, greaterThanOrEqualTo(1));
  });

  test('Dash Refill: buy with 40 coins, consume, no stock', () async {
    final p = make();
    await p.init();
    expect(await p.buyDashRefillWithCoins(), isFalse);
    await p.addCoins(100);
    expect(await p.buyDashRefillWithCoins(), isTrue);
    expect(p.data.coins, 60);
    expect(p.dashRefills, 1);
    expect(await p.consumeDashRefill(), isTrue);
    expect(await p.consumeDashRefill(), isFalse);
  });

  test('ad refills are capped at 3 per day and reset the next day', () async {
    final p = make();
    await p.init();
    for (var i = 0; i < 3; i++) {
      expect(await p.grantAdDashRefill(), isTrue);
    }
    expect(p.adRefillsLeft, 0);
    expect(await p.grantAdDashRefill(), isFalse);
    expect(p.dashRefills, 3);
    now = now.add(const Duration(days: 1));
    await p.onAppOpened();
    expect(p.adRefillsLeft, 3);
    expect(await p.grantAdDashRefill(), isTrue);
  });

  test('streak freeze costs 100 coins and is capped', () async {
    final p = make();
    await p.init();
    expect(await p.buyStreakFreeze(), isFalse);
    await p.addCoins(500);
    expect(await p.buyStreakFreeze(), isTrue);
    expect(await p.buyStreakFreeze(), isTrue);
    expect(await p.buyStreakFreeze(), isFalse);
    expect(p.data.streak.freezes, 2);
    expect(p.data.coins, 300);
  });
}
