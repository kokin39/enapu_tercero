/// Modelo de datos para un tercero / visitante.
///
/// Cuando te llegue la hoja 1 con los campos exactos, ajustá esta clase
/// para que coincida con las columnas de tu tabla en Supabase.
class Tercero {
  final String? id;
  final String nombreCompleto;
  final String documento;
  final String empresa;
  final String motivoVisita;
  final bool activo;
  final DateTime? creadoEn;

  Tercero({
    this.id,
    required this.nombreCompleto,
    required this.documento,
    required this.empresa,
    required this.motivoVisita,
    this.activo = true,
    this.creadoEn,
  });

  /// Crea un [Tercero] a partir de un mapa devuelto por Supabase.
  factory Tercero.fromMap(Map<String, dynamic> map) {
    return Tercero(
      id: map['id']?.toString(),
      nombreCompleto: map['nombre_completo'] ?? '',
      documento: map['documento'] ?? '',
      empresa: map['empresa'] ?? '',
      motivoVisita: map['motivo_visita'] ?? '',
      activo: map['activo'] ?? true,
      creadoEn: map['creado_en'] != null
          ? DateTime.tryParse(map['creado_en'].toString())
          : null,
    );
  }

  /// Convierte el [Tercero] a un mapa para insertar/actualizar en Supabase.
  Map<String, dynamic> toMap() {
    return {
      'nombre_completo': nombreCompleto,
      'documento': documento,
      'empresa': empresa,
      'motivo_visita': motivoVisita,
      'activo': activo,
      if (id != null) 'id': id,
      if (creadoEn != null) 'creado_en': creadoEn?.toIso8601String(),
    };
  }

  @override
  String toString() {
    return 'Tercero(id: $id, nombre: $nombreCompleto, documento: $documento)';
  }
}
