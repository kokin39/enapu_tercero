import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../services/supabase_service.dart';
import '../models/empresa.dart';
import '../theme/animaciones.dart';
import 'menu_empresa_screen.dart';
import 'agregar_empresa_screen.dart';

class EmpresasScreen extends StatefulWidget {
  const EmpresasScreen({super.key});

  @override
  State<EmpresasScreen> createState() => _EmpresasScreenState();
}

class _EmpresasScreenState extends State<EmpresasScreen> {
  final _supabase = SupabaseService();
  List<Empresa> _empresas = [];
  final Map<String, int> _conteoUsuarios = {};
  bool _cargando = true;
  String? _error;
  RealtimeChannel? _channel;
  final _busquedaController = TextEditingController();

  /// Evita recargas concurrentes (realtime + vuelta de otra pantalla).
  bool _cargandoDatos = false;
  bool _recargaPendiente = false;

  /// Agrupa ráfagas de eventos realtime en una sola recarga.
  Timer? _debounceRecarga;

  @override
  void initState() {
    super.initState();
    _cargarEmpresas();
    _suscribirRealtime();
  }

  void _suscribirRealtime() {
    _channel = _supabase.client
        .channel('empresas-changes')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'empresas',
          callback: (_) => _recargarConDebounce(),
        )
        // Alta/baja/edición de usuarios cambia el conteo que muestra
        // cada empresa, así que también escuchamos la tabla `usuarios`.
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'usuarios',
          callback: (_) => _recargarConDebounce(),
        )
        .subscribe();
  }

  void _recargarConDebounce() {
    _debounceRecarga?.cancel();
    _debounceRecarga = Timer(const Duration(milliseconds: 400), () {
      if (mounted) _cargarEmpresas();
    });
  }

  @override
  void dispose() {
    _debounceRecarga?.cancel();
    _busquedaController.dispose();
    _channel?.unsubscribe();
    super.dispose();
  }

  Future<void> _cargarEmpresas() async {
    // Si ya hay una recarga en curso, dejamos una pendiente en vez de
    // solapar consultas (que podrían devolver conteos viejos al final).
    if (_cargandoDatos) {
      _recargaPendiente = true;
      return;
    }
    _cargandoDatos = true;
    try {
      final empresas = await _supabase.listarEmpresas();
      empresas.sort((a, b) =>
          a.nombre.toLowerCase().compareTo(b.nombre.toLowerCase()));
      // Conteo de usuarios por empresa
      _conteoUsuarios.clear();
      await Future.wait(empresas.map((e) async {
        if (e.id == null) return;
        final c = await _supabase.contarUsuariosPorEmpresa(e.id!);
        _conteoUsuarios[e.id!] = c;
      }));
      if (!mounted) return;
      setState(() {
        _empresas = empresas;
        _cargando = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      final msg = e.toString().toLowerCase();
      String texto;
      if (msg.contains('failed host lookup') ||
          msg.contains('socketexception') ||
          msg.contains('no address associated')) {
        texto = 'Sin conexión a internet o no se pudo resolver Supabase. '
            'Verificá tu conexión y reintentá.';
      } else {
        texto = 'Error al cargar empresas: $e';
      }
      setState(() {
        _error = texto;
        _cargando = false;
      });
    } finally {
      _cargandoDatos = false;
      if (_recargaPendiente) {
        _recargaPendiente = false;
        _cargarEmpresas();
      }
    }
  }

  List<Empresa> get _empresasFiltradas {
    final texto = _busquedaController.text.trim().toLowerCase();
    if (texto.isEmpty) return _empresas;
    return _empresas.where((e) => e.nombre.toLowerCase().contains(texto)).toList();
  }

  Future<void> _agregarEmpresa() async {
    final resultado = await Navigator.push<bool>(
      context,
      rutaPremium(const AgregarEmpresaScreen()),
    );

    if (resultado == true && mounted) {
      _cargarEmpresas();
    }
  }

  Future<void> _editarEmpresa(Empresa empresa) async {
    final controller = TextEditingController(text: empresa.nombre);
    final nuevo = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Modificar empresa'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Nombre de la empresa',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(context, controller.text.trim()), child: const Text('Guardar')),
        ],
      ),
    );
    if (nuevo == null || nuevo.isEmpty || nuevo == empresa.nombre) return;
    try {
      await _supabase.actualizarEmpresa(Empresa(id: empresa.id, nombre: nuevo));
      if (mounted) {
        setState(() {
          final idx = _empresas.indexWhere((e) => e.id == empresa.id);
          if (idx != -1) _empresas[idx] = Empresa(id: empresa.id, nombre: nuevo, activo: empresa.activo, campos: empresa.campos);
        });
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Empresa actualizada')));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
    }
  }

  Future<void> _eliminarEmpresa(Empresa empresa) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Eliminar empresa'),
        content: Text('¿Eliminar "${empresa.nombre}"? Se borrarán también sus personas y vehículos.'),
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
      await _supabase.eliminarEmpresa(empresa.id!);
      if (mounted) {
        setState(() => _empresas.removeWhere((e) => e.id == empresa.id));
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${empresa.nombre} eliminada')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _cargarEmpresas,
        child: CustomScrollView(
          slivers: [
            SliverAppBar.large(
              title: const Text('Empresas Terceras'),
              backgroundColor: Theme.of(context).colorScheme.primary,
              foregroundColor: Colors.white,
              actions: [
                IconButton(
                  icon: const Icon(Icons.add_business),
                  tooltip: 'Agregar empresa',
                  onPressed: _agregarEmpresa,
                ),
              ],
            ),
            SliverToBoxAdapter(
              child: AnimatedSwitcher(
                duration: kDuracionEntrada,
                switchInCurve: kCurvaEntrada,
                switchOutCurve: kCurvaSalida,
                child: _cargando
                    ? Padding(
                        key: const ValueKey('cargando'),
                        padding: const EdgeInsets.only(top: 80),
                        child: const Center(child: CircularProgressIndicator()),
                      )
                    : _error != null
                        ? Padding(
                            key: const ValueKey('error'),
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              children: [
                                const Icon(Icons.error_outline,
                                    size: 64, color: Colors.red),
                                const SizedBox(height: 16),
                                Text(_error!,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(fontSize: 16)),
                                const SizedBox(height: 16),
                                ElevatedButton.icon(
                                  onPressed: () {
                                    setState(() {
                                      _cargando = true;
                                      _error = null;
                                    });
                                    _cargarEmpresas();
                                  },
                                  icon: const Icon(Icons.refresh),
                                  label: const Text('Reintentar'),
                                ),
                              ],
                            ),
                          )
                        : _empresasFiltradas.isEmpty && _busquedaController.text.trim().isEmpty
                            ? Padding(
                                key: const ValueKey('vacio'),
                                padding: const EdgeInsets.only(top: 80),
                                child: Column(
                                  children: [
                                    Icon(Icons.business,
                                        size: 64, color: Colors.grey.shade400),
                                    const SizedBox(height: 16),
                                    Text('No hay empresas registradas',
                                        style: TextStyle(
                                            color: Colors.grey.shade600,
                                            fontSize: 16)),
                                    const SizedBox(height: 8),
                                    Text('Agregá la primera empresa presionando "+"',
                                        style: TextStyle(
                                            color: Colors.grey.shade500,
                                            fontSize: 14)),
                                  ],
                                ),
                              )
                            : Column(
                                key: const ValueKey('lista'),
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                                    child: TextField(
                                      controller: _busquedaController,
                                      decoration: const InputDecoration(
                                        labelText: 'Buscar empresa',
                                        prefixIcon: Icon(Icons.search),
                                        border: OutlineInputBorder(),
                                      ),
                                      onChanged: (_) => setState(() {}),
                                    ),
                                  ),
                                  if (_empresasFiltradas.isEmpty)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 40),
                                      child: Text('Sin resultados',
                                          style: TextStyle(color: Colors.grey.shade600)),
                                    ),
                                  GridView.builder(
                                    shrinkWrap: true,
                                    physics: const NeverScrollableScrollPhysics(),
                                    padding: const EdgeInsets.all(12),
                                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                                      crossAxisCount: 2,
                                      mainAxisSpacing: 12,
                                      crossAxisSpacing: 12,
                                      childAspectRatio: 1.1,
                                    ),
                                    itemCount: _empresasFiltradas.length,
                                    itemBuilder: (context, index) {
                                      final empresa = _empresasFiltradas[index];
                                      return Card(
                                        elevation: 2,
                                        shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(16)),
                                        child: InkWell(
                                          borderRadius: BorderRadius.circular(16),
                                          onTap: () async {
                                            await Navigator.push(
                                              context,
                                              rutaPremium(MenuEmpresaScreen(
                                                empresa: empresa,
                                              )),
                                            );
                                            // Al volver del menú de la empresa
                                            // refrescamos los conteos por si se
                                            // registraron o eliminaron usuarios.
                                            if (mounted) _cargarEmpresas();
                                          },
                                          child: Padding(
                                            padding: const EdgeInsets.all(12),
                                            child: Column(
                                              mainAxisAlignment: MainAxisAlignment.center,
                                              children: [
                                                Container(
                                                  width: 48,
                                                  height: 48,
                                                  decoration: BoxDecoration(
                                                    color: Colors.deepPurple.withValues(alpha: 0.12),
                                                    borderRadius: BorderRadius.circular(12),
                                                  ),
                                                  child: const Icon(Icons.business,
                                                      color: Colors.deepPurple),
                                                ),
                                                const SizedBox(height: 8),
                                                Text(
                                                  empresa.nombre,
                                                  textAlign: TextAlign.center,
                                                  maxLines: 2,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                      fontWeight: FontWeight.w600,
                                                      fontSize: 14),
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  '${_conteoUsuarios[empresa.id] ?? 0} usuarios',
                                                  style: TextStyle(
                                                      color: Colors.grey.shade600,
                                                      fontSize: 12),
                                                ),
                                                const Spacer(),
                                                Align(
                                                  alignment: Alignment.topRight,
                                                  child: PopupMenuButton<String>(
                                                    icon: const Icon(Icons.more_vert, size: 20),
                                                    onSelected: (v) {
                                                      if (v == 'editar') _editarEmpresa(empresa);
                                                      if (v == 'eliminar') _eliminarEmpresa(empresa);
                                                    },
                                                    itemBuilder: (_) => const [
                                                      PopupMenuItem(value: 'editar', child: Text('Modificar')),
                                                      PopupMenuItem(value: 'eliminar', child: Text('Eliminar')),
                                                    ],
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ).entrarLista(context, index: index);
                                    },
                                  ),
                                ],
                              ),
            ),
           ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _agregarEmpresa,
        icon: const Icon(Icons.add),
        label: const Text('Nueva empresa'),
      ),
    );
  }
}

