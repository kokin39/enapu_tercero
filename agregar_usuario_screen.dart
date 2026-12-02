import 'package:flutter/material.dart';
import '../services/supabase_service.dart';
import '../models/empresa.dart';
import '../models/usuario.dart';

/// Pantalla para ingresar/agregar una persona autorizada de una empresa.
class AgregarUsuarioScreen extends StatefulWidget {
  final Empresa empresa;
  final Usuario? usuario; // si no es null, modo edición

  const AgregarUsuarioScreen({super.key, required this.empresa, this.usuario});

  @override
  State<AgregarUsuarioScreen> createState() => _AgregarUsuarioScreenState();
}

class _AgregarUsuarioScreenState extends State<AgregarUsuarioScreen> {
  final _supabase = SupabaseService();
  final _formKey = GlobalKey<FormState>();

  final _nombreController = TextEditingController();
  final _documentoController = TextEditingController();
  final _cargoController = TextEditingController();
  final _licenciaController = TextEditingController();
  final _muelleController = TextEditingController();
  final _naveController = TextEditingController();
  final _placaController = TextEditingController();
  final _modeloController = TextEditingController();
  final _colorController = TextEditingController();

  DateTime? _permisoHasta;
  DateTime? _permisoDesde;
  DateTime? _vigenciaPbip;
  DateTime? _vigenciaSegurPort;

  bool _cargando = false;
  String? _error;
  bool _dirty = false;

  @override
  void initState() {
    super.initState();
    final u = widget.usuario;
    if (u != null) {
      _nombreController.text = u.nombreCompleto;
      _documentoController.text = u.documento;
      _cargoController.text = u.cargo ?? '';
      _licenciaController.text = u.licencia ?? '';
      _muelleController.text = u.muelle ?? '';
      _naveController.text = u.nave ?? '';
      _placaController.text = u.placa ?? '';
      _modeloController.text = u.modelo ?? '';
      _colorController.text = u.color ?? '';
      _permisoHasta = u.permisoHasta;
      _permisoDesde = u.permisoDesde;
      _vigenciaPbip = u.vigenciaPbip;
      _vigenciaSegurPort = u.vigenciaSegurPort;
    }
    void marcarSucio() {
      if (!_dirty) setState(() => _dirty = true);
    }

    for (final ctrl in [
      _nombreController,
      _documentoController,
      _cargoController,
      _licenciaController,
      _muelleController,
      _naveController,
      _placaController,
      _modeloController,
      _colorController,
    ]) {
      ctrl.addListener(marcarSucio);
    }
  }

  @override
  void dispose() {
    _nombreController.dispose();
    _documentoController.dispose();
    _cargoController.dispose();
    _licenciaController.dispose();
    _muelleController.dispose();
    _naveController.dispose();
    _placaController.dispose();
    _modeloController.dispose();
    _colorController.dispose();
    super.dispose();
  }

