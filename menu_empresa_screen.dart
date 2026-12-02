import 'package:flutter/material.dart';
import '../models/empresa.dart';
import '../theme/animaciones.dart';
import 'listado_usuarios_screen.dart';
import 'listado_vehiculos_screen.dart';
import 'agregar_usuario_screen.dart';

/// Pantalla 2: Dentro de una empresa, elegir entre Listado de Usuarios o Listado Vehicular.
class MenuEmpresaScreen extends StatelessWidget {
  final Empresa empresa;

  const MenuEmpresaScreen({super.key, required this.empresa});

  Future<void> _agregarPersonal(BuildContext context) async {
    final resultado = await Navigator.push<bool>(
      context,
      rutaPremium(AgregarUsuarioScreen(empresa: empresa)),
    );
    if (resultado == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Persona agregada correctamente')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar.large(
            title: Text(empresa.nombre),
            backgroundColor: cs.primary,
            foregroundColor: Colors.white,
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Seleccioná un listado',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Gestioná las personas y vehículos autorizados.',
                    style: TextStyle(color: Colors.grey.shade600),
                  ),
                  const SizedBox(height: 24),
                  _opcionLista(
                    context,
                    icon: Icons.door_front_door_rounded,
                    title: 'Ingreso por Puerta',
                    subtitle: 'Personas autorizadas',
                    color: const Color(0xFF2563EB),
                    onTap: () {
                      Navigator.push(
                        context,
                        rutaPremium(ListadoUsuariosScreen(empresa: empresa)),
                      );
                    },
                  ).entrarLista(context, index: 0),
                  const SizedBox(height: 12),
                  _opcionLista(
                    context,
                    icon: Icons.directions_car_rounded,
                    title: 'Ingreso Vehicular',
                    subtitle: 'Vehículos autorizados',
                    color: const Color(0xFF059669),
                    onTap: () {
                      Navigator.push(
                        context,
                        rutaPremium(ListadoVehiculosScreen(empresa: empresa)),
                      );
                    },
                  ).entrarLista(context, index: 1),
                  const SizedBox(height: 12),
                  _opcionLista(
                    context,
                    icon: Icons.person_add_alt_1_rounded,
                    title: 'Registrar personal',
                    subtitle: 'Agregar persona autorizada',
                    color: const Color(0xFFD97706),
                    onTap: () => _agregarPersonal(context),
                  ).entrarLista(context, index: 2),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _opcionLista(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.white,
      elevation: 1,
      shadowColor: Colors.black12,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color, size: 24),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: const TextStyle(
                            fontWeight: FontWeight.w600, fontSize: 16)),
                    const SizedBox(height: 2),
                    Text(subtitle,
                        style: TextStyle(
                            color: Colors.grey.shade600, fontSize: 13)),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: Colors.grey.shade400),
            ],
          ),
        ),
      ),
    );
  }
}
