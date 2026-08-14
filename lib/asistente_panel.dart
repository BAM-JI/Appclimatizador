import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart';

import 'asistente_logica.dart';
import 'theme_colors.dart';

class AsistenteVozPanel extends StatefulWidget {
  final DatabaseReference dbRef;

  const AsistenteVozPanel({super.key, required this.dbRef});

  @override
  State<AsistenteVozPanel> createState() => _AsistenteVozPanelState();
}

class _AsistenteVozPanelState extends State<AsistenteVozPanel> {
  final SpeechToText _speech = SpeechToText();
  final FlutterTts _tts = FlutterTts();

  bool _listo = false;
  bool _escuchando = false;
  bool _hablando = false;
  bool _sesionActiva = false;
  bool _ocupado = false;
  String _localeId = 'es_MX';
  String _estado = 'Toca el microfono y habla';
  String _escuchado = '';
  String _respuesta = '';

  @override
  void initState() {
    super.initState();
    _iniciar();
  }

  @override
  void dispose() {
    _sesionActiva = false;
    _speech.stop();
    _tts.stop();
    super.dispose();
  }

  Future<void> _iniciar() async {
    final disponible = await _speech.initialize(
      onStatus: (status) {
        if (!mounted) return;
        if (status == 'done' || status == 'notListening') {
          setState(() => _escuchando = false);
          if (_sesionActiva && !_hablando && !_ocupado) {
            Future<void>.delayed(const Duration(milliseconds: 500), _escuchar);
          }
        }
      },
      onError: (error) {
        if (!mounted) return;
        setState(() {
          _escuchando = false;
          _estado = 'No te escuche bien. Toca el microfono otra vez.';
        });
      },
    );

    await _tts.setLanguage('es-MX');
    await _tts.setSpeechRate(0.47);
    await _tts.setVolume(1.0);
    await _tts.setPitch(1.0);

    final locales = await _speech.locales();
    if (locales.any((l) => l.localeId == 'es_MX')) {
      _localeId = 'es_MX';
    } else {
      final espanol = locales.where((l) => l.localeId.toLowerCase().startsWith('es'));
      if (espanol.isNotEmpty) {
        _localeId = espanol.first.localeId;
      }
    }

    _tts.setCompletionHandler(() {
      if (!mounted) return;
      setState(() => _hablando = false);
      if (_sesionActiva) {
        Future<void>.delayed(const Duration(milliseconds: 400), _escuchar);
      }
    });

    if (!mounted) return;
    setState(() {
      _listo = disponible;
      _estado = disponible
          ? 'Toca el microfono y habla'
          : 'El microfono no esta disponible en este dispositivo';
    });
  }

  Future<void> _alternarSesion() async {
    if (!_listo) return;
    if (_sesionActiva) {
      _sesionActiva = false;
      await _speech.stop();
      await _tts.stop();
      if (!mounted) return;
      setState(() {
        _escuchando = false;
        _hablando = false;
        _estado = 'Asistente en pausa. Toca el microfono para continuar.';
      });
      return;
    }

    _sesionActiva = true;
    await _hablar('Asistente del climatizador listo. Puedes hablar.');
  }

  Future<void> _escuchar() async {
    if (!_sesionActiva || !mounted || _hablando) return;
    await _speech.stop();
    setState(() {
      _escuchando = true;
      _estado = 'Escuchando... habla ahora';
    });

    await _speech.listen(
      localeId: _localeId,
      listenFor: const Duration(seconds: 8),
      pauseFor: const Duration(seconds: 2),
      partialResults: true,
      onResult: (result) {
        if (!mounted) return;
        setState(() => _escuchado = result.recognizedWords);
        if (result.finalResult &&
            result.recognizedWords.trim().isNotEmpty &&
            !_ocupado &&
            !_hablando) {
          _ocupado = true;
          _procesar(result.recognizedWords);
        }
      },
    );
  }

  Future<void> _procesar(String frase) async {
    _ocupado = true;
    await _speech.stop();
    if (mounted) setState(() => _escuchando = false);

    try {
      final intencion = identificarIntencion(frase);
      if (intencion == 'salir') {
        _sesionActiva = false;
        if (mounted) {
          setState(() {
            _respuesta = 'Hasta luego.';
            _estado = 'Sesion terminada';
          });
        }
        await _hablar('Hasta luego.');
        return;
      }

      Map<dynamic, dynamic>? datos;
      try {
        final snapshot = await widget.dbRef.get();
        if (snapshot.value is Map) {
          datos = Map<dynamic, dynamic>.from(snapshot.value as Map);
        }
      } catch (_) {
        datos = null;
      }

      if (esAccionActuador(intencion) && datos != null) {
        await widget.dbRef.child('config').update({'modo_automatico': false});
        if (intencion == 'prender_ventilador') {
          await widget.dbRef.child('actuadores').update({'ventilador_pwm': 255});
        } else if (intencion == 'apagar_ventilador') {
          await widget.dbRef.child('actuadores').update({'ventilador_pwm': 0});
        } else if (intencion == 'prender_calentador') {
          await widget.dbRef.child('actuadores').update({
            'calentador_onoff': true,
          });
        } else if (intencion == 'apagar_calentador') {
          await widget.dbRef.child('actuadores').update({
            'calentador_onoff': false,
          });
        }
      }

      var respuesta = responderConsulta(intencion, datos);
      if (intencion != 'desconocido') {
        respuesta = '$respuesta ${fraseMasAyuda()}';
      }

      if (mounted) {
        setState(() {
          _respuesta = respuesta;
          _estado = 'Respondiendo';
        });
      }
      await _hablar(respuesta);
    } finally {
      _ocupado = false;
    }
  }

  Future<void> _hablar(String texto) async {
    setState(() => _hablando = true);
    await _tts.stop();
    await _tts.speak(texto);
  }

  @override
  Widget build(BuildContext context) {
    final color = _escuchando
        ? AppColors.fan
        : (_hablando ? AppColors.auto : AppColors.heater);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.45)),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.12),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.record_voice_over_rounded, color: color, size: 18),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'ASISTENTE DE VOZ',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.2,
                    color: AppColors.textMuted,
                  ),
                ),
              ),
              Text(
                _sesionActiva ? 'ACTIVO' : 'EN PAUSA',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Center(
            child: GestureDetector(
              onTap: _listo ? _alternarSesion : null,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                width: 84,
                height: 84,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: color.withValues(alpha: 0.15),
                  border: Border.all(color: color, width: 2),
                ),
                child: Icon(
                  _escuchando ? Icons.mic_rounded : Icons.mic_none_rounded,
                  color: color,
                  size: 38,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            _estado,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.textMain, fontSize: 13),
          ),
          if (_escuchado.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              'Tu: $_escuchado',
              style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
            ),
          ],
          if (_respuesta.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Asistente: $_respuesta',
              style: const TextStyle(color: AppColors.textMain, fontSize: 12),
            ),
          ],
        ],
      ),
    );
  }
}
