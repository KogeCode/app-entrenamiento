import 'package:cloud_firestore/cloud_firestore.dart';

/// Convierte los tipos de Firestore (Timestamp) a tipos que entienden los
/// `fromJson` de `entrenamiento_core`. Recorre mapas y listas anidados.
Object? fromFirestore(Object? value) => switch (value) {
  Timestamp t => t.toDate(),
  Map m => {for (final e in m.entries) e.key as String: fromFirestore(e.value)},
  List l => [for (final item in l) fromFirestore(item)],
  _ => value,
};

Map<String, Object?> docData(DocumentSnapshot<Map<String, dynamic>> snap) =>
    fromFirestore(snap.data() ?? const {}) as Map<String, Object?>;
