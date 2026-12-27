part of 'fit_state.dart';

mixin NeedsState on FitCore {
  static const _noteKey = 'needs';
  static const foodNeedsKey = 'foodNeeds';

  final Set<String> _foodNeeds = {};
  final Set<String> _privateNeeds = {};
  final Map<String, MoveNote> _moveNotes = {};
  bool _foodNeedsKept = false;
  bool showStreaks = true;
  bool backupHadFoodNeeds = true;

  Set<String> get needs => Set.unmodifiable({..._foodNeeds, ..._privateNeeds});

  static bool _travels(String id) => kNeedById[id]?.isFood ?? false;

  static bool _isPrivate(String id) => !(kNeedById[id]?.isFood ?? true);

  void setNeed(String id, bool on) {
    final food = _travels(id) || _foodNeeds.contains(id);
    final home = food ? _foodNeeds : _privateNeeds;
    final changed = on ? home.add(id) : home.remove(id);
    if (!changed) return;
    if (!on) {
      for (final n in kNeeds) {
        if (n.parent == id) (n.isFood ? _foodNeeds : _privateNeeds).remove(n.id);
      }
    }
    if (food) {
      _foodNeedsKept = true;
      _persist();
    } else {
      _savePrivateNeeds();
    }
    _needsMoved();
  }

  void clearNeeds() {
    if (_foodNeeds.isNotEmpty) _foodNeedsKept = true;
    _foodNeeds.clear();
    _privateNeeds.clear();
    _savePrivateNeeds();
    _persist();
    _needsMoved();
  }

  void _needsMoved() {
    _moveNotes.clear();
    _refreshWidgets();
    notifyListeners();
  }

  void _savePrivateNeeds() =>
      Store.instance.setNote(_noteKey, jsonEncode({'v': 1, 'on': _privateNeeds.toList()..sort()}));

  static List<String> _idsIn(Object? raw) => [
    if (raw case {'on': final List ids})
      for (final id in ids)
        if (id is String && id.isNotEmpty) id,
  ];

  void _loadNeeds(Map<String, dynamic> data) {
    _privateNeeds
      ..clear()
      ..addAll(_idsIn(Store.instance.tryParse(Store.instance.note(_noteKey) ?? '')));
    _moveNotes.clear();
    _foodNeedsKept = data[foodNeedsKey] is Map;
    _foodNeeds
      ..clear()
      ..addAll(_idsIn(data[foodNeedsKey]).where((id) => !_isPrivate(id)));
  }

  void _takeFoodNeeds(Map<String, dynamic> data, {required bool replace}) {
    final raw = data[foodNeedsKey];
    if (raw is! Map) return;
    _foodNeedsKept = true;
    if (replace) _foodNeeds.clear();
    _foodNeeds.addAll(_idsIn(raw).where((id) => !_isPrivate(id)));
    _moveNotes.clear();
  }

  void _forgetNeeds() {
    _foodNeeds.clear();
    _privateNeeds.clear();
    _moveNotes.clear();
    _foodNeedsKept = false;
    _savePrivateNeeds();
  }

  Map<String, dynamic>? get _foodNeedsJson =>
      _foodNeeds.isEmpty && !_foodNeedsKept ? null : {'v': 1, 'on': _foodNeeds.toList()..sort()};

  List<Need> get _activeNeeds => activeNeeds(needs);

  bool get hasFoodNeeds => _activeNeeds.any((n) => n.isFood);

  bool get checksFood => _activeNeeds.any(hasFoodRules);

  bool get hasBodyNeeds => _activeNeeds.any((n) => !n.isFood && hasMoveRules(n));

  MoveNote moveNote(String exerciseId) =>
      _moveNotes[exerciseId] ??= moveNoteFor(needs, kExerciseTraits[exerciseId]);

  bool _canPick(Exercise e) => !picksPaused && moveNote(e.id).fit != MoveFit.avoid;

  int _fitRank(Exercise e) => moveRank(moveNote(e.id).fit);

  List<Exercise> _byFit(Iterable<Exercise> list) {
    final seats = [for (final (i, e) in list.indexed) (ex: e, rank: _fitRank(e), seat: i)]
      ..sort((a, b) => a.rank == b.rank ? a.seat.compareTo(b.seat) : a.rank.compareTo(b.rank));
    return [for (final s in seats) s.ex];
  }

  List<FoodHit> foodHits(Iterable<String> foodIds) =>
      mergeFoodHits([for (final id in foodIds) foodHitsFor(needs, id, FoodLibrary.tagsOf(id))]);

  bool get picksPaused => _activeNeeds.any((n) => n.noAutoPicks);

  List<NeedNote> needNotesFor(String need) => NeedNotes.of(need);

  void setShowStreaks(bool v) {
    if (showStreaks == v) return;
    showStreaks = v;
    _persist();
    _refreshWidgets();
    notifyListeners();
  }
}
