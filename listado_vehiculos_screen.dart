import 'dart:io';
import 'package:excel/excel.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../services/supabase_service.dart';
import '../models/empresa.dart';
import '../models/usuario.dart';
import '../theme/animaciones.dart';
import 'agregar_usuario_screen.dart';

/// Pantalla 3b: Listado de vehículos (ingresos por placa) de una empresa.
/// Un vehículo es un registro de la tabla `usuarios` con placa asignada.
class ListadoVehiculosScreen extends StatefulWidget {
  final Empresa empresa;

  const ListadoVehiculosScreen({super.key, required this.empresa});

  @override
  State<ListadoVehiculosScreen> createState() => _ListadoVehiculosScreenState();
}

class _ListadoVehiculosScreenState extends State<ListadoVehiculosScreen> {
  final _supabase = SupabaseService();
  List<Usuario> _vehiculos = [];

  /// Ids de vehículos que se están animando de salida ("kill").
  /// Sólo presentation: no cambia qué se borra, sólo cuándo sale el widget.
  final Set<String> _muriendo = {};
  bool _cargando = true;
  String? _error;
  final _busquedaController = TextEditingController();
  RealtimeChannel? _channel;

  /// Campos internos/técnicos que no se deben mostrar en el detalle del vehículo.
  @override
  void initState() {
    super.initState();
    _cargarVehiculos();
    _suscribirRealtime();
  }

