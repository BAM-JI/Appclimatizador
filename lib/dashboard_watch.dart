import 'package:flutter/material.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:google_fonts/google_fonts.dart';
import 'theme_colors.dart';

class DashboardWatch extends StatefulWidget {
  const DashboardWatch({super.key});

  @override
  State<DashboardWatch> createState() => _DashboardWatchState();
}

class _DashboardWatchState extends State<DashboardWatch> {
  final DatabaseReference _dbRef = FirebaseDatabase.instance.ref().child(
    'dispositivo_esp32',
  );
  final PageController _pageController = PageController();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgDark,
      body: StreamBuilder(
        stream: _dbRef.onValue,
        builder: (context, AsyncSnapshot<DatabaseEvent> snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Text(
                'Error Cloud',
                style: GoogleFonts.outfit(
                  color: Colors.redAccent,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            );
          }
          if (!snapshot.hasData || snapshot.data?.snapshot.value == null) {
            return const Center(
              child: CircularProgressIndicator(color: AppColors.heater),
            );
          }

          final Map<dynamic, dynamic> data =
              snapshot.data!.snapshot.value as Map<dynamic, dynamic>;
          final Map<dynamic, dynamic> sensor = data['sensor'] ?? {};
          final Map<dynamic, dynamic> actuadores = data['actuadores'] ?? {};
          final Map<dynamic, dynamic> config = data['config'] ?? {};

          double temperatura =
              double.tryParse(sensor['temperatura']?.toString() ?? '0') ?? 0.0;
          double humidity =
              double.tryParse(sensor['humedad']?.toString() ?? '0') ?? 0.0;

          bool modoAuto = config['modo_automatico'] ?? false;
          bool calentadorOn = actuadores['calentador_onoff'] ?? false;
          int ventiladorPwm = actuadores['ventilador_pwm'] ?? 0;
          bool ventiladorOn = ventiladorPwm > 0;

          return PageView(
            controller: _pageController,
            children: [
              // 📊 PÁGINA 1: TELEMETRÍA AMBIENTAL REDISEÑADA EN TARJETA CENTRAL SIMÉTRICA
              _buildWatchContainer(
                title: 'Monitoreo',
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // Bloque Temperatura
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.thermostat_rounded,
                          color: temperatura >= 28.0
                              ? AppColors.heater
                              : AppColors.fan,
                          size: 22,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${temperatura.toStringAsFixed(1)} °C',
                          style: GoogleFonts.outfit(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textMain,
                          ),
                        ),
                      ],
                    ),
                    Text(
                      'Temperatura',
                      style: GoogleFonts.outfit(
                        fontSize: 11,
                        color: AppColors.textMuted,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 12),
                    // Bloque Humedad
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.water_drop_rounded,
                          color: Color(0xFF00E5FF),
                          size: 18,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${humidity.toStringAsFixed(0)} %',
                          style: GoogleFonts.outfit(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textMain,
                          ),
                        ),
                      ],
                    ),
                    Text(
                      'Humedad',
                      style: GoogleFonts.outfit(
                        fontSize: 11,
                        color: AppColors.textMuted,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),

              // ⚙️ PÁGINA 2: MODO DE OPERACIÓN SIMÉTRICO
              _buildWatchContainer(
                title: 'MODO DE OPERACIÓN',
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.brightness_auto_rounded,
                      color: modoAuto ? AppColors.auto : AppColors.iconDefault,
                      size: 28,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      modoAuto ? 'AUTOMÁTICO' : 'MANUAL',
                      style: GoogleFonts.outfit(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: modoAuto ? AppColors.auto : AppColors.textMain,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      modoAuto
                          ? 'El sistema controla el clima'
                          : 'Control manual activado',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.outfit(
                        color: AppColors.textMuted,
                        fontSize: 10,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Transform.scale(
                      scale: 0.8,
                      child: Switch(
                        value: modoAuto,
                        activeColor: AppColors.auto,
                        inactiveThumbColor: Colors.grey,
                        onChanged: (bool value) {
                          _dbRef.child('config').update({
                            'modo_automatico': value,
                          });
                        },
                      ),
                    ),
                  ],
                ),
              ),

              // 🔌 PÁGINA 3: PANEL DE ACTUADORES COMPACTO Y ALINEADO (SIN CORONA ROTA)
              _buildWatchContainer(
                title: 'PANEL DE CONTROL',
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // Fila Foco / Calefactor Balanceada
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.wb_incandescent_rounded,
                              color: calentadorOn
                                  ? AppColors.heater
                                  : AppColors.iconDefault,
                              size: 16,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'Calefactor',
                              style: GoogleFonts.outfit(
                                fontSize: 12,
                                color: AppColors.textMain,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        SizedBox(
                          height: 24,
                          width: 44,
                          child: Transform.scale(
                            scale: 0.75,
                            child: Switch(
                              value: calentadorOn,
                              activeColor: AppColors.heater,
                              onChanged: modoAuto
                                  ? null
                                  : (bool value) {
                                      _dbRef.child('actuadores').update({
                                        'calentador_onoff': value,
                                      });
                                    },
                            ),
                          ),
                        ),
                      ],
                    ),
                    
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 4.0),
                      child: Divider(color: AppColors.cardBorder, thickness: 0.5),
                    ),
                    // Fila Ventilador Totalmente Simétrica con Switch + Botones PWM
                    Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.air_rounded,
                                  color: ventiladorOn
                                      ? AppColors.fan
                                      : AppColors.iconDefault,
                                  size: 16,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'Ventilador',
                                  style: GoogleFonts.outfit(
                                    fontSize: 12,
                                    color: AppColors.textMain,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                            // --- AQUÍ ESTÁ EL SWITCH SOLICITADO ---
                            SizedBox(
                              height: 24,
                              width: 44,
                              child: Transform.scale(
                                scale: 0.75,
                                child: Switch(
                                  value: ventiladorOn,
                                  activeColor: AppColors.fan,
                                  onChanged: modoAuto
                                      ? null
                                      : (bool value) {
                                          // Al encenderlo va al 100% (255), al apagarlo va a 0%
                                          _dbRef.child('actuadores').update({
                                            'ventilador_pwm': value ? 255 : 0,
                                          });
                                        },
                                ),
                              ),
                            ),
                          ],
                        ),

                        // Si está encendido, mostramos abajo el control de velocidad centrado y simétrico
                        if (ventiladorOn) ...[
                          const SizedBox(height: 6),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Potencia: ${((ventiladorPwm / 255) * 100).round()}%',
                                style: GoogleFonts.outfit(
                                  fontSize: 11,
                                  color: AppColors.textMuted,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              Row(
                                children: [
                                  _buildWatchActionButton(
                                    icon: Icons.remove_rounded,
                                    color: Colors.redAccent,
                                    onPressed: modoAuto
                                        ? null
                                        : () {
                                            int nuevoPwm = (ventiladorPwm - 64)
                                                .clamp(0, 255);
                                            _dbRef.child('actuadores').update({
                                              'ventilador_pwm': nuevoPwm,
                                            });
                                          },
                                  ),
                                  const SizedBox(width: 6),
                                  _buildWatchActionButton(
                                    icon: Icons.add_rounded,
                                    color: Colors.greenAccent,
                                    onPressed:
                                        (modoAuto || ventiladorPwm >= 255)
                                        ? null
                                        : () {
                                            int nuevoPwm = (ventiladorPwm + 64)
                                                .clamp(0, 255);
                                            _dbRef.child('actuadores').update({
                                              'ventilador_pwm': nuevoPwm,
                                            });
                                          },
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  // Contenedor base que asegura que los widgets no toquen los bordes del círculo de Wear OS
  Widget _buildWatchContainer({required String title, required Widget child}) {
    return Center(
      child: Container(
        margin: const EdgeInsets.all(12),
        padding: const EdgeInsets.only(
          top: 18,
          bottom: 12,
          left: 16,
          right: 16,
        ),
        decoration: BoxDecoration(
          color: AppColors.cardBg,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: AppColors.cardBorder),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              title.toUpperCase(),
              style: GoogleFonts.outfit(
                fontSize: 9,
                color: AppColors.textMuted,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.5,
              ),
            ),
            const SizedBox(height: 4),
            const Divider(
              color: AppColors.cardBorder,
              thickness: 0.5,
              indent: 20,
              endIndent: 20,
            ),
            Expanded(child: Center(child: child)),
          ],
        ),
      ),
    );
  }

  // Helper para generar botones circulares táctiles idénticos y simétricos
  Widget _buildWatchActionButton({
    required IconData icon,
    required Color color,
    required VoidCallback? onPressed,
  }) {
    return Opacity(
      opacity: onPressed == null ? 0.3 : 1.0,
      child: GestureDetector(
        onTap: onPressed,
        child: Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: color.withOpacity(0.15),
            shape: BoxShape.circle,
            border: Border.all(color: color.withOpacity(0.5), width: 1),
          ),
          child: Icon(icon, color: color, size: 16),
        ),
      ),
    );
  }
}