  Future<void> _seleccionarFecha({
    required DateTime? inicial,
    required ValueChanged<DateTime> onSelected,
  }) async {
    final fecha = await showDatePicker(
      context: context,
      initialDate: inicial ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (fecha != null) onSelected(fecha);
  }

  String _fmt(DateTime? d) => d == null ? 'Sin fecha' : Usuario.fmtFecha(d);

  Future<void> _guardar() async {
    if (!_formKey.currentState!.validate()) return;

    // Validaciones de negocio
    if (_permisoDesde != null &&
        _permisoHasta != null &&
        _permisoDesde!.isAfter(_permisoHasta!)) {
      setState(
        () => _error =
            'La fecha "Permiso desde" no puede ser posterior a "Permiso hasta"',
      );
      return;
    }
    final placaTxt = _placaController.text.trim();
    if (placaTxt.isNotEmpty && !RegExp(r'^[A-Za-z0-9-]+$').hasMatch(placaTxt)) {
      setState(
        () => _error = 'La placa solo puede contener letras, números y guiones',
      );
      return;
    }

    setState(() {
      _cargando = true;
      _error = null;
    });

    try {
      final usuario = Usuario(
        id: widget.usuario?.id,
        empresaId: widget.empresa.id!,
        nombreCompleto: _nombreController.text.trim(),
        documento: _documentoController.text.trim(),
        cargo: _cargoController.text.trim().isEmpty
            ? null
            : _cargoController.text.trim(),
        licencia: _licenciaController.text.trim().isEmpty
            ? null
            : _licenciaController.text.trim(),
        muelle: _muelleController.text.trim().isEmpty
            ? null
            : _muelleController.text.trim(),
        nave: _naveController.text.trim().isEmpty
            ? null
            : _naveController.text.trim(),
        placa: _placaController.text.trim().isEmpty
            ? null
            : _placaController.text.trim(),
        modelo: _modeloController.text.trim().isEmpty
            ? null
            : _modeloController.text.trim(),
        color: _colorController.text.trim().isEmpty
            ? null
            : _colorController.text.trim(),
        permisoDesde: _permisoDesde,
        permisoHasta: _permisoHasta,
        vigenciaPbip: _vigenciaPbip,
        vigenciaSegurPort: _vigenciaSegurPort,
        activo: widget.usuario?.activo ?? true,
      );

      // Validar que el documento no esté duplicado en la empresa
      final existente = await _supabase.buscarUsuarioPorDocumento(
        documento: _documentoController.text.trim(),
      );
      if (existente != null && existente.id != widget.usuario?.id) {
        setState(() {
          _cargando = false;
          _error =
              'Ya existe una persona con el documento "${usuario.documento}" en esta empresa';
        });
        return;
      }

      // Una misma placa puede estar asignada a varios conductores (rotación
      // de turnos), por lo que NO se valida duplicado de placa.

      // Un solo registro en `usuarios`:
      // - sin placa -> ingreso por puerta (personal)
      // - con placa -> ingreso por placa (vehículo)
      if (widget.usuario == null) {
        await _supabase.insertarUsuario(usuario);
      } else {
        await _supabase.actualizarUsuario(usuario);
      }

      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _cargando = false;
        _error = 'Error al guardar: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final salir = await showDialog<bool>(
          context: context,
          builder: (_) => AlertDialog(
            title: const Text('Descartar cambios'),
            content: const Text(
              'Tenés cambios sin guardar. ¿Salir de todas formas?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Salir'),
              ),
            ],
          ),
        );
        if (salir == true && context.mounted) Navigator.pop(context);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            '${widget.usuario == null ? 'Ingresar' : 'Editar'} personal - ${widget.empresa.nombre}',
          ),
          backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Datos personales',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _nombreController,
                  decoration: const InputDecoration(
                    labelText: 'Nombre completo *',
                    prefixIcon: Icon(Icons.person),
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Ingresá el nombre'
                      : null,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _documentoController,
                  decoration: const InputDecoration(
                    labelText: 'Documento *',
                    prefixIcon: Icon(Icons.badge),
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Ingresá el documento'
                      : null,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _cargoController,
                  decoration: const InputDecoration(
                    labelText: 'Cargo',
                    prefixIcon: Icon(Icons.work),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _licenciaController,
                  decoration: const InputDecoration(
                    labelText: 'Licencia',
                    prefixIcon: Icon(Icons.card_membership),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _muelleController,
                  decoration: const InputDecoration(
                    labelText: 'Muelle',
                    prefixIcon: Icon(Icons.anchor),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _naveController,
                  decoration: const InputDecoration(
                    labelText: 'Nave',
                    prefixIcon: Icon(Icons.directions_boat),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Vehículo (opcional)',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _placaController,
                  decoration: const InputDecoration(
                    labelText: 'Placa (opcional)',
                    prefixIcon: Icon(Icons.directions_car),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _modeloController,
                  decoration: const InputDecoration(
                    labelText: 'Modelo (si hay placa)',
                    prefixIcon: Icon(Icons.directions_car_filled),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _colorController,
                  decoration: const InputDecoration(
                    labelText: 'Color (si hay placa)',
                    prefixIcon: Icon(Icons.palette),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),
                const SizedBox(height: 8),
                const Text(
                  'Fechas y vigencias',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
                ),
                const SizedBox(height: 8),
                _fechaTile(
                  label: 'Permiso desde',
                  valor: _permisoDesde,
                  onPick: () => _seleccionarFecha(
                    inicial: _permisoDesde,
                    onSelected: (f) => setState(() {
                      _permisoDesde = f;
                      _dirty = true;
                    }),
                  ),
                  onClear: () => setState(() => _permisoDesde = null),
                ),
                _fechaTile(
                  label: 'Permiso hasta',
                  valor: _permisoHasta,
                  onPick: () => _seleccionarFecha(
                    inicial: _permisoHasta,
                    onSelected: (f) => setState(() {
                      _permisoHasta = f;
                      _dirty = true;
                    }),
                  ),
                  onClear: () => setState(() => _permisoHasta = null),
                ),
                _fechaTile(
                  label: 'Vigencia PBIP',
                  valor: _vigenciaPbip,
                  onPick: () => _seleccionarFecha(
                    inicial: _vigenciaPbip,
                    onSelected: (f) => setState(() {
                      _vigenciaPbip = f;
                      _dirty = true;
                    }),
                  ),
                  onClear: () => setState(() => _vigenciaPbip = null),
                ),
                _fechaTile(
                  label: 'Vigencia Seg. Portuaria',
                  valor: _vigenciaSegurPort,
                  onPick: () => _seleccionarFecha(
                    inicial: _vigenciaSegurPort,
                    onSelected: (f) => setState(() {
                      _vigenciaSegurPort = f;
                      _dirty = true;
                    }),
                  ),
                  onClear: () => setState(() => _vigenciaSegurPort = null),
                ),
                const SizedBox(height: 8),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _error!,
                    style: const TextStyle(color: Colors.red, fontSize: 14),
                  ),
                ],
                const SizedBox(height: 24),
                SizedBox(
                  height: 50,
                  child: ElevatedButton.icon(
                    onPressed: _cargando ? null : _guardar,
                    icon: _cargando
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.save),
                    label: Text(
                      _cargando
                          ? 'Guardando...'
                          : (widget.usuario == null
                                ? 'Guardar persona'
                                : 'Actualizar persona'),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextButton(
                  onPressed: _cargando ? null : () => Navigator.pop(context),
                  child: const Text('Cancelar'),
                ),
              ],
            ),
          ),
        ),
      ),
    ); // PopScope
  }

  Widget _fechaTile({
    required String label,
    required DateTime? valor,
    required VoidCallback onPick,
    required VoidCallback onClear,
  }) {
    return Card(
      child: ListTile(
        leading: const Icon(Icons.calendar_today),
        title: Text(label),
        subtitle: Text(_fmt(valor)),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (valor != null)
              IconButton(
                icon: const Icon(Icons.clear, size: 18),
                onPressed: onClear,
              ),
            IconButton(
              icon: const Icon(Icons.edit_calendar),
              onPressed: onPick,
            ),
          ],
        ),
      ),
    );
  }
}
