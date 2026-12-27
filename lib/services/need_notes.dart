class NeedNote {
  const NeedNote({
    required this.need,
    required this.kind,
    this.detail = '',
    required this.text,
    this.source = '',
    this.url = '',
  });

  final String need;
  final String kind;
  final String detail;
  final String text;
  final String source;
  final String url;

  List<String> get foods =>
      kind == 'swap' ? detail.split(' ').where((id) => id.isNotEmpty).toList() : const [];
}

class NeedNotes {
  NeedNotes._();

  static final Map<String, List<NeedNote>> _byNeed = {};

  static bool get ready => _byNeed.isNotEmpty;

  static void parse(String tsv) {
    _byNeed.clear();
    for (final line in tsv.split('\n').skip(1)) {
      final c = line.trimRight().split('\t');
      if (c.length < 4 || c[0].isEmpty) continue;
      (_byNeed[c[0]] ??= []).add(
        NeedNote(
          need: c[0],
          kind: c[1],
          detail: c[2],
          text: c[3],
          source: c.length > 4 ? c[4] : '',
          url: c.length > 5 ? c[5] : '',
        ),
      );
    }
  }

  static List<NeedNote> of(String need) => List.unmodifiable(_byNeed[need] ?? const []);
}
