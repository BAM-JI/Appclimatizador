import 'package:flutter/material.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:google_fonts/google_fonts.dart';
import 'theme_colors.dart';

class DashboardTV extends StatefulWidget {
  const DashboardTV({super.key});

  @override
  State<DashboardTV> createState() => _DashboardTVState();
}

class _DashboardTVState extends State<DashboardTV> {
  final DatabaseReference _dbRef = FirebaseDatabase.instance.ref().child('dispositivo_esp32');
  
  bool _mostrarPanelPrincipal = false;
  int _screenIndex = 0; // 0: Monitoreo, 1: Panel de Control (Fusionado), 2: Historial

  // HISTORIAL LOCAL: Lista en memoria para almacenar lecturas y simular la gráfica
  final List<double> _historialTemperatura = [22.5, 23.0, 22.8, 23.4, 23.9];
  final List<double> _historialHumedad = [60.0, 61.0, 58.0, 62.0, 61.0];
  double _ultimaTempRegistrada = 0.0;
  double _ultimaHumRegistrada = 0.0; 

  // Nodos de enfoque estrictos para el D-Pad del Control Remoto
  final FocusNode _focusBotonIngresar = FocusNode();
  final FocusNode _focusTabMonitoreo = FocusNode();
  final FocusNode _focusTabPanel = FocusNode();
  final FocusNode _focusTabHistorial = FocusNode();
  
  final FocusNode _focusSwitchAuto = FocusNode();
  final FocusNode _focusSwitchCalentador = FocusNode();
  final FocusNode _focusSliderVentilador = FocusNode();

  @override
  void dispose() {
    _focusBotonIngresar.dispose();
    _focusTabMonitoreo.dispose();
    _focusTabPanel.dispose();
    _focusTabHistorial.dispose();
    _focusSwitchAuto.dispose();
    _focusSwitchCalentador.dispose();
    _focusSliderVentilador.dispose();
    super.dispose();
  }

  // Registra localmente los cambios de temperatura para la gráfica
 // Registra localmente los cambios de temperatura y humedad para las gráficas
  void _actualizarHistorialLocal(double nuevaTemp, double nuevaHum) {
    bool huboCambio = false;

    if (nuevaTemp != _ultimaTempRegistrada && nuevaTemp > 0.0) {
      _ultimaTempRegistrada = nuevaTemp;
      if (_historialTemperatura.length >= 8) {
        _historialTemperatura.removeAt(0);
      }
      _historialTemperatura.add(nuevaTemp);
      huboCambio = true;
    }

    if (nuevaHum != _ultimaHumRegistrada && nuevaHum > 0.0) {
      _ultimaHumRegistrada = nuevaHum;
      if (_historialHumedad.length >= 8) {
        _historialHumedad.removeAt(0);
      }
      _historialHumedad.add(nuevaHum);
      huboCambio = true;
    }

    if (huboCambio) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0C14),
      body: StreamBuilder(
        stream: _dbRef.onValue,
        builder: (context, AsyncSnapshot<DatabaseEvent> snapshot) {
          if (!snapshot.hasData || snapshot.data?.snapshot.value == null) {
            return const Center(child: CircularProgressIndicator(color: AppColors.heater));
          }

          final Map<dynamic, dynamic> data = snapshot.data!.snapshot.value as Map<dynamic, dynamic>;
          final Map<dynamic, dynamic> sensor = data['sensor'] ?? {};
          final Map<dynamic, dynamic> actuadores = data['actuadores'] ?? {};
          final Map<dynamic, dynamic> config = data['config'] ?? {};

          double temperatura = double.tryParse(sensor['temperatura']?.toString() ?? '0') ?? 0.0;
          double humedad = double.tryParse(sensor['humedad']?.toString() ?? '0') ?? 0.0;
          bool modoAuto = config['modo_automatico'] ?? false;
          bool calentadorOn = actuadores['calentador_onoff'] ?? false;
          int ventiladorPwm = actuadores['ventilador_pwm'] ?? 0;
          bool ventiladorOn = ventiladorPwm > 0;

          // Disparador del historial local
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _actualizarHistorialLocal(temperatura, humedad);
          });

