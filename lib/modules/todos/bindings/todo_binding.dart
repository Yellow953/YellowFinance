import 'package:get/get.dart';
import '../controllers/todo_controller.dart';

/// Injects dependencies for the Todos module.
class TodoBinding extends Bindings {
  @override
  void dependencies() {
    // Permanent: closing this controller cancels every task reminder, so it
    // must not be disposed with a screen. Sign-out is handled by the
    // controller's own auth binding.
    if (!Get.isRegistered<TodoController>()) {
      Get.put(TodoController(), permanent: true);
    }
  }
}
