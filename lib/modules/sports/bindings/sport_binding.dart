import 'package:get/get.dart';
import '../controllers/sport_controller.dart';

/// Injects dependencies for the Sports module.
class SportBinding extends Bindings {
  @override
  void dependencies() {
    // Permanent: records load once, so later visits show them at once.
    if (!Get.isRegistered<SportController>()) {
      Get.put(SportController(), permanent: true);
    }
  }
}