          if (!_mostrarPanelPrincipal) {
            return _buildPantallaInicio();
          }

          return Column(
            children: [
              _buildMenuSuperiorPremium(),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(24.0),
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 250),
                    child: IndexedStack(
                      key: ValueKey<int>(_screenIndex),
                      index: _screenIndex,
                      children: [
                        _buildPantallaMonitoreoEstilizada(temperatura, humedad),
                        _buildPantallaControlFusionada(calentadorOn, ventiladorPwm, ventiladorOn, modoAuto),
                        _buildPantallaHistorialEstilizada(),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  // PANTALLA 1: SPLASH INICIAL
  Widget _buildPantallaInicio() {
    return Container(
      decoration: const BoxDecoration(
        gradient: RadialGradient(colors: [Color(0xFF1A1F38), Color(0xFF0A0C14)], radius: 1.2),
      ),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(color: Colors.white.withOpacity(0.03), shape: BoxShape.circle, border: Border.all(color: Colors.white10)),
              child: const Icon(Icons.home_work_rounded, size: 100, color: AppColors.auto),
            ),
            const SizedBox(height: 24),
            Text('SISTEMA CLIMATIZADOR CENTRAL', style: GoogleFonts.outfit(fontSize: 28, fontWeight: FontWeight.bold, color: Colors.white, letterSpacing: 2)),
            const SizedBox(height: 8),
            Text('Ecosistema IoT listo - Conectado con ESP32', style: GoogleFonts.outfit(fontSize: 16, color: AppColors.textMuted)),
            const SizedBox(height: 40),
            Focus(
              focusNode: _focusBotonIngresar,
              autofocus: true,
              child: Builder(
                builder: (context) {
                  final bool hasFocus = Focus.of(context).hasFocus;
                  return InkWell(
                    onTap: () => setState(() => _mostrarPanelPrincipal = true),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 20),
                      decoration: BoxDecoration(
                        color: hasFocus ? AppColors.auto : const Color(0xFF1E2235),
                        borderRadius: BorderRadius.circular(50),
                        border: Border.all(color: hasFocus ? Colors.white : AppColors.cardBorder, width: 2),
                      ),
                      child: Text('INGRESAR AL PANEL', style: GoogleFonts.outfit(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  // MENÚ SUPERIOR PREMIUM (Cambio automático al ganar foco)
  Widget _buildMenuSuperiorPremium() {
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFF111422),
        border: Border(bottom: BorderSide(color: Color(0xFF1E2235), width: 1)),
      ),
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 40),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text('CLIMA PANEL', style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: 1.5)),
          Row(
            children: [
              _buildTabItem(0, 'Monitoreo', _focusTabMonitoreo, _focusSwitchAuto),
              const SizedBox(width: 12),
              _buildTabItem(1, 'Panel de Control', _focusTabPanel, _focusSwitchAuto),
              const SizedBox(width: 12),
              _buildTabItem(2, 'Historial', _focusTabHistorial, null),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTabItem(int index, String label, FocusNode current, FocusNode? nextDown) {
    final bool seleccionado = _screenIndex == index;
    return Focus(
      focusNode: current,
      onFocusChange: (hasFocus) {
        // SOLUCIÓN UX: Al pasar el cursor, cambia de pantalla de inmediato sin dar OK
        if (hasFocus) {
          setState(() => _screenIndex = index);
        }
      },
      onKey: (node, event) {
        // Regla: Flecha abajo salta directo a los actuadores
        if (event.runtimeType.toString() == 'RawKeyDownEvent' && event.logicalKey.keyLabel == 'Arrow Down') {
          if (nextDown != null) nextDown.requestFocus();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: Builder(
        builder: (context) {
          final bool hasFocus = Focus.of(context).hasFocus;
          return AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            decoration: BoxDecoration(
              color: hasFocus ? Colors.white.withOpacity(0.1) : (seleccionado ? AppColors.auto.withOpacity(0.15) : Colors.transparent),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: hasFocus ? AppColors.auto : (seleccionado ? AppColors.auto.withOpacity(0.3) : Colors.transparent), width: 1.5),
            ),
            child: Text(
              label,
              style: GoogleFonts.outfit(fontSize: 14, fontWeight: FontWeight.bold, color: seleccionado ? Colors.white : AppColors.textMuted),
            ),
          );
        },
      ),
    );
  }

  // PANTALLA 2: MONITOREO AMBIENTAL
  Widget _buildPantallaMonitoreoEstilizada(double temp, double hum) {
    return Center(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _buildGaugeCard(title: 'TEMPERATURA', value: '${temp.toStringAsFixed(1)} °C', progress: (temp / 50).clamp(0.0, 1.0), gradient: const [Colors.orangeAccent, Colors.redAccent], icon: Icons.thermostat_rounded),
          const SizedBox(width: 48),
          _buildGaugeCard(title: 'HUMEDAD AMBIENTAL', value: '${hum.toStringAsFixed(0)} %', progress: (hum / 100).clamp(0.0, 1.0), gradient: const [Color(0xFF00E5FF), Color(0xFF0083B0)], icon: Icons.water_drop_rounded),
        ],
      ),
    );
  }

  Widget _buildGaugeCard({required String title, required String value, required double progress, required List<Color> gradient, required IconData icon}) {
    return Container(
      width: 300,
      height: 320,
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(color: const Color(0xFF111422), borderRadius: BorderRadius.circular(32), border: Border.all(color: AppColors.cardBorder)),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            width: 140,
            height: 140,
            child: Stack(
              alignment: Alignment.center,
              children: [
                ShaderMask(
                  shaderCallback: (rect) => LinearGradient(colors: gradient).createShader(rect),
                  child: SizedBox(
                    width: 140,
                    height: 140,
                    child: CircularProgressIndicator(value: progress, strokeWidth: 12, backgroundColor: Colors.white.withOpacity(0.05), valueColor: const AlwaysStoppedAnimation<Color>(Colors.white)),
                  ),
                ),
                Icon(icon, color: gradient[0], size: 38),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Text(value, style: GoogleFonts.outfit(fontSize: 34, fontWeight: FontWeight.bold, color: Colors.white)),
          const SizedBox(height: 4),
          Text(title, style: GoogleFonts.outfit(fontSize: 11, color: AppColors.textMuted, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
        ],
      ),
    );
  }

  // PANTALLA 3 FUSIONADA: AUTOMÁTICO/MANUAL + CALEFACTOR + VENTILADOR INTERACTIVO
  Widget _buildPantallaControlFusionada(bool calefactor, int pwm, bool ventOn, bool auto) {
    return Center(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // 1. Tarjeta: Modo de Sistema
          _buildInteractiveControlCard(
            focusNode: _focusSwitchAuto,
            title: 'Modo de Sistema',
            isActivo: auto,
            activeColor: AppColors.auto,
            icon: Icons.tune_rounded,
            statusText: auto ? 'AUTOMÁTICO ACTIVE' : 'MANUAL CONTROL',
            onPressed: () => _dbRef.child('config').update({'modo_automatico': !auto}),
            onUp: () => _focusTabPanel.requestFocus(),
            onLeft: null, // Primera tarjeta, no va a la izquierda
            onRight: () => _focusSwitchCalentador.requestFocus(),
          ),
          const SizedBox(width: 24),

          // 2. Tarjeta: Calefactor / Foco
          _buildInteractiveControlCard(
            focusNode: _focusSwitchCalentador,
            title: 'Calefactor / Foco',
            isActivo: calefactor,
            activeColor: AppColors.heater,
            icon: Icons.local_fire_department_rounded,
            statusText: calefactor ? 'ON (Activado)' : 'OFF (Desactivado)',
            onPressed: auto ? null : () => _dbRef.child('actuadores').update({'calentador_onoff': !calefactor}),
            onUp: () => _focusTabPanel.requestFocus(),
            onLeft: () => _focusSwitchAuto.requestFocus(),
            onRight: () => _focusSliderVentilador.requestFocus(),
          ),
          const SizedBox(width: 24),

        // 3. Tarjeta: Motor Ventilador (SIMPLIFICADA: ON/OFF puro con botón central OK)
          _buildInteractiveControlCard(
            focusNode: _focusSliderVentilador,
            title: 'Motor Ventilador',
            isActivo: ventOn,
            activeColor: AppColors.fan,
            icon: Icons.wind_power_rounded,
            statusText: ventOn ? 'ON (Velocidad: 100%)' : 'OFF (Desactivado)',
            onUp: () => _focusTabPanel.requestFocus(),
            onLeft: () => _focusSwitchCalentador.requestFocus(),
            onRight: null, // Última tarjeta de la fila
            
            // Acción directa al presionar el botón OK del control remoto
            onPressed: auto ? null : () {
              // Si está encendido (pwm > 0), lo apaga a 0. Si está apagado, lo enciende a tope (255).
              int nuevoPwm = ventOn ? 0 : 255; 
              _dbRef.child('actuadores').update({'ventilador_pwm': nuevoPwm});
            },
            
            // Eliminamos la lógica compleja de las flechas izquierda/derecha
            onKeyCustom: null, 
            
            // Dejamos una barra visual estética fija al 100% o 0% que solo ilustre el estado
            child: Padding(
              padding: const EdgeInsets.only(top: 16.0),
              child: Container(
                width: 160,
                height: 8,
                decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(4)),
                alignment: Alignment.centerLeft,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  width: ventOn ? 160 : 0, // Llena la barra por completo si está encendido
                  height: 8,
                  decoration: BoxDecoration(color: AppColors.fan, borderRadius: BorderRadius.circular(4)),
                ),
              ),
            ),
          ), 
        ],
      ),
    );
  }

  // WIDGET CONSTRUCTOR ULTRA-CORREGIDO PARA ADMITIR EL BOTÓN OK CENTRAL DEL D-PAD
  Widget _buildInteractiveControlCard({
    required FocusNode focusNode,
    required String title,
    required bool isActivo,
    required Color activeColor,
    required IconData icon,
    required String statusText,
    required VoidCallback onUp,
    required VoidCallback? onLeft,
    required VoidCallback? onRight,
    VoidCallback? onPressed,
    KeyEventResult Function(RawKeyEvent)? onKeyCustom,
    Widget? child,
  }) {
    return Focus(
      focusNode: focusNode,
      onKey: (node, event) {
        if (event.runtimeType.toString() == 'RawKeyDownEvent') {
          // 1. CAPTURAR EL BOTÓN OK CENTRAL DEL CONTROL REMOTO (Select / Center)
          if (event.logicalKey.keyLabel == 'Select' || 
              event.logicalKey.keyLabel == 'Center' || 
              event.logicalKey.keyLabel == 'Enter') {
            if (onPressed != null) {
              onPressed(); // Ejecuta la acción de Firebase directamente
            }
            return KeyEventResult.handled; // Detiene el evento para que responda de inmediato
          }

          // 2. Navegación clásica con las flechas
          if (event.logicalKey.keyLabel == 'Arrow Up') {
            onUp();
            return KeyEventResult.handled;
          }
          if (event.logicalKey.keyLabel == 'Arrow Left' && onLeft != null) {
            onLeft();
            return KeyEventResult.handled;
          }
          if (event.logicalKey.keyLabel == 'Arrow Right' && onRight != null) {
            onRight();
            return KeyEventResult.handled;
          }
        }
        
        // Permite que la tarjeta del ventilador use sus controles personalizados de volumen/velocidad
        if (onKeyCustom != null) {
          return onKeyCustom(event);
        }
        return KeyEventResult.ignored;
      },
      child: Builder(
        builder: (context) {
          final bool hasFocus = Focus.of(context).hasFocus;
          return AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            width: 280,
            height: 250,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: hasFocus ? const Color(0xFF1E2235) : const Color(0xFF111422),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: hasFocus ? activeColor : AppColors.cardBorder, width: hasFocus ? 2.5 : 1.0),
              boxShadow: hasFocus ? [BoxShadow(color: activeColor.withOpacity(0.15), blurRadius: 20, offset: const Offset(0, 6))] : [],
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: isActivo ? activeColor : AppColors.textMuted, size: 36),
                const SizedBox(height: 12),
                Text(title, style: GoogleFonts.outfit(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.white)),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: isActivo ? activeColor.withOpacity(0.1) : Colors.white.withOpacity(0.02),
                    borderRadius: BorderRadius.circular(50),
                    border: Border.all(color: isActivo ? activeColor.withOpacity(0.3) : Colors.white10),
                  ),
                  child: Text(statusText, style: GoogleFonts.outfit(fontSize: 11, fontWeight: FontWeight.bold, color: isActivo ? activeColor : AppColors.textMuted)),
                ),
                if (child != null) child,
              ],
            ),
          );
        },
      ),
    );
   
  }

  // PANTALLA 4 CORREGIDA: HISTORIAL DE TEMPERATURA Y HUMEDAD LADO A LADO
  Widget _buildPantallaHistorialEstilizada() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: const Color(0xFF111422), 
        borderRadius: BorderRadius.circular(24), 
        border: Border.all(color: AppColors.cardBorder)
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Evolución Climática Local', style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)),
          Text('Historial de cambios detectados en la habitación (Últimos puntos registrados)', style: GoogleFonts.outfit(fontSize: 13, color: AppColors.textMuted)),
          const SizedBox(height: 24),
          Expanded(
            child: Row(
              children: [
                // GRÁFICA DE TEMPERATURA (LADO IZQUIERDO)
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(color: const Color(0xFF0A0C14), borderRadius: BorderRadius.circular(16)),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Temperatura (°C)', style: GoogleFonts.outfit(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.orangeAccent)),
                        const SizedBox(height: 16),
                        Expanded(
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: _historialTemperatura.map((temp) {
                              double alturaPorcentual = (temp * 4.5).clamp(20.0, 140.0);
                              return Column(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  Text('${temp.toStringAsFixed(1)}°', style: GoogleFonts.outfit(fontSize: 10, color: Colors.white70, fontWeight: FontWeight.bold)),
                                  const SizedBox(height: 6),
                                  Container(
                                    width: 20,
                                    height: alturaPorcentual,
                                    decoration: BoxDecoration(
                                      gradient: const LinearGradient(colors: [Colors.orange, Colors.redAccent], begin: Alignment.bottomCenter, end: Alignment.topCenter),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text('P${_historialTemperatura.indexOf(temp) + 1}', style: GoogleFonts.outfit(fontSize: 9, color: AppColors.textMuted)),
                                ],
                              );
                            }).toList(),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 20),
                // GRÁFICA DE HUMEDAD (LADO DERECHO)
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(color: const Color(0xFF0A0C14), borderRadius: BorderRadius.circular(16)),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Humedad Relativa (%)', style: GoogleFonts.outfit(fontSize: 14, fontWeight: FontWeight.bold, color: const Color(0xFF00E5FF))),
                        const SizedBox(height: 16),
                        Expanded(
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: _historialHumedad.map((hum) {
                              double alturaPorcentual = (hum * 1.8).clamp(20.0, 140.0); // Ajuste de escala para porcentaje
                              return Column(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  Text('${hum.toStringAsFixed(0)}%', style: GoogleFonts.outfit(fontSize: 10, color: Colors.white70, fontWeight: FontWeight.bold)),
                                  const SizedBox(height: 6),
                                  Container(
                                    width: 20,
                                    height: alturaPorcentual,
                                    decoration: BoxDecoration(
                                      gradient: const LinearGradient(colors: [Color(0xFF0083B0), Color(0xFF00E5FF)], begin: Alignment.bottomCenter, end: Alignment.topCenter),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text('P${_historialHumedad.indexOf(hum) + 1}', style: GoogleFonts.outfit(fontSize: 9, color: AppColors.textMuted)),
                                ],
                              );
                            }).toList(),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}