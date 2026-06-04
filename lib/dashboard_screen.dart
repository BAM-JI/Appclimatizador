import 'package:flutter/material.dart';
import 'package:firebase_database/firebase_database.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  // Referencia exacta a la estructura de tus nodos en Firebase
  final DatabaseReference _dbRef = FirebaseDatabase.instance.ref().child(
    'dispositivo_esp32',
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Climatizador IoT'),
        centerTitle: true,
        backgroundColor: Colors.black12,
      ),
      body: StreamBuilder(
        // Escucha en tiempo real y de forma no bloqueante todo tu nodo
        stream: _dbRef.onValue,
        builder: (context, AsyncSnapshot<DatabaseEvent> snapshot) {
          if (snapshot.hasError) {
            return const Center(child: Text('Error de conexión a la nube'));
          }
          if (!snapshot.hasData || snapshot.data?.snapshot.value == null) {
            return const Center(child: CircularProgressIndicator());
          }

          // Mapeo del JSON de tu base de datos
          final Map<dynamic, dynamic> data =
              snapshot.data!.snapshot.value as Map<dynamic, dynamic>;

          final Map<dynamic, dynamic> sensor = data['sensor'] ?? {};
          final Map<dynamic, dynamic> actuadores = data['actuadores'] ?? {};
          final Map<dynamic, dynamic> config = data['config'] ?? {};

          // Conversión segura de tipos de datos
          double temperatura =
              double.tryParse(sensor['temperatura']?.toString() ?? '0') ?? 0.0;
          double humedad =
              double.tryParse(sensor['humedad']?.toString() ?? '0') ?? 0.0;
          String estado = sensor['estado']?.toString() ?? 'OK';

          bool modoAuto = config['modo_automatico'] ?? false;
          bool calentadorOn = actuadores['calentador_onoff'] ?? false;
          int ventiladorPwm = actuadores['ventilador_pwm'] ?? 0;

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Alerta visual si el ESP32 reporta un fallo físico o exceso de calor
                if (estado == 'ERROR' || temperatura > 40.0)
                  Container(
                    padding: const EdgeInsets.all(12),
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: Colors.redAccent,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.warning, color: Colors.white),
                        SizedBox(width: 10),
                        Text(
                          '¡ALARMA EN ESP32 CRÍTICA!',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),

                // Tarjetas de lectura de Sensores (Monitoreo)
                Row(
                  children: [
                    Expanded(
                      child: _buildDataCard(
                        title: 'Temperatura',
                        value: '${temperatura.toStringAsFixed(1)} °C',
                        icon: Icons.thermostat,
                        color: temperatura >= 28.0
                            ? Colors.orange
                            : Colors.blue,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: _buildDataCard(
                        title: 'Humedad',
                        value: '${humedad.toStringAsFixed(0)} %',
                        icon: Icons.water_drop,
                        color: Colors.cyan,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),

                // Switch de selección de Modo
                Card(
                  elevation: 4,
                  child: ListTile(
                    leading: Icon(
                      Icons.psychology,
                      color: modoAuto ? Colors.green : Colors.grey,
                    ),
                    title: const Text('Modo Automático'),
                    subtitle: Text(
                      modoAuto
                          ? 'El ESP32 calcula los actuadores'
                          : 'Modo Manual activado',
                    ),
                    trailing: Switch(
                      value: modoAuto,
                      onChanged: (bool value) {
                        _dbRef.child('config').update({
                          'modo_automatico': value,
                        });
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Panel de Actuadores (Escritura)
                Text(
                  'Panel de Control',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),

                // Control del Calentador
                Card(
                  color: calentadorOn ? Colors.orange.withOpacity(0.1) : null,
                  child: ListTile(
                    leading: Icon(
                      Icons.lightbulb,
                      color: calentadorOn ? Colors.yellow : Colors.grey,
                    ),
                    title: const Text('Calefactor (Foco)'),
                    trailing: Switch(
                      value: calentadorOn,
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

                // Control del Ventilador (Slider)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.toys,
                                  color: ventiladorPwm > 0
                                      ? Colors.blue
                                      : Colors.grey,
                                ),
                                const SizedBox(width: 16),
                                const Text('Velocidad Ventilador'),
                              ],
                            ),
                            Text('${((ventiladorPwm / 255) * 100).round()}%'),
                          ],
                        ),
                        Slider(
                          value: ventiladorPwm.toDouble(),
                          min: 0,
                          max: 255,
                          onChanged: modoAuto
                              ? null
                              : (double value) {
                                  setState(() {
                                    ventiladorPwm = value.toInt();
                                  });
                                },
                          onChangeEnd: (double value) {
                            // Sube el valor a Firebase solo al soltar para optimizar la red
                            _dbRef.child('actuadores').update({
                              'ventilador_pwm': value.toInt(),
                            });
                          },
                        ),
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

  Widget _buildDataCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return Card(
      elevation: 4,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            Icon(icon, size: 40, color: color),
            const SizedBox(height: 8),
            Text(
              title,
              style: const TextStyle(fontSize: 14, color: Colors.grey),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
    );
  }
}
