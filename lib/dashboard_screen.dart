import 'package:flutter/material.dart';
import 'package:firebase_database/firebase_database.dart';
import 'theme_colors.dart';
import 'custom_widgets.dart';
import 'asistente_panel.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final DatabaseReference _dbRef = FirebaseDatabase.instance.ref().child('dispositivo_esp32');
  

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgDark,
      appBar: AppBar(
        title: const Text(
          'CLIMATIZADOR IoT',
          style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.5, fontSize: 18),
        ),
        centerTitle: true,
        backgroundColor: const Color(0xFF16162A),
        elevation: 0,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(bottom: Radius.circular(16)),
        ),
      ),
      body: StreamBuilder(
        stream: _dbRef.onValue,
        builder: (context, AsyncSnapshot<DatabaseEvent> snapshot) {
          if (snapshot.hasError) {
            return const Center(child: Text('Error de conexión a la nube', style: TextStyle(color: AppColors.textMuted)));
          }
          if (!snapshot.hasData || snapshot.data?.snapshot.value == null) {
            return const Center(child: CircularProgressIndicator(color: AppColors.heater));
          }

          final Map<dynamic, dynamic> data = snapshot.data!.snapshot.value as Map<dynamic, dynamic>;
          final Map<dynamic, dynamic> sensor = data['sensor'] ?? {};
          final Map<dynamic, dynamic> actuadores = data['actuadores'] ?? {};
          final Map<dynamic, dynamic> config = data['config'] ?? {};

          double temperatura = double.tryParse(sensor['temperatura']?.toString() ?? '0') ?? 0.0;
          double humedad = double.tryParse(sensor['humedad']?.toString() ?? '0') ?? 0.0;
          String estado = sensor['estado']?.toString() ?? 'OK';
          
          bool modoAuto = config['modo_automatico'] ?? false;
          bool calentadorOn = actuadores['calentador_onoff'] ?? false;
          int ventiladorPwm = actuadores['ventilador_pwm'] ?? 0;
          bool ventiladorOn = ventiladorPwm > 0;

          return SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AsistenteVozPanel(dbRef: _dbRef),
                const SizedBox(height: 24),
                // --- BANNER DE ALERTA CRÍTICA ---
                if (estado == 'ERROR' || temperatura > 40.0)
                  Container(
                    padding: const EdgeInsets.all(16),
                    margin: const EdgeInsets.only(bottom: 24),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(colors: [Colors.redAccent, Colors.red]),
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [BoxShadow(color: Colors.red.withOpacity(0.4), blurRadius: 10, offset: const Offset(0, 4))],
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.gpp_bad_rounded, color: Colors.white, size: 28),
                        SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'ALARMA CRÍTICA ACTIVA\nVerifique el hardware del sistema.',
                            style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white, fontSize: 13),
                          ),
                        ),
                      ],
                    ),
                  ),

                // --- SECCIÓN: MONITOREO EN TIEMPO REAL ---
                _buildSectionTitle('Monitoreo Ambiental'),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _buildSensorCard(
                        title: 'Temperatura',
                        value: '${temperatura.toStringAsFixed(1)} °C',
                        icon: Icons.thermostat_rounded,
                        activeColor: temperatura >= 28.0 ? AppColors.heater : AppColors.fan,
                        isAlert: temperatura >= 28.0,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: _buildSensorCard(
                        title: 'Humedad',
                        value: '${humedad.toStringAsFixed(0)} %',
                        icon: Icons.water_drop_rounded,
                        activeColor: const Color(0xFF00E5FF),
                        isAlert: false,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 28),

                // --- SECCIÓN: MODO DE CONTROL  ---
                _buildSectionTitle('Modo de Operación'),
                const SizedBox(height: 12),
                ActuatorCard(
                  title: modoAuto ? 'Modo: Automático' : 'Modo: Manual',
                  icon: Icons.brightness_auto_rounded,
                  isActive: modoAuto,
                  activeColor: AppColors.auto,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        modoAuto ? 'El sistema controla el clima' : 'Control manual activado',
                        style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
                      ),
                      CustomToggleSwitch(
                        value: modoAuto,
                        activeColor: AppColors.auto,
                        onChanged: (bool value) {
                          _dbRef.child('config').update({'modo_automatico': value});
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 28),

                // --- SECCIÓN: CONTROL DE ACTUADORES ---
                _buildSectionTitle('Panel de Control'),
                const SizedBox(height: 12),

                // TARJETA PREMIUM: CALEFACTOR
                ActuatorCard(
                  title: 'Calefactor',
                  icon: Icons.wb_incandescent_rounded,
                  isActive: calentadorOn,
                  activeColor: AppColors.heater,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      IconContainer(
                        isActive: calentadorOn,
                        activeColor: AppColors.heater,
                        iconWidget: Icon(
                          Icons.local_fire_department_rounded,
                          size: 48,
                          color: calentadorOn ? AppColors.heater : AppColors.iconDefault,
                        ),
                      ),
                      CustomToggleSwitch(
                        value: calentadorOn,
                        activeColor: AppColors.heater,
                        onChanged: modoAuto ? null : (bool value) {
                          _dbRef.child('actuadores').update({'calentador_onoff': value});
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // TARJETA AVANZADA: VENTILADOR CON CONTROL INTEGRAL (SWITCH + SLIDER)
                ActuatorCard(
                  title: 'Ventilador',
                  icon: Icons.air_rounded,
                  isActive: ventiladorOn,
                  activeColor: AppColors.fan,
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          IconContainer(
                            isActive: ventiladorOn,
                            activeColor: AppColors.fan,
                            iconWidget: SpinningFanIcon(pwm: ventiladorPwm.toDouble()),
                          ),
                          CustomToggleSwitch(
                            value: ventiladorOn,
                            activeColor: AppColors.fan,
                            onChanged: modoAuto ? null : (bool value) {
                              _dbRef.child('actuadores').update({'ventilador_pwm': value ? 255 : 0});
                            },
                          ),
                        ],
                      ),
                      if (ventiladorOn) ...[
                        const SizedBox(height: 24),
                        const Divider(color: AppColors.cardBorder),
                        const SizedBox(height: 16),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Velocidad', style: TextStyle(fontSize: 12, color: AppColors.textMuted)),
                            Text('${((ventiladorPwm / 255) * 100).round()}%', style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.fan)),
                          ],
                        ),
                        SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            activeTrackColor: AppColors.fan,
                            inactiveTrackColor: AppColors.cardBorder,
                            thumbColor: AppColors.textMain,
                            overlayColor: AppColors.fan.withOpacity(0.2),
                          ),
                          child: Slider(
                            value: ventiladorPwm.toDouble(),
                            min: 0,
                            max: 255,
                            onChanged: modoAuto ? null : (double value) {
                              setState(() {
                                // Esto es solo visual mientras se arrastra, el widget no lo preserva a menos que actualicemos la BD
                                // Firebase lo actualizará mediante onChangeEnd
                              });
                            },
                            onChangeEnd: (double value) {
                              _dbRef.child('actuadores').update({'ventilador_pwm': value.toInt()});
                            },
                          ),
                        ),
                      ]
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title.toUpperCase(),
      textAlign: TextAlign.center,
      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: AppColors.textMuted, letterSpacing: 1.5),
    );
  }

  Widget _buildSensorCard({required String title, required String value, required IconData icon, required Color activeColor, required bool isAlert}) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.cardBorder),
        boxShadow: isAlert ? [BoxShadow(color: activeColor.withOpacity(0.15), blurRadius: 12, offset: const Offset(0, 4))] : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(title, style: const TextStyle(fontSize: 12, color: AppColors.textMuted, fontWeight: FontWeight.w600)),
              Icon(icon, color: activeColor, size: 24),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            value,
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: AppColors.textMain),
          ),
        ],
      ),
    );
  }
}