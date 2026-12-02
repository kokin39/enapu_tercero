import 'package:flutter/material.dart';
import '../models/empresa.dart';
import '../models/usuario.dart';

String _fmtFecha(DateTime? d) {
  if (d == null) return 'N/A';
  return '${d.day.toString().padLeft(2, '0')}-${d.month.toString().padLeft(2, '0')}-${d.year}';
}

String _fmtFechaHora(DateTime? d) {
  if (d == null) return 'N/A';
  final local = d.toLocal();
  final fecha = local.toIso8601String().split('T').first;
  final hh = local.hour.toString().padLeft(2, '0');
  final mm = local.minute.toString().padLeft(2, '0');
  return '$fecha $hh:$mm';
}

String _fmtTexto(String? valor) {
  if (valor == null || valor.trim().isEmpty) return 'N/A';
  return valor.trim();
}

/// Diálogo unificado para mostrar TODOS los campos de un [Usuario] tanto
/// desde "Ingreso por Puerta" como desde "Ingreso por Placa".
Future<void> mostrarDetalleUsuarioDialog(
  BuildContext context, {
  required Usuario usuario,
  required Empresa empresa,
  VoidCallback? onEditar,
  VoidCallback? onEliminar,
}) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(usuario.nombreCompleto),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _filaEstado(
                'Estado general',
                usuario.vigente
                    ? 'Vigente'
                    : (!usuario.activo ? 'Inactivo' : 'Fuera de fecha'),
                usuario.vigente ? Colors.green : Colors.red,
              ),
              _filaEstado(
                'Vigencia PBIP',
                usuario.vigenciaPbip == null
                    ? 'Sin fecha (Vigente)'
                    : '${_fmtFecha(usuario.vigenciaPbip)} (${usuario.vigentePbip ? 'Vigente' : 'Vencido'})',
                usuario.vigenciaPbip == null
                    ? Colors.grey
                    : (usuario.pbipPorVencer ? Colors.amber : (usuario.vigentePbip ? Colors.green : Colors.red)),
              ),
              _filaEstado(
                'Vigencia Seg. Portuaria',
                usuario.vigenciaSegurPort == null
                    ? 'Sin fecha (Vigente)'
                    : '${_fmtFecha(usuario.vigenciaSegurPort)} (${usuario.vigenteSegurPort ? 'Vigente' : 'Vencido'})',
                usuario.vigenciaSegurPort == null
                    ? Colors.grey
                    : (usuario.segPortPorVencer ? Colors.amber : (usuario.vigenteSegurPort ? Colors.green : Colors.red)),
              ),
              const Divider(height: 20),
              _filaDato('Empresa', empresa.nombre),
              _filaDato('Documento', usuario.documento),
              _filaDato('Registro activo', usuario.activo ? 'Sí' : 'No'),
              _filaDato('Cargo', _fmtTexto(usuario.cargo)),
              _filaDato('Licencia', _fmtTexto(usuario.licencia)),
              _filaDato('Muelle', _fmtTexto(usuario.muelle)),
              _filaDato('Nave', _fmtTexto(usuario.nave)),
              _filaDato('Permiso desde', _fmtFecha(usuario.permisoDesde)),
              Row(
                children: [
                  Icon(usuario.vigente ? Icons.check_circle : Icons.cancel,
                      color: usuario.vigente ? Colors.green : Colors.red, size: 18),
                  const SizedBox(width: 6),
                  Expanded(child: _filaDato('Permiso hasta', _fmtFecha(usuario.permisoHasta))),
                ],
              ),
              const Divider(height: 20),
              _filaDato('Placa', _fmtTexto(usuario.placa)),
              _filaDato('Modelo', _fmtTexto(usuario.modelo)),
              _filaDato('Color', _fmtTexto(usuario.color)),
              const Divider(height: 20),
              _filaDato('Creado en', _fmtFechaHora(usuario.creadoEn)),

            ],
          ),
        ),
      ),
      actions: [
        if (onEliminar != null)
          TextButton(
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            onPressed: () {
              Navigator.pop(dialogContext);
              onEliminar();
            },
            child: const Text('Eliminar'),
          ),
        if (onEditar != null)
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              onEditar();
            },
            child: const Text('Editar'),
          ),
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text('Cerrar'),
        ),
      ],
    ),
  );
}

Widget _filaDato(String label, String valor) {
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 150,
          child: Text(
            label,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
        Expanded(child: Text(valor)),
      ],
    ),
  );
}

Widget _filaEstado(String label, String valor, Color color) {
  final IconData icono = color == Colors.green
      ? Icons.check_circle
      : (color == Colors.red ? Icons.cancel : Icons.help_outline);
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 150,
          child: Text(
            label,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
        Icon(icono, color: color, size: 18),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            valor,
            style: TextStyle(color: color, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
}
