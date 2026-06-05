import 'package:flutter/material.dart';
import 'package:firebase_database/firebase_database.dart';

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
      backgroundColor: const Color(0xFF0F0F1E), // Fondo ultra dark premium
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
            return const Center(child: Text('Error de conexión a la nube', style: TextStyle(color: Colors.white70)));
          }
          if (!snapshot.hasData || snapshot.data?.snapshot.value == null) {
            return const Center(child: CircularProgressIndicator(color: Colors.amber));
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
                        activeColor: temperatura >= 28.0 ? Colors.orangeAccent : Colors.lightBlueAccent,
                        isAlert: temperatura >= 28.0,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: _buildSensorCard(
                        title: 'Humedad',
                        value: '${humedad.toStringAsFixed(0)} %',
                        icon: Icons.water_drop_rounded,
                        activeColor: Colors.tealAccent,
                        isAlert: false,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 28),

                // --- SECCIÓN: MODO DE CONTROL  ---
                _buildSectionTitle('Modo de Operación'),
                const SizedBox(height: 12),
                Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFF16162A),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: modoAuto ? Colors.green.withOpacity(0.5) : Colors.transparent),
                  ),
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                    leading: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: modoAuto ? Colors.green.withOpacity(0.1) : Colors.white10,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.brightness_auto_rounded, 
                        color: modoAuto ? Colors.greenAccent : Colors.grey,
                      ),
                    ),
                    title: Text(modoAuto ? 'Modo: Automático' : 'Modo: Manual', style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text(
                      modoAuto ? 'gestionando el clima':'',
                      style: const TextStyle(color: Colors.white54, fontSize: 12),
                    ),
                    trailing: Switch(
                      value: modoAuto,
                      activeColor: Colors.greenAccent,
                      onChanged: (bool value) {
                        _dbRef.child('config').update({'modo_automatico': value});
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 28),

                // --- SECCIÓN: CONTROL DE ACTUADORES ---
                _buildSectionTitle('Panel de Control'),
                const SizedBox(height: 12),

                // TARJETA PREMIUM: CALEFACTOR
                Container(
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: calentadorOn ? const Color(0xFF2A1C16) : const Color(0xFF16162A),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: calentadorOn ? Colors.orangeAccent.withOpacity(0.3) : Colors.transparent),
                  ),
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                    leading: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: calentadorOn ? Colors.orange.withOpacity(0.2) : Colors.white10,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(Icons.wb_incandescent_rounded, color: calentadorOn ? Colors.orangeAccent : Colors.grey, size: 28),
                    ),
                    title: const Text('Calefactor ', style: TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text(calentadorOn ? 'Estado: ENCENDIDO' : 'Estado: APAGADO', style: const TextStyle(fontSize: 12, color: Colors.white54)),
                    trailing: Switch(
                      value: calentadorOn,
                      activeColor: Colors.orangeAccent,
                      onChanged: modoAuto ? null : (bool value) {
                        _dbRef.child('actuadores').update({'calentador_onoff': value});
                      },
                    ),
                  ),
                ),

                // TARJETA AVANZADA: VENTILADOR CON CONTROL INTEGRAL (SWITCH + SLIDER)
                Container(
                  decoration: BoxDecoration(
                    color: ventiladorOn ? const Color(0xFF16222A) : const Color(0xFF16162A),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: ventiladorOn ? Colors.lightBlueAccent.withOpacity(0.3) : Colors.transparent),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(20.0),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: ventiladorOn ? Colors.lightBlue.withOpacity(0.2) : Colors.white10,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Icon(Icons.air_rounded, color: ventiladorOn ? Colors.lightBlueAccent : Colors.grey, size: 28),
                                ),
                                const SizedBox(width: 14),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text('Ventilador "', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                                    Text(
                                      ventiladorOn ? 'Potencia: ${((ventiladorPwm / 255) * 100).round()}%' : 'Estado: APAGADO',
                                      style: const TextStyle(fontSize: 12, color: Colors.white54),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            Switch(
                              value: ventiladorOn,
                              activeColor: Colors.lightBlueAccent,
                              onChanged: modoAuto ? null : (bool value) {
                                _dbRef.child('actuadores').update({'ventilador_pwm': value ? 255 : 0});
                              },
                            ),
                          ],
                        ),
                        if (ventiladorOn) ...[
                          const SizedBox(height: 16),
                          const Divider(color: Colors.white12),
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('Ajuste de Velocidad', style: TextStyle(fontSize: 12, color: Colors.white70)),
                              Text('${((ventiladorPwm / 255) * 100).round()}%', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.lightBlueAccent)),
                            ],
                          ),
                          Slider(
                            value: ventiladorPwm.toDouble(),
                            min: 0,
                            max: 255,
                            activeColor: Colors.lightBlueAccent,
                            inactiveColor: Colors.white10,
                            onChanged: modoAuto ? null : (double value) {
                              setState(() {
                                ventiladorPwm = value.toInt();
                              });
                            },
                            onChangeEnd: (double value) {
                              _dbRef.child('actuadores').update({'ventilador_pwm': value.toInt()});
                            },
                          ),
                        ]
                      ],
                    ),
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
      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: Colors.white38, letterSpacing: 1.5),
    );
  }

  Widget _buildSensorCard({required String title, required String value, required IconData icon, required Color activeColor, required bool isAlert}) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF16162A),
        borderRadius: BorderRadius.circular(20),
        boxShadow: isAlert ? [BoxShadow(color: activeColor.withOpacity(0.15), blurRadius: 12, offset: const Offset(0, 4))] : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(title, style: const TextStyle(fontSize: 12, color: Colors.white54, fontWeight: FontWeight.w600)),
              Icon(icon, color: activeColor, size: 24),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            value,
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: Colors.white),
          ),
        ],
      ),
    );
  }
}