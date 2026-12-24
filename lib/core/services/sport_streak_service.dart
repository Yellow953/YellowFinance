import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'user_prefs.dart';

/// Whether the sport streak is tracked for the signed-in account.
///
/// Off by default: tracking means Home keeps a Firestore listener on the sports
/// records, which is only worth its reads during a challenge.
class SportStreakService extends GetxService {
  static const _prefEnabled = 'sport_streak_enabled';

  final RxBool enabled = false.obs;

  /// Loads the persisted choice. Register with `Get.putAsync`.
  Future<SportStreakService> init() async {
    await reload();
    return this;
  }

  /// Re-reads the bound account's choice. Signed out reads as off.
  Future<void> reload() async {
    final key = UserPrefs.keyFor(_prefEnabled);
    if (key == null) {
      enabled.value = false;
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    enabled.value = prefs.getBool(key) ?? false;
  }

  /// Turns streak tracking on or off and persists the choice.
  Future<void> setEnabled(bool value) async {
    final key = UserPrefs.keyFor(_prefEnabled);
    if (key == null) return;
    enabled.value = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(key, value);
  }
}
