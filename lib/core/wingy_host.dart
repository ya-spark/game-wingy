import 'dart:typed_data';

import 'package:game_wingy/wingy.dart';

import 'ads/ad_service.dart';
import 'analytics/analytics_service.dart';
import 'leaderboard/leaderboard_service.dart';
import 'services.dart';
import 'share/share_service.dart';

/// What the Wingy game asks of this app, backed by this app's own services (shop, coins, Remove
/// Ads, ads, share, leaderboard, analytics). Provided above the game by `WingyServicesScope`.
class WingyServicesAdapter implements WingyServices {
  WingyServicesAdapter(this._s);
  final Services _s;

  @override
  WingyConfig get config => _Config(_s);
  @override
  WingyProfileStore get profile => _s.profile;
  @override
  WingyAds get ads => _Ads(_s.ads);
  @override
  WingyLeaderboard get leaderboard => _Leaderboard(_s.leaderboard);
  @override
  WingyAnalytics get analytics => _Analytics(_s.analytics);
  @override
  WingyShare get share => _Share(_s.share);

  @override
  bool get inRun => _s.inRun;
  @override
  set inRun(bool v) => _s.inRun = v;

  @override
  Future<bool> rewarded(WingyAdPlacement placement) =>
      _s.rewarded(AdPlacement.values.byName(placement.name));
}

class _Config implements WingyConfig {
  _Config(this._s);
  final Services _s;
  @override
  String get displayName => _s.config.displayName;
  @override
  String get leaderboardHighScore => _s.config.playGames.leaderboardHighScore;
}

class _Ads implements WingyAds {
  _Ads(this._a);
  final AdService _a;
  @override
  Future<bool> showRewarded(WingyAdPlacement placement) =>
      _a.showRewarded(AdPlacement.values.byName(placement.name));
  @override
  Future<void> maybeShowInterstitialAfterGameOver() async {
    await _a.maybeShowInterstitialAfterGameOver();
  }
}

class _Leaderboard implements WingyLeaderboard {
  _Leaderboard(this._l);
  final LeaderboardService _l;
  @override
  Future<void> submitScore(String leaderboardId, int score) =>
      _l.submitScore(leaderboardId, score);
  @override
  Future<void> unlockAchievement(String achievementId) =>
      _l.unlockAchievement(achievementId);
}

class _Analytics implements WingyAnalytics {
  _Analytics(this._a);
  final AnalyticsService _a;
  @override
  void logEvent(String name, [Map<String, Object?> params = const {}]) =>
      _a.logEvent(name, params);
}

class _Share implements WingyShare {
  _Share(this._s);
  final ShareService _s;
  @override
  Future<void> shareScore({required int score, Uint8List? image}) =>
      _s.shareScore(score: score, image: image);
}
