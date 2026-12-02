/// Modelo de una empresa / tercera (ej: Standar, DCJ).
class Empresa {
  final String? id;
  final String nombre;
  final bool activo;
  /// Campos adicionales definidos para esta empresa.
  /// Cada item: { 'key': String, 'label': String, 'type': 'text'|'date'|'number' }
  final List<Map<String, dynamic>> campos;

  Empresa({this.id, required this.nombre, this.activo = true, this.campos = const []});

  factory Empresa.fromMap(Map<String, dynamic> map) {
    final raw = map['campos'];
    List<Map<String, dynamic>> campos = const [];
    if (raw is List) {
      campos = raw.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    }
    return Empresa(
      id: map['id']?.toString(),
      nombre: map['nombre'] ?? '',
      activo: map['activo'] ?? true,
      campos: campos,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'nombre': nombre,
      'activo': activo,
      'campos': campos,
      if (id != null) 'id': id,
    };
  }

  @override
  String toString() => 'Empresa(id: $id, nombre: $nombre)';
}
