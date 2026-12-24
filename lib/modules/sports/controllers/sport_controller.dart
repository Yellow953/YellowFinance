import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:get/get.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/mixins/auth_scoped_controller.dart';
import '../../../core/services/sync_service.dart';
import '../../../core/utils/app_snackbar.dart';
import '../../../data/models/sport_record_model.dart';
import '../../auth/controllers/auth_controller.dart';

/// Manages the sports records list and add-record form state.
class SportController extends GetxController with AuthScopedController {
  final RxList<SportRecordModel> records = <SportRecordModel>[].obs;
  final RxBool isLoading = false.obs;
  final RxBool isSaving = false.obs;
  final RxBool showAllUsers = false.obs;

  /// Month currently displayed. Defaults to current month.
  final Rx<DateTime> selectedMonth =
      DateTime(DateTime.now().year, DateTime.now().month).obs;

  /// Category filter: 'All' or a specific category name.
  final RxString filterCategory = 'All'.obs;

  // Cached computed values — recomputed only when inputs change
  final Rx<List<SportRecordModel>> _filteredRecords =
      Rx<List<SportRecordModel>>([]);
  final Rx<List<({DateTime date, List<SportRecordModel> records})>>
      _filteredByDay =
      Rx<List<({DateTime date, List<SportRecordModel> records})>>([]);

  final RxInt streakDays = 0.obs;

  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _sub;

  @override
  void onInit() {
    super.onInit();
    // Streak only depends on own records — skip recomputing it on filter/month changes.
    ever(records, (List<SportRecordModel> list) {
      _recompute();
      _computeStreak();
      // Keep the global sync indicator in step with what's actually unsynced.
      _sync.reportPending('sports', list.where((r) => r.pendingSync).length);
    });
    ever(selectedMonth, (_) => _recompute());
    ever(filterCategory, (_) => _recompute());
    ever(showAllUsers, (_) {
      _sub?.cancel();
      records.clear();
      _subscribe();
    });
    bindToAuth();
  }

  @override
  void onUserBound(String uid) => _subscribe();

  @override
  void onUserUnbound() {
    _sub?.cancel();
    _sub = null;
    records.clear();
    // The global leaderboard is shared, but the toggle is a per-session view
    // choice — the next account starts on its own records.
    showAllUsers.value = false;
    filterCategory.value = 'All';
    streakDays.value = 0;
    isLoading.value = false;
    _sync.reportPending('sports', 0);
  }

  String? get _uid => boundUid;

  SyncService get _sync => Get.find<SyncService>();

  String get _displayName =>
      Get.find<AuthController>().user.value?.displayName ?? '';

  CollectionReference<Map<String, dynamic>> _col(String uid) =>
      FirebaseFirestore.instance
          .collection(AppConstants.colUsers)
          .doc(uid)
          .collection(AppConstants.colSports);

  CollectionReference<Map<String, dynamic>> get _allSportsCol =>
      FirebaseFirestore.instance.collection(AppConstants.colAllSports);

  // ── Stream ────────────────────────────────────────────────────────────────

  void _subscribe() {
    final uid = _uid;
    if (uid == null) return;
    isLoading.value = true;

    final Query<Map<String, dynamic>> query = showAllUsers.value
        ? _allSportsCol.orderBy('date', descending: true).limit(500)
        : _col(uid).orderBy('date', descending: true).limit(200);

    // includeMetadataChanges: pendingSync reads hasPendingWrites, and a server
    // acknowledgement changes only that metadata. Without it the stream never
    // re-emits on ack and the "Syncing…" banner sticks.
    _sub = query.snapshots(includeMetadataChanges: true).listen(
      (snap) {
        records.assignAll(snap.docs.map(SportRecordModel.fromFirestore));
        isLoading.value = false;
      },
      onError: (_) {
        AppSnackbar.error('Could not load records.');
        isLoading.value = false;
      },
    );
  }

  // ── Recompute cache ───────────────────────────────────────────────────────

