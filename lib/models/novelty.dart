/// Una novedad / detalle / observación de un TUC.
///
/// Al cargarla se compara con las ya registradas de ese mismo TUC y NO se
/// permiten repetidas (igual o muy parecida). [isRepeat] / [firstId] solo
/// quedan en las novedades viejas cargadas antes de este control.
class Novelty {
  final String id;
  final String tucId;
  final DateTime date;
  final String detail;
  final String surveyor;
  final String location;
  final bool isRepeat; // true = VIEJO (ya estaba registrado)
  final String? firstId; // novedad original a la que repite
  final String? createdBy;
  final DateTime createdAt;
  final String? updatedBy;
  final DateTime? updatedAt;

  Novelty({
    required this.id,
    required this.tucId,
    required this.date,
    required this.detail,
    required this.surveyor,
    required this.location,
    this.isRepeat = false,
    this.firstId,
    this.createdBy,
    DateTime? createdAt,
    this.updatedBy,
    this.updatedAt,
  }) : createdAt = createdAt ?? DateTime.now();

  Map<String, dynamic> toMap() => {
        'id': id,
        'tuc_id': tucId,
        'date': date.toIso8601String(),
        'detail': detail,
        'surveyor': surveyor,
        'location': location,
        'is_repeat': isRepeat ? 1 : 0,
        'first_id': firstId,
        'created_by': createdBy,
        'created_at': createdAt.toIso8601String(),
        'updated_by': updatedBy,
        'updated_at': updatedAt?.toIso8601String(),
      };

  factory Novelty.fromMap(Map<String, dynamic> map) => Novelty(
        id: map['id'] as String,
        tucId: map['tuc_id'] as String,
        date: DateTime.parse(map['date'] as String),
        detail: map['detail'] as String,
        surveyor: (map['surveyor'] as String?) ?? '',
        location: (map['location'] as String?) ?? '',
        isRepeat: (map['is_repeat'] as int? ?? 0) == 1,
        firstId: map['first_id'] as String?,
        createdBy: map['created_by'] as String?,
        createdAt: DateTime.tryParse(map['created_at'] as String? ?? '') ??
            DateTime.now(),
        updatedBy: map['updated_by'] as String?,
        updatedAt: DateTime.tryParse(map['updated_at'] as String? ?? ''),
      );
}

/// Decide si un detalle es NUEVO o VIEJO comparándolo con los ya
/// registrados del mismo TUC (sin importar mayúsculas, tildes ni
/// signos de puntuación).
class NoveltyMatcher {
  NoveltyMatcher._();

  static const String _from = 'áàäâéèëêíìïîóòöôúùüûñ';
  static const String _to = 'aaaaeeeeiiiioooouuuun';

  static String normalize(String text) {
    final sb = StringBuffer();
    for (final rune in text.toLowerCase().runes) {
      final ch = String.fromCharCode(rune);
      final i = _from.indexOf(ch);
      sb.write(i >= 0 ? _to[i] : ch);
    }
    return sb
        .toString()
        .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static bool isSimilar(String a, String b) {
    final na = normalize(a);
    final nb = normalize(b);
    if (na.isEmpty || nb.isEmpty) return false;
    if (na == nb) return true;

    final short = na.length <= nb.length ? na : nb;
    final long = na.length <= nb.length ? nb : na;
    if (short.length >= 10 && long.contains(short)) return true;

    final ta = na.split(' ').where((t) => t.length > 2).toSet();
    final tb = nb.split(' ').where((t) => t.length > 2).toSet();
    if (ta.isEmpty || tb.isEmpty) return false;
    final inter = ta.intersection(tb).length;
    final union = ta.union(tb).length;
    return union > 0 && inter / union >= 0.75;
  }

  /// Devuelve la novedad ya registrada más antigua que coincide con
  /// [text], o null si es un detalle NUEVO. [existing] puede venir en
  /// cualquier orden. [excludeId] y [before] sirven al editar.
  static Novelty? findSimilar(
    String text,
    List<Novelty> existing, {
    String? excludeId,
    DateTime? before,
  }) {
    final candidates = existing
        .where((n) => n.id != excludeId)
        .where((n) => before == null || n.createdAt.isBefore(before))
        .toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    for (final n in candidates) {
      if (isSimilar(text, n.detail)) return n;
    }
    return null;
  }

  /// Devuelve la novedad ya cargada que repite a [text], o null si se
  /// puede guardar. Al editar ([editing]) se compara contra todas las
  /// demás, y si el detalle no cambió no se considera repetido.
  static Novelty? findDuplicate(
    String text,
    List<Novelty> existing, {
    Novelty? editing,
  }) {
    if (editing != null && normalize(editing.detail) == normalize(text)) {
      return null;
    }
    return findSimilar(text, existing, excludeId: editing?.id);
  }
}
