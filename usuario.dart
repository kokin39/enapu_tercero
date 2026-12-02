/// Modelo de un usuario / persona autorizada de una empresa.
class Usuario {
  final String? id;
  final String empresaId;
  final String nombreCompleto;
  final String documento;
  final bool activo;
  final DateTime? creadoEn;
  final String? cargo;
  final String? licencia;
  final String? muelle;
  final String? nave;
  /// Placa del vehículo. Si tiene valor -> también aparece en "Ingreso por Placa".
  final String? placa;
  final String? modelo;
  final String? color;
  final DateTime? permisoHasta;
  final DateTime? permisoDesde;
  final DateTime? vigenciaPbip;
  final DateTime? vigenciaSegurPort;

  Usuario({
    this.id,
    required this.empresaId,
    required this.nombreCompleto,
    required this.documento,
    this.activo = true,
    this.creadoEn,
    this.cargo,
    this.licencia,
    this.muelle,
    this.nave,
    this.placa,
    this.modelo,
    this.color,
    this.permisoHasta,
    this.permisoDesde,
    this.vigenciaPbip,
    this.vigenciaSegurPort,
  });

  factory Usuario.fromMap(Map<String, dynamic> map) {
    return Usuario(
      id: map['id']?.toString(),
      empresaId: map['empresa_id']?.toString() ?? '',
      nombreCompleto: map['nombre_completo'] ?? '',
      documento: map['documento'] ?? '',
      activo: map['activo'] ?? true,
      creadoEn: map['creado_en'] != null
          ? DateTime.tryParse(map['creado_en'].toString())
          : null,
      cargo: map['cargo'],
      licencia: map['licencia'],
      muelle: map['muelle'],
      nave: map['nave'],
      placa: _normalizarPlaca(map['placa']),
      modelo: map['modelo'],
      color: map['color'],
      permisoHasta: map['permiso_hasta'] != null
          ? DateTime.tryParse(map['permiso_hasta'].toString())
          : null,
      permisoDesde: map['permiso_desde'] != null
          ? DateTime.tryParse(map['permiso_desde'].toString())
          : null,
      vigenciaPbip: map['vigencia_pbip'] != null
          ? DateTime.tryParse(map['vigencia_pbip'].toString())
          : null,
      vigenciaSegurPort: map['vigencia_segur_port'] != null
          ? DateTime.tryParse(map['vigencia_segur_port'].toString())
          : null,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'empresa_id': empresaId,
      'nombre_completo': nombreCompleto,
      'documento': documento,
      'activo': activo,
      if (cargo != null) 'cargo': cargo,
      if (licencia != null) 'licencia': licencia,
      if (muelle != null) 'muelle': muelle,
      if (nave != null && nave!.trim().isNotEmpty) 'nave': nave!.trim(),
      if (placa != null && placa!.trim().isNotEmpty) 'placa': Usuario.normalizarPlaca(placa),
      if (modelo != null && modelo!.trim().isNotEmpty) 'modelo': modelo!.trim(),
      if (color != null && color!.trim().isNotEmpty) 'color': color!.trim(),
      if (permisoDesde != null) 'permiso_desde': permisoDesde!.toIso8601String().split('T').first,
      if (permisoHasta != null) 'permiso_hasta': permisoHasta!.toIso8601String().split('T').first,
      if (vigenciaPbip != null) 'vigencia_pbip': vigenciaPbip!.toIso8601String().split('T').first,
      if (vigenciaSegurPort != null) 'vigencia_segur_port': vigenciaSegurPort!.toIso8601String().split('T').first,
      if (id != null) 'id': id,
    };
  }

  /// Mapa para insertar un nuevo registro en Supabase (sin `id`).
  Map<String, dynamic> toInsertMap() {
    final m = toMap();
    m.remove('id');
    return m;
  }

  /// Mapa para actualizar un registro existente en Supabase.
  /// Incluye los campos opcionales con `null` para poder limpiarlos.
  Map<String, dynamic> toUpdateMap() {
    return {
      'nombre_completo': nombreCompleto,
      'documento': documento,
      'activo': activo,
      'cargo': cargo,
      'licencia': licencia,
      'muelle': muelle,
      'nave': (nave != null && nave!.trim().isNotEmpty) ? nave!.trim() : null,
      'placa': (placa != null && placa!.trim().isNotEmpty) ? Usuario.normalizarPlaca(placa) : null,
      'modelo': (modelo != null && modelo!.trim().isNotEmpty) ? modelo!.trim() : null,
      'color': (color != null && color!.trim().isNotEmpty) ? color!.trim() : null,
      'permiso_desde': permisoDesde?.toIso8601String().split('T').first,
      'permiso_hasta': permisoHasta?.toIso8601String().split('T').first,
      'vigencia_pbip': vigenciaPbip?.toIso8601String().split('T').first,
      'vigencia_segur_port': vigenciaSegurPort?.toIso8601String().split('T').first,
    };
  }

