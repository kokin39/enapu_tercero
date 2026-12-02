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

/// Pantalla 3a: Listado de usuarios de una empresa.
class ListadoUsuariosScreen extends StatefulWidget {
  final Empresa empresa;

  const ListadoUsuariosScreen({super.key, required this.empresa});

  @override
  State<ListadoUsuariosScreen> createState() => _ListadoUsuariosScreenState();
}

class _ListadoUsuariosScreenState extends State<ListadoUsuariosScreen> {
  final _supabase = SupabaseService();
  List<Usuario> _usuarios = [];
  bool _cargando = true;
  String? _error;
  final _busquedaController = TextEditingController();
  RealtimeChannel? _channel;

  @override
  void initState() {
    super.initState();
    _cargarUsuarios();
    _suscribirRealtime();
  }

  void _suscribirRealtime() {
    _channel = _supabase.client
        .channel('usuarios-${widget.empresa.id}')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'usuarios',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'empresa_id',
            value: widget.empresa.id,
          ),
          callback: (_) => _cargarUsuarios(),
        )
        .subscribe();
  }

  @override
  void dispose() {
    _busquedaController.dispose();
    _channel?.unsubscribe();
    super.dispose();
  }

  Future<void> _cargarUsuarios() async {
    try {
      final usuarios = await _supabase.listarUsuariosPorEmpresa(widget.empresa.id!);
      // Orden alfabético (A-Z), sin distinguir mayúsculas/minúsculas.
      usuarios.sort((a, b) =>
          a.nombreCompleto.toLowerCase().compareTo(b.nombreCompleto.toLowerCase()));
      // Se muestra TODO el personal: un conductor con placa asignada también
      // puede ingresar por puerta cuando no usa el vehículo.
      if (!mounted) return;
      setState(() {
        _usuarios = usuarios;
        _cargando = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Error al cargar usuarios: $e';
        _cargando = false;
      });
    }
  }

  Future<void> _exportarExcel() async {
    final excel = Excel.createExcel();
    final sheet = excel['Personal'];
    excel.delete('Sheet1');

    final headers = ['Nombre', 'Documento', 'Cargo', 'Licencia', 'Muelle', 'Nave', 'Placa', 'Permiso desde', 'Permiso hasta', 'Vigencia PBIP', 'Vigencia Seg. Portuaria', 'Estado'];
    for (var i = 0; i < headers.length; i++) {
      final cell = sheet.cell(CellIndex.indexByColumnRow(columnIndex: i, rowIndex: 0));
      cell.value = TextCellValue(headers[i]);
      cell.cellStyle = CellStyle(bold: true, backgroundColorHex: ExcelColor.fromHexString('#D9E2F3'));
    }

    for (var r = 0; r < _usuarios.length; r++) {
      final u = _usuarios[r];
      final row = r + 1;
      final vals = [
        u.nombreCompleto,
        u.documento,
        u.cargo ?? 'N/A',
        u.licencia ?? 'N/A',
        u.muelle ?? 'N/A',
        u.nave ?? 'N/A',
        u.placa ?? 'N/A',
        Usuario.fmtFecha(u.permisoDesde),
        Usuario.fmtFecha(u.permisoHasta),
        Usuario.fmtFecha(u.vigenciaPbip),
        Usuario.fmtFecha(u.vigenciaSegurPort),
        u.vigente ? 'Vigente' : 'No vigente',
      ];
      for (var c = 0; c < vals.length; c++) {
        final cell = sheet.cell(CellIndex.indexByColumnRow(columnIndex: c, rowIndex: row));
        cell.value = TextCellValue(vals[c]);
      }
      // Colorear fechas según vigencia
      _colorearFecha(sheet, row, 7, u.permisoDesde, u.vigente);
      _colorearFecha(sheet, row, 8, u.permisoHasta, u.vigente);
      _colorearFecha(sheet, row, 9, u.vigenciaPbip, u.vigentePbip);
      _colorearFecha(sheet, row, 10, u.vigenciaSegurPort, u.vigenteSegurPort);
    }

    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/personal_${widget.empresa.nombre}.xlsx');
    final bytes = excel.encode();
    if (bytes != null) await file.writeAsBytes(bytes);
    await Share.shareXFiles([XFile(file.path)], text: 'Listado de personal - ${widget.empresa.nombre}');
  }

  void _colorearFecha(Sheet sheet, int row, int col, DateTime? fecha, bool vigente) {
    final cell = sheet.cell(CellIndex.indexByColumnRow(columnIndex: col, rowIndex: row));
    String color;
    if (fecha == null) {
      color = '#BFBFBF'; // gris (sin registro)
    } else if (!vigente) {
      color = '#FFC7CE'; // rojo claro (vencido)
    } else {
      // por vencer en 30 días
      final dias = fecha.difference(DateTime.now()).inDays;
      if (dias >= 0 && dias <= 30) {
        color = '#FFEB9C'; // ámbar
      } else {
        color = '#C6EFCE'; // verde claro
      }
    }
    cell.cellStyle = CellStyle(backgroundColorHex: ExcelColor.fromHexString(color));
  }

  List<Usuario> get _usuariosFiltrados {
    final texto = _busquedaController.text.trim().toLowerCase();
    if (texto.isEmpty) return _usuarios;
    final textoNorm = texto.replaceAll(' ', '');
    return _usuarios.where((u) =>
        u.nombreCompleto.toLowerCase().contains(texto) ||
        u.documento.toLowerCase().contains(texto) ||
        (u.placa ?? '').toLowerCase().replaceAll(' ', '').contains(textoNorm) ||
        (u.cargo ?? '').toLowerCase().contains(texto) ||
        (u.muelle ?? '').toLowerCase().contains(texto) ||
        (u.nave ?? '').toLowerCase().contains(texto) ||
        (u.licencia ?? '').toLowerCase().contains(texto)).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Usuarios - ${widget.empresa.nombre}'),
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
                labelText: 'Buscar por nombre o documento',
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
                    : _usuariosFiltrados.isEmpty
                        ? Center(
                            key: const ValueKey('vacio'),
                            child: const Text('No se encontraron usuarios',
                                style: TextStyle(color: Colors.grey)),
                          )
                        : RefreshIndicator(
                            onRefresh: _cargarUsuarios,
                            child: ListView.builder(
                            itemCount: _usuariosFiltrados.length,
                            itemBuilder: (context, index) {
                              final usuario = _usuariosFiltrados[index];
                              return Dismissible(
                                key: ValueKey(usuario.id ?? index),
                                direction: DismissDirection.startToEnd,
                                background: Container(
                                  margin: const EdgeInsets.symmetric(
                                      horizontal: 16, vertical: 6),
                                  alignment: Alignment.centerLeft,
                                  padding: const EdgeInsets.only(left: 24),
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.centerLeft,
                                      end: Alignment.centerRight,
                                      colors: [
                                        Colors.red.shade600,
                                        Colors.red.shade400,
                                      ],
                                    ),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: const Row(
                                    children: [
                                      Icon(Icons.delete_outline,
                                          color: Colors.white),
                                      SizedBox(width: 8),
                                      Text('Eliminar trabajador',
                                          style: TextStyle(
                                              color: Colors.white,
                                              fontWeight: FontWeight.w600)),
                                    ],
                                  ),
                                ),
                                confirmDismiss: (_) async {
                                  final ok = await showDialog<bool>(
                                    context: context,
                                    builder: (_) => AlertDialog(
                                      title: const Text('Eliminar trabajador'),
                                      content: Text(
                                          '¿Eliminar a "${usuario.nombreCompleto}"?'),
                                      actions: [
                                        TextButton(
                                          onPressed: () =>
                                              Navigator.pop(context, false),
                                          child: const Text('Cancelar'),
                                        ),
                                        FilledButton(
                                          style: FilledButton.styleFrom(
                                              backgroundColor: Colors.red),
                                          onPressed: () =>
                                              Navigator.pop(context, true),
                                          child: const Text('Eliminar'),
                                        ),
                                      ],
                                    ),
                                  );
                                  if (ok != true) return false;
                                  try {
                                    await _supabase.eliminarUsuario(usuario.id!);
                                    if (context.mounted) {
                                      setState(() => _usuarios.removeWhere(
                                          (u) => u.id == usuario.id));
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        SnackBar(
                                            content: Text(
                                                '${usuario.nombreCompleto} eliminado')),
                                      );
                                    }
                                    return true;
                                  } catch (e) {
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        SnackBar(content: Text('Error: $e')),
                                      );
                                    }
                                    return false;
                                  }
                                },
                                child: Card(
                                  margin: const EdgeInsets.symmetric(
                                      horizontal: 16, vertical: 6),
                                  elevation: 1.5,
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14)),
                                  child: ListTile(
                                    leading: Container(
                                      width: 44,
                                      height: 44,
                                      decoration: BoxDecoration(
                                        color: Colors.blue.withValues(alpha: 0.12),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: const Icon(Icons.person,
                                          color: Colors.blue, size: 22),
                                    ),
                                    title: Text(usuario.nombreCompleto,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w600)),
                                    subtitle: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text('Documento: ${usuario.documento}'),
                                        if (usuario.cargo != null && usuario.cargo!.isNotEmpty)
                                          Text('Cargo: ${usuario.cargo}'),
                                        if (usuario.licencia != null && usuario.licencia!.isNotEmpty)
                                          Text('Licencia: ${usuario.licencia}'),
                                        if (usuario.muelle != null && usuario.muelle!.isNotEmpty)
                                          Text('Muelle: ${usuario.muelle}'),
                                        if (usuario.nave != null && usuario.nave!.isNotEmpty)
                                          Text('Nave: ${usuario.nave}'),
                                        if (usuario.placa != null && usuario.placa!.isNotEmpty)
                                          Text('Placa: ${usuario.placa}'),
                                        const SizedBox(height: 4),
                                        Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Tooltip(
                                              message: 'Vigencia general',
                                              child: Icon(
                                                usuario.vigente
                                                    ? Icons.check_circle
                                                    : Icons.cancel,
                                                color: (usuario.permisoHasta == null && usuario.permisoDesde == null)
                                                    ? Colors.grey
                                                    : (usuario.permisoPorVencer
                                                        ? Colors.amber
                                                        : (usuario.vigente ? Colors.green : Colors.red)),
                                                size: 18,
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                            Tooltip(
                                              message: 'Vigencia PBIP',
                                              child: Icon(
                                                usuario.vigentePbip
                                                    ? Icons.check_circle
                                                    : Icons.cancel,
                                                color: usuario.vigenciaPbip == null
                                                    ? Colors.grey
                                                    : (usuario.pbipPorVencer
                                                        ? Colors.amber
                                                        : (usuario.vigentePbip ? Colors.green : Colors.red)),
                                                size: 18,
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                            Tooltip(
                                              message: 'Vigencia Seguridad Portuaria',
                                              child: Icon(
                                                usuario.vigenteSegurPort
                                                    ? Icons.check_circle
                                                    : Icons.cancel,
                                                color: usuario.vigenciaSegurPort == null
                                                    ? Colors.grey
                                                    : (usuario.segPortPorVencer
                                                        ? Colors.amber
                                                        : (usuario.vigenteSegurPort ? Colors.green : Colors.red)),
                                                size: 18,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                    trailing: IconButton(
                                      icon: const Icon(Icons.edit,
                                          color: Colors.blueGrey),
                                      onPressed: () async {
                                        final res =
                                            await Navigator.push<bool>(
                                          context,
                                          rutaPremium(
                                              AgregarUsuarioScreen(
                                            empresa: widget.empresa,
                                            usuario: usuario,
                                          )),
                                        );
                                        if (res == true && mounted) {
                                          _cargarUsuarios();
                                        }
                                      },
                                    ),
                                    onTap: () {
                                      _mostrarDetalleUsuario(context, usuario);
                                    },
                                  ),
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

  /// Campos internos/técnicos que no se deben mostrar en el detalle del usuario.
  void _mostrarDetalleUsuario(BuildContext context, Usuario usuario) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(usuario.nombreCompleto),
        // Scroll para que en pantallas chicas no se corten los campos
        // (fechas y vigencias van al final).
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Documento: ${usuario.documento}'),
              Text('Empresa: ${widget.empresa.nombre}'),
              Text('Estado: ${usuario.vigente ? 'Activo' : 'Inactivo'}',
                  style: TextStyle(
                    color: usuario.vigente ? Colors.green : Colors.red,
                    fontWeight: FontWeight.w600,
                  )),
              SizedBox(height: 8),
              Text('Cargo: ${usuario.cargo?.trim().isNotEmpty == true ? usuario.cargo!.trim() : 'N/A'}'),
              SizedBox(height: 8),
              Text('Licencia: ${usuario.licencia?.trim().isNotEmpty == true ? usuario.licencia!.trim() : 'N/A'}'),
              SizedBox(height: 8),
              Text('Muelle: ${usuario.muelle?.trim().isNotEmpty == true ? usuario.muelle!.trim() : 'N/A'}'),
              SizedBox(height: 8),
              Text('Nave: ${usuario.nave?.trim().isNotEmpty == true ? usuario.nave!.trim() : 'N/A'}'),
              SizedBox(height: 8),
              Text('Permiso desde: ${usuario.permisoDesde != null ? Usuario.fmtFecha(usuario.permisoDesde) : 'N/A'}'),
              SizedBox(height: 8),
              Row(
                children: [
                  Icon(usuario.vigente ? Icons.check_circle : Icons.cancel,
                      color: (usuario.permisoHasta == null && usuario.permisoDesde == null)
                          ? Colors.grey
                          : (usuario.permisoPorVencer ? Colors.amber : (usuario.vigente ? Colors.green : Colors.red)),
                      size: 18),
                  const SizedBox(width: 6),
                  Text('Permiso hasta: ${usuario.permisoHasta != null ? Usuario.fmtFecha(usuario.permisoHasta) : 'N/A'}'),
                  if (usuario.permisoPorVencer) ...[
                    const SizedBox(width: 6),
                    const Text('(por vencer)', style: TextStyle(color: Colors.amber, fontSize: 12, fontWeight: FontWeight.w600)),
                  ],
                ],
              ),
              SizedBox(height: 8),
              Row(
                children: [
                  Icon(usuario.vigentePbip ? Icons.check_circle : Icons.cancel,
                      color: usuario.vigenciaPbip == null
                          ? Colors.grey
                          : (usuario.pbipPorVencer ? Colors.amber : (usuario.vigentePbip ? Colors.green : Colors.red)),
                      size: 18),
                  const SizedBox(width: 6),
                  Text('Vigencia PBIP: ${usuario.vigenciaPbip != null ? Usuario.fmtFecha(usuario.vigenciaPbip) : 'N/A'}'),
                  if (usuario.pbipPorVencer) ...[
                    const SizedBox(width: 6),
                    const Text('(por vencer)', style: TextStyle(color: Colors.amber, fontSize: 12, fontWeight: FontWeight.w600)),
                  ],
                ],
              ),
              SizedBox(height: 8),
              Row(
                children: [
                  Icon(usuario.vigenteSegurPort ? Icons.check_circle : Icons.cancel,
                      color: usuario.vigenciaSegurPort == null
                          ? Colors.grey
                          : (usuario.segPortPorVencer ? Colors.amber : (usuario.vigenteSegurPort ? Colors.green : Colors.red)),
                      size: 18),
                  const SizedBox(width: 6),
                  Text('Vigencia Seg. Port: ${usuario.vigenciaSegurPort != null ? Usuario.fmtFecha(usuario.vigenciaSegurPort) : 'N/A'}'),
                  if (usuario.segPortPorVencer) ...[
                    const SizedBox(width: 6),
                    const Text('(por vencer)', style: TextStyle(color: Colors.amber, fontSize: 12, fontWeight: FontWeight.w600)),
                  ],
                ],
              ),
              SizedBox(height: 8),
              Text('Placa: ${usuario.placa?.trim().isNotEmpty == true ? usuario.placa!.trim() : 'N/A'}'),
              SizedBox(height: 8),
              Text('Modelo: ${usuario.modelo?.trim().isNotEmpty == true ? usuario.modelo!.trim() : 'N/A'}'),
              SizedBox(height: 8),
              Text('Color: ${usuario.color?.trim().isNotEmpty == true ? usuario.color!.trim() : 'N/A'}'),

            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
  }
}