  void _suscribirRealtime() {
    _channel = _supabase.client
        .channel('vehiculos-${widget.empresa.id}')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'usuarios',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'empresa_id',
            value: widget.empresa.id,
          ),
          callback: (_) => _cargarVehiculos(),
        )
        .subscribe();
  }

  @override
  void dispose() {
    _busquedaController.dispose();
    _channel?.unsubscribe();
    super.dispose();
  }

  Future<void> _cargarVehiculos() async {
    try {
      final vehiculos = await _supabase.listarVehiculosPorEmpresa(widget.empresa.id!);
      // Orden alfabético por conductor (A-Z), sin distinguir mayúsculas/minúsculas.
      vehiculos.sort((a, b) =>
          a.nombreCompleto.toLowerCase().compareTo(b.nombreCompleto.toLowerCase()));
      if (!mounted) return;
      setState(() {
        _vehiculos = vehiculos;
        _cargando = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Error al cargar vehículos: $e';
        _cargando = false;
      });
    }
  }

  Future<void> _exportarExcel() async {
    final excel = Excel.createExcel();
    final sheet = excel['Vehiculos'];
    excel.delete('Sheet1');

    final headers = ['Placa', 'Modelo', 'Color', 'Conductor', 'Documento', 'Cargo', 'Muelle', 'Nave', 'Permiso desde', 'Permiso hasta', 'Vigencia PBIP', 'Vigencia Seg. Portuaria', 'Estado'];
    for (var i = 0; i < headers.length; i++) {
      final cell = sheet.cell(CellIndex.indexByColumnRow(columnIndex: i, rowIndex: 0));
      cell.value = TextCellValue(headers[i]);
      cell.cellStyle = CellStyle(bold: true, backgroundColorHex: ExcelColor.fromHexString('#D9E2F3'));
    }

    for (var r = 0; r < _vehiculos.length; r++) {
      final v = _vehiculos[r];
      final row = r + 1;
      final vals = [
        v.placa ?? 'N/A',
        v.modelo ?? 'N/A',
        v.color ?? 'N/A',
        v.nombreCompleto,
        v.documento,
        v.cargo ?? 'N/A',
        v.muelle ?? 'N/A',
        v.nave ?? 'N/A',
        Usuario.fmtFecha(v.permisoDesde),
        Usuario.fmtFecha(v.permisoHasta),
        Usuario.fmtFecha(v.vigenciaPbip),
        Usuario.fmtFecha(v.vigenciaSegurPort),
        v.vigente ? 'Vigente' : 'No vigente',
      ];
      for (var c = 0; c < vals.length; c++) {
        final cell = sheet.cell(CellIndex.indexByColumnRow(columnIndex: c, rowIndex: row));
        cell.value = TextCellValue(vals[c]);
      }
      _colorearFecha(sheet, row, 8, v.permisoDesde, v.vigente);
      _colorearFecha(sheet, row, 9, v.permisoHasta, v.vigente);
      _colorearFecha(sheet, row, 10, v.vigenciaPbip, v.vigentePbip);
      _colorearFecha(sheet, row, 11, v.vigenciaSegurPort, v.vigenteSegurPort);
    }

    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/vehiculos_${widget.empresa.nombre}.xlsx');
    final bytes = excel.encode();
    if (bytes != null) await file.writeAsBytes(bytes);
    await Share.shareXFiles([XFile(file.path)], text: 'Listado vehicular - ${widget.empresa.nombre}');
  }

  void _colorearFecha(Sheet sheet, int row, int col, DateTime? fecha, bool vigente) {
    final cell = sheet.cell(CellIndex.indexByColumnRow(columnIndex: col, rowIndex: row));
    String color;
    if (fecha == null) {
      color = '#BFBFBF';
    } else if (!vigente) {
      color = '#FFC7CE';
    } else {
      final dias = fecha.difference(DateTime.now()).inDays;
      if (dias >= 0 && dias <= 30) {
        color = '#FFEB9C';
      } else {
        color = '#C6EFCE';
      }
    }
    cell.cellStyle = CellStyle(backgroundColorHex: ExcelColor.fromHexString(color));
  }

  List<Usuario> get _vehiculosFiltrados {
    final texto = _busquedaController.text.trim().toLowerCase();
    if (texto.isEmpty) return _vehiculos;
    return _vehiculos.where((v) =>
        (v.placa ?? '').toLowerCase().replaceAll(' ', '').contains(texto.replaceAll(' ', '')) ||
        (v.modelo ?? '').toLowerCase().contains(texto) ||
        v.nombreCompleto.toLowerCase().contains(texto) ||
        v.documento.toLowerCase().contains(texto) ||
        (v.cargo ?? '').toLowerCase().contains(texto) ||
        (v.muelle ?? '').toLowerCase().contains(texto) ||
        (v.nave ?? '').toLowerCase().contains(texto) ||
        (v.color ?? '').toLowerCase().contains(texto)).toList();
  }

  /// Agrupa los vehículos filtrados por placa (una unidad puede tener
  /// varios conductores por rotación de turnos).
  Map<String, List<Usuario>> get _vehiculosAgrupados {
    final grupos = <String, List<Usuario>>{};
    for (final v in _vehiculosFiltrados) {
      final key = Usuario.normalizarPlaca(v.placa);
      grupos.putIfAbsent(key, () => <Usuario>[]).add(v);
    }
    return grupos;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Vehículos - ${widget.empresa.nombre}'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        actions: [
          IconButton(
            icon: const Icon(Icons.file_download),
            tooltip: 'Exportar Excel',
            onPressed: _exportarExcel,
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: TextField(
              controller: _busquedaController,
              decoration: const InputDecoration(
                labelText: 'Buscar por placa, modelo o documento',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() {}),
            ).entrar(context, desplazamiento: 0.05),
          ),
          Expanded(
            child: AnimatedSwitcher(
              duration: kDuracionEntrada,
              switchInCurve: kCurvaEntrada,
              switchOutCurve: kCurvaSalida,
              child: _cargando
                ? const Center(
                    key: ValueKey('cargando'),
                    child: CircularProgressIndicator())
                : _error != null
                    ? Center(
                        key: const ValueKey('error'),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.error_outline, size: 64, color: Colors.red),
                            const SizedBox(height: 16),
                            Text(_error!,
                                textAlign: TextAlign.center,
                                style: const TextStyle(fontSize: 16)),
                          ],
                        ),
                      )
                    : _vehiculosFiltrados.isEmpty
                        ? Center(
                            key: const ValueKey('vacio'),
                            child: const Text('No se encontraron vehículos',
                                style: TextStyle(color: Colors.grey)),
                          )
                        : RefreshIndicator(
                            onRefresh: _cargarVehiculos,
                            child: ListView.builder(
                              itemCount: _vehiculosAgrupados.length,
                              itemBuilder: (context, index) {
                                final entry = _vehiculosAgrupados.entries.elementAt(index);
                                final placa = entry.key;
                                final conductores = entry.value;
                                final primero = conductores.first;
                                return Card(
                                  margin: const EdgeInsets.symmetric(
                                      horizontal: 16, vertical: 6),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      ListTile(
                                        leading: Container(
                                          width: 44,
                                          height: 44,
                                          decoration: BoxDecoration(
                                            color: Colors.green.withValues(alpha: 0.12),
                                            borderRadius: BorderRadius.circular(12),
                                          ),
                                          child: const Icon(Icons.directions_car,
                                              color: Colors.green, size: 22),
                                        ),
                                        title: Text(
                                          placa.isEmpty ? 'Sin placa' : placa,
                                          style: const TextStyle(
                                              fontWeight: FontWeight.w600)),
                                        subtitle: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            if (primero.modelo != null && primero.modelo!.isNotEmpty)
                                              Text('Modelo: ${primero.modelo}'),
                                            if (primero.color != null && primero.color!.isNotEmpty)
                                              Text('Color: ${primero.color}'),
                                            Text('Conductores: ${conductores.length}'),
                                          ],
                                        ),
                                      ),
                                      const Divider(height: 1),
                                      ...conductores.map((c) => ListTile(
                                            dense: true,
                                            title: Text(c.nombreCompleto),
                                            subtitle: Text('Documento: ${c.documento}'),
                                            trailing: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                IconButton(
                                                  icon: const Icon(Icons.edit,
                                                      color: Colors.blueGrey),
                                                  onPressed: () async {
                                                    final res = await Navigator.push<bool>(
                                                      context,
                                                      rutaPremium(AgregarUsuarioScreen(
                                                        empresa: widget.empresa,
                                                        usuario: c,
                                                      )),
                                                    );
                                                    if (res == true && mounted) {
                                                      _cargarVehiculos();
                                                    }
                                                  },
                                                ),
                                                IconButton(
                                                  icon: const Icon(Icons.delete_outline,
                                                      color: Colors.red),
                                                  onPressed: () => _eliminarVehiculo(c),
                                                ),
                                              ],
                                            ),
                                            onTap: () => _mostrarDetalleVehiculo(context, c),
                                          )),
                                    ],
                                  ),
                                ).entrarLista(context, index: index);
                              },
                            ),
                          ), // RefreshIndicator
            ),
          ),
        ],
      ),
    );
  }

  void _mostrarDetalleVehiculo(BuildContext context, Usuario vehiculo) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Vehículo ${vehiculo.placa}'),
        // Scroll para que en pantallas chicas no se corten los campos.
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Placa: ${vehiculo.placa?.trim().isNotEmpty == true ? vehiculo.placa!.trim() : 'N/A'}'),
              Text('Modelo: ${vehiculo.modelo?.trim().isNotEmpty == true ? vehiculo.modelo!.trim() : 'N/A'}'),
              Text('Color: ${vehiculo.color?.trim().isNotEmpty == true ? vehiculo.color!.trim() : 'N/A'}'),
              Text('Conductor: ${vehiculo.nombreCompleto}'),
              Text('Propietario: ${vehiculo.documento}'),
              Text('Nave: ${vehiculo.nave?.trim().isNotEmpty == true ? vehiculo.nave!.trim() : 'N/A'}'),
              Text('Estado: ${vehiculo.activo ? 'Activo' : 'Inactivo'}',
                  style: TextStyle(
                    color: vehiculo.activo ? Colors.green : Colors.red,
                    fontWeight: FontWeight.w600,
                  )),
              const SizedBox(height: 8),
              Text('Permiso desde: ${vehiculo.permisoDesde != null ? Usuario.fmtFecha(vehiculo.permisoDesde) : 'N/A'}'),
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(vehiculo.vigente ? Icons.check_circle : Icons.cancel,
                      color: (vehiculo.permisoHasta == null && vehiculo.permisoDesde == null) ? Colors.grey : (vehiculo.permisoPorVencer ? Colors.amber : (vehiculo.vigente ? Colors.green : Colors.red)), size: 18),
                  const SizedBox(width: 6),
                  Text('Permiso hasta: ${vehiculo.permisoHasta != null ? Usuario.fmtFecha(vehiculo.permisoHasta) : 'N/A'}'),
                  if (vehiculo.permisoPorVencer) ...[
                    const SizedBox(width: 6),
                    const Text('(por vencer)', style: TextStyle(color: Colors.amber, fontSize: 12, fontWeight: FontWeight.w600)),
                  ],
                ],
              ),
              const SizedBox(height: 8),
              Text('Cargo: ${vehiculo.cargo?.trim().isNotEmpty == true ? vehiculo.cargo!.trim() : 'N/A'}'),
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(vehiculo.vigentePbip ? Icons.check_circle : Icons.cancel,
                      color: vehiculo.vigenciaPbip == null ? Colors.grey : (vehiculo.pbipPorVencer ? Colors.amber : (vehiculo.vigentePbip ? Colors.green : Colors.red)), size: 18),
                  const SizedBox(width: 6),
                  Text('Vigencia PBIP: ${vehiculo.vigenciaPbip != null ? Usuario.fmtFecha(vehiculo.vigenciaPbip) : 'N/A'}'),
                  if (vehiculo.pbipPorVencer) ...[
                    const SizedBox(width: 6),
                    const Text('(por vencer)', style: TextStyle(color: Colors.amber, fontSize: 12, fontWeight: FontWeight.w600)),
                  ],
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(vehiculo.vigenteSegurPort ? Icons.check_circle : Icons.cancel,
                      color: vehiculo.segPortPorVencer ? Colors.amber : (vehiculo.vigenteSegurPort ? Colors.green : Colors.red), size: 18),
                  const SizedBox(width: 6),
                  Text('Vigencia Seg. Port: ${vehiculo.vigenciaSegurPort != null ? Usuario.fmtFecha(vehiculo.vigenciaSegurPort) : 'N/A'}'),
                  if (vehiculo.segPortPorVencer) ...[
                    const SizedBox(width: 6),
                    const Text('(por vencer)', style: TextStyle(color: Colors.amber, fontSize: 12, fontWeight: FontWeight.w600)),
                  ],
                ],
              ),

            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cerrar'),
          ),
          TextButton(
            onPressed: () => _eliminarVehiculo(vehiculo),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
  }

  Future<void> _eliminarVehiculo(Usuario vehiculo) async {
    final messenger = ScaffoldMessenger.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Eliminar vehículo'),
        content: Text('¿Eliminar el vehículo "${vehiculo.placa}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _supabase.eliminarUsuario(vehiculo.id!);
      if (context.mounted) {
        final id = vehiculo.id;
        if (id != null) {
          // Kill: el ítem se desvanece antes de salir de la lista.
          setState(() => _muriendo.add(id));
          await Future<void>.delayed(
              kDuracionSalida + const Duration(milliseconds: 40));
        }
        if (!context.mounted) return;
        setState(() {
          _vehiculos.removeWhere((v) => v.id == vehiculo.id);
          _muriendo.remove(id);
        });
        messenger.showSnackBar(
          SnackBar(content: Text('${vehiculo.placa} eliminado')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        messenger.showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }
  }
}