  void _recompute() {
    final m = selectedMonth.value;
    final cat = filterCategory.value;

    final filtered = records.where((r) {
      final inMonth = r.date.year == m.year && r.date.month == m.month;
      final inCat = cat == 'All' || r.category == cat;
      return inMonth && inCat;
    }).toList();
    _filteredRecords.value = filtered;

    // Group by day
    final grouped = <String, List<SportRecordModel>>{};
    for (final r in filtered) {
      final key =
          '${r.date.year}-${r.date.month.toString().padLeft(2, '0')}-${r.date.day.toString().padLeft(2, '0')}';
      (grouped[key] ??= []).add(r);
    }
    _filteredByDay.value = grouped.entries.map((e) {
      final parts = e.key.split('-');
      return (
        date: DateTime(
            int.parse(parts[0]), int.parse(parts[1]), int.parse(parts[2])),
        records: e.value
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt)),
      );
    }).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
  }

  void _computeStreak() {
    final uid = _uid;
    // Always compute streak from own records only
    final ownRecords = uid == null
        ? <SportRecordModel>[]
        : records.where((r) => !showAllUsers.value || r.userId == uid).toList();

    final dates = ownRecords
        .map((r) => DateTime(r.date.year, r.date.month, r.date.day))
        .toSet()
        .toList()
      ..sort((a, b) => b.compareTo(a));

    if (dates.isEmpty) {
      streakDays.value = 0;
      return;
    }

    final today = DateTime.now();
    final todayOnly = DateTime(today.year, today.month, today.day);
    final yesterdayOnly = todayOnly.subtract(const Duration(days: 1));

    // Streak is only active if exercised today or yesterday
    if (dates.first != todayOnly && dates.first != yesterdayOnly) {
      streakDays.value = 0;
      return;
    }

    int streak = 1;
    for (var i = 1; i < dates.length; i++) {
      final expected = dates[i - 1].subtract(const Duration(days: 1));
      if (dates[i] == expected) {
        streak++;
      } else {
        break;
      }
    }
    streakDays.value = streak;
  }

  // ── Public getters reading cached Rx values ───────────────────────────────

  List<SportRecordModel> get filteredRecords => _filteredRecords.value;

  List<({DateTime date, List<SportRecordModel> records})> get filteredByDay =>
      _filteredByDay.value;

  // ── Month navigation ──────────────────────────────────────────────────────

  void previousMonth() {
    final m = selectedMonth.value;
    selectedMonth.value = DateTime(m.year, m.month - 1);
    filterCategory.value = 'All';
  }

  void nextMonth() {
    final m = selectedMonth.value;
    final next = DateTime(m.year, m.month + 1);
    final now = DateTime.now();
    if (!next.isAfter(DateTime(now.year, now.month))) {
      selectedMonth.value = next;
      filterCategory.value = 'All';
    }
  }

  bool get canGoToNextMonth {
    final now = DateTime.now();
    final next =
        DateTime(selectedMonth.value.year, selectedMonth.value.month + 1);
    return !next.isAfter(DateTime(now.year, now.month));
  }

  /// Returns to this month's own records, as a new visit shows them.
  void resetView() {
    final now = DateTime.now();
    showAllUsers.value = false;
    selectedMonth.value = DateTime(now.year, now.month);
    filterCategory.value = 'All';
  }

  // ── Toggle ────────────────────────────────────────────────────────────────

  void toggleAllUsers() => showAllUsers.value = !showAllUsers.value;

  bool isOwnRecord(SportRecordModel record) {
    final uid = _uid;
    if (uid == null) return false;
    return !showAllUsers.value || record.userId == uid;
  }

  // ── CRUD ──────────────────────────────────────────────────────────────────

  Future<bool> addRecord({
    required DateTime date,
    required String category,
    required String description,
  }) async {
    final uid = _uid;
    if (uid == null) return false;
    if (description.trim().isEmpty && category.isEmpty) return false;

    isSaving.value = true;
    try {
      final ref = _col(uid).doc();
      final record = SportRecordModel(
        id: ref.id,
        date: DateTime(date.year, date.month, date.day),
        category: category,
        description: description.trim(),
        createdAt: DateTime.now(),
        userId: uid,
        userName: _displayName,
        pendingSync: true,
      );
      // Optimistically insert; the stream echoes it back (with pendingSync
      // cleared) once the server acknowledges.
      records.insert(0, record);

      // The personal and global copies go out as one batch, so offline they
      // queue and later replay atomically — the two can't drift apart.
      final batch = FirebaseFirestore.instance.batch();
      batch.set(ref, record.toFirestore());
      batch.set(
        _allSportsCol.doc(ref.id),
        record.toAllSportsFirestore(uid: uid, displayName: _displayName),
      );

      AppSnackbar.savedAfterForm('Record added');
      _sync.enqueue(
        batch.commit,
        label: 'sport record',
        onError: () => records.removeWhere((r) => r.id == ref.id),
      );
      return true;
    } catch (_) {
      AppSnackbar.error('Could not save record.');
      return false;
    } finally {
      isSaving.value = false;
    }
  }

  Future<void> deleteRecord(String id) async {
    final uid = _uid;
    if (uid == null) return;
    final idx = records.indexWhere((r) => r.id == id);
    if (idx == -1) return;
    final removed = records[idx];
    records.removeAt(idx);

    final batch = FirebaseFirestore.instance.batch();
    batch.delete(_col(uid).doc(id));
    batch.delete(_allSportsCol.doc(id));
    _sync.enqueue(
      batch.commit,
      label: 'sport record',
      isDelete: true,
      onError: () => records.insert(idx.clamp(0, records.length), removed),
    );
  }
}