  /// Indica si el usuario está vigente según su estado y permiso hasta.
  bool get vigente {
    if (!activo) return false;
    final hoy = DateTime.now();
    final hoyDate = DateTime(hoy.year, hoy.month, hoy.day);
    if (permisoHasta != null) {
      final fin = DateTime(permisoHasta!.year, permisoHasta!.month, permisoHasta!.day);
      if (fin.isBefore(hoyDate)) return false;
    }
    if (permisoDesde != null) {
      final desde = DateTime(permisoDesde!.year, permisoDesde!.month, permisoDesde!.day);
      if (desde.isAfter(hoyDate)) return false;
    }
    return true;
  }

  /// Indica si la vigencia del PBIP sigue vigente según su fecha de vigencia.
  bool get vigentePbip {
    if (vigenciaPbip == null) return true;
    final hoy = DateTime.now();
    final hoyDate = DateTime(hoy.year, hoy.month, hoy.day);
    final vigenciaDate = DateTime(vigenciaPbip!.year, vigenciaPbip!.month, vigenciaPbip!.day);
    return !vigenciaDate.isBefore(hoyDate);
  }

  /// Indica si la vigencia de Seguridad Portuera sigue vigente según su fecha de vigencia.
  bool get vigenteSegurPort {
    if (vigenciaSegurPort == null) return true;
    final hoy = DateTime.now();
    final hoyDate = DateTime(hoy.year, hoy.month, hoy.day);
    final vigenciaDate = DateTime(vigenciaSegurPort!.year, vigenciaSegurPort!.month, vigenciaSegurPort!.day);
    return !vigenciaDate.isBefore(hoyDate);
  }

  /// Indica si el registro es un ingreso por placa (vehículo) o por puerta (personal).
  bool get esVehiculo => (placa ?? '').trim().isNotEmpty;

  /// Días restantes para el permiso (null si no hay fecha).
  int? get diasPermisoRestantes {
    if (permisoHasta == null) return null;
    final hoy = DateTime.now();
    final hoyDate = DateTime(hoy.year, hoy.month, hoy.day);
    final fin = DateTime(permisoHasta!.year, permisoHasta!.month, permisoHasta!.day);
    return fin.difference(hoyDate).inDays;
  }

  /// Indica si el permiso vence en los próximos 30 días.
  bool get permisoPorVencer {
    final d = diasPermisoRestantes;
    return d != null && d >= 0 && d <= 30;
  }

  /// Indica si el PBIP vence en los próximos 30 días.
  bool get pbipPorVencer {
    if (vigenciaPbip == null) return false;
    final hoy = DateTime.now();
    final hoyDate = DateTime(hoy.year, hoy.month, hoy.day);
    final fin = DateTime(vigenciaPbip!.year, vigenciaPbip!.month, vigenciaPbip!.day);
    final d = fin.difference(hoyDate).inDays;
    return d >= 0 && d <= 30;
  }

  /// Indica si la Seg. Portuaria vence en los próximos 30 días.
  bool get segPortPorVencer {
    if (vigenciaSegurPort == null) return false;
    final hoy = DateTime.now();
    final hoyDate = DateTime(hoy.year, hoy.month, hoy.day);
    final fin = DateTime(vigenciaSegurPort!.year, vigenciaSegurPort!.month, vigenciaSegurPort!.day);
    final d = fin.difference(hoyDate).inDays;
    return d >= 0 && d <= 30;
  }

  /// Formatea una fecha como dd-MM-yyyy.
  static String fmtFecha(DateTime? d) {
    if (d == null) return 'N/A';
    return '${d.day.toString().padLeft(2, '0')}-${d.month.toString().padLeft(2, '0')}-${d.year}';
  }

  /// Normaliza una placa: mayúsculas, sin espacios y con guión entre
  /// letras y números (ej. "bmc 921" / "BMC921" -> "BMC-921").
  static String? _normalizarPlaca(dynamic valor) {
    if (valor == null) return null;
    var p = valor.toString().trim().toUpperCase();
    if (p.isEmpty) return null;
    // Elimina cualquier carácter que no sea letra, número o guión
    // (espacios normales, espacios no separables, etc.).
    p = p.replaceAll(RegExp(r'[^A-Z0-9-]'), '');
    final m = RegExp(r'^([A-Z]+)(\d+)$').firstMatch(p);
    if (m != null) p = '${m.group(1)}-${m.group(2)}';
    return p;
  }

  static String normalizarPlaca(String? valor) {
    return _normalizarPlaca(valor) ?? '';
  }

  @override
  String toString() => 'Usuario(id: $id, nombre: $nombreCompleto, documento: $documento)';
}
