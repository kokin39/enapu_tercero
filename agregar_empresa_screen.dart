import 'package:flutter/material.dart';
import '../services/supabase_service.dart';
import '../models/empresa.dart';

/// Pantalla para agregar una empresa / tercera nueva.
class AgregarEmpresaScreen extends StatefulWidget {
  const AgregarEmpresaScreen({super.key});

  @override
  State<AgregarEmpresaScreen> createState() => _AgregarEmpresaScreenState();
}

class _AgregarEmpresaScreenState extends State<AgregarEmpresaScreen> {
  final _supabase = SupabaseService();
  final _nombreController = TextEditingController();
  bool _cargando = false;
  String? _error;

  @override
  void dispose() {
    _nombreController.dispose();
    super.dispose();
  }

  Future<void> _guardarEmpresa() async {
    final nombre = _nombreController.text.trim();

    if (nombre.isEmpty) {
      setState(() => _error = 'Ingresá el nombre de la empresa');
      return;
    }

    setState(() {
      _cargando = true;
      _error = null;
    });

    try {
      final existente = await _supabase.buscarEmpresaPorNombre(nombre);
      if (existente != null) {
        setState(() {
          _cargando = false;
          _error = 'La empresa "$nombre" ya está registrada';
        });
        return;
      }

      final nuevaEmpresa = Empresa(nombre: nombre, activo: true);
      await _supabase.insertarEmpresa(nuevaEmpresa);

      if (!mounted) return;
      Navigator.pop(context, true); // true = se agregó una empresa
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _cargando = false;
        _error = 'Error al guardar empresa: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Agregar Empresa'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
      ),
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Nueva empresa / tercera',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            const Text(
              'Ingresá el nombre de la empresa que se va a autorizar '
              '(ej: Standar, DCJ, etc.).',
              style: TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 32),
            TextField(
              controller: _nombreController,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Nombre de la empresa',
                hintText: 'Ej: Standar',
                prefixIcon: Icon(Icons.business),
                border: OutlineInputBorder(),
              ),
              onSubmitted: (_) => _guardarEmpresa(),
            ),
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
                onPressed: _cargando ? null : _guardarEmpresa,
                icon: _cargando
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.save),
                label: Text(_cargando ? 'Guardando...' : 'Guardar empresa'),
              ),
            ),
            const SizedBox(height: 16),
            TextButton(
              onPressed: _cargando ? null : () => Navigator.pop(context),
              child: const Text('Cancelar'),
            ),
          ],
        ),
      ),
    );
  }
}
