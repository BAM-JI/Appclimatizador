/// Misma lógica que el prototipo Python: voz → intención → Firebase → respuesta.
library;

const double umbralCalorAdvertencia = 28.0;
const double umbralCalorCritico = 40.0;
const double umbralFrioAdvertencia = 18.0;
const double umbralFrioCritico = 12.0;

const _frasesRelleno = [
  'me podrias decir',
  'me puedes decir',
  'me podrias',
  'me puedes',
  'puedes decirme',
  'podrias decirme',
  'me dirias',
  'me dices',
  'te puedo pedir',
  'quisiera saber',
  'quiero saber',
  'por favor',
  'porfa',
  'gracias',
  'de nada',
  'ahora si',
  'a ver',
  'oye',
  'bueno',
  'okay',
  'okey',
  'vale',
  'este',
  'digame',
  'dime',
  'decir',
  'ahora',
  'luego',
  'despues',
  'tambien',
  'entonces',
];

const _frasesRepetir = [
  'Puedes repetir la pregunta?',
  'No te escuche bien. Puedes repetir la pregunta?',
  'No entendi. Puedes repetirla, por favor?',
];

const _frasesMasAyuda = [
  'Te puedo ayudar en algo mas?',
  'Necesitas algo mas?',
  'En que mas te puedo ayudar?',
];

String? ultimoDispositivo;

String fraseParaRepetir() => (_frasesRepetir.toList()..shuffle()).first;

String fraseMasAyuda() => (_frasesMasAyuda.toList()..shuffle()).first;

String normalizar(String texto) {
  var t = texto.toLowerCase().trim();
  const acentos = {
    'á': 'a',
    'é': 'e',
    'í': 'i',
    'ó': 'o',
    'ú': 'u',
    'ü': 'u',
    'ñ': 'n',
    '¿': '',
    '?': '',
    '¡': '',
    '!': '',
    '.': '',
    ',': '',
    ';': '',
  };
  acentos.forEach((origen, destino) {
    t = t.replaceAll(origen, destino);
  });
  for (final relleno in _frasesRelleno) {
    t = t.replaceAll(relleno, ' ');
  }
  return t.replaceAll(RegExp(r'\s+'), ' ').trim();
}

bool _contiene(String frase, List<String> palabras) =>
    palabras.any(frase.contains);

String identificarIntencion(String texto) {
  final frase = normalizar(texto);

  if (_contiene(frase, [
    'salir',
    'adios',
    'terminar',
    'apagar asistente',
    'ya no',
    'nada mas',
    'eso es todo',
  ])) {
    return 'salir';
  }
  if (_contiene(frase, ['ayuda', 'comandos', 'que puedes hacer', 'que haces'])) {
    return 'ayuda';
  }
  if (_contiene(frase, [
    'estas listo',
    'esta listo',
    'listo',
    'hola',
    'buenos dias',
    'buenas',
  ])) {
    return 'saludo';
  }

  final apagar = _contiene(frase, [
    'apaga',
    'apagar',
    'apagalo',
    'desactiva',
    'desactivar',
    'cierra',
    'deten',
    'para el',
    'quita',
    'off',
  ]);
  final prender = _contiene(frase, [
    'prende',
    'prender',
    'prendelo',
    'enciende',
    'encender',
    'enciendelo',
    'activa',
    'activar',
    'prendele',
    'echale',
    'pon el',
    'ponlo',
    'on',
  ]);
  final ventilador = _contiene(frase, [
    'ventilador',
    'abanico',
    'ventila',
    'fan',
  ]);
  final calentador = _contiene(frase, [
    'calentador',
    'calefactor',
    'foco',
    'luz',
    'lampara',
  ]);

  if (ventilador) {
    ultimoDispositivo = 'ventilador';
  } else if (calentador) {
    ultimoDispositivo = 'calentador';
  }

  final dispositivo = ventilador
      ? 'ventilador'
      : (calentador ? 'calentador' : ultimoDispositivo);

  if ((apagar || prender) && dispositivo != null) {
    return '${apagar ? 'apagar' : 'prender'}_$dispositivo';
  }

  if (_contiene(frase, ['humedad', 'humedo', 'humeda'])) {
    return 'consultar_humedad';
  }
  if (_contiene(frase, [
    'advertencia',
    'advertencias',
    'alerta',
    'alertas',
    'hace frio',
    'hace calor',
    'muy alta',
    'muy baja',
    'muy caliente',
    'muy fria',
    'muy frio',
  ])) {
    return 'consultar_advertencia';
  }
  if (_contiene(frase, [
    'temperatura',
    'grados',
    'calor',
    'frio',
    'clima',
    'caliente',
    'cuantos grados',
    'a cuanto',
    'que temperatura',
  ])) {
    return 'consultar_temperatura';
  }
  if (_contiene(frase, ['seguridad', 'nivel de seguridad'])) {
    return 'consultar_seguridad';
  }
  if (_contiene(frase, [
    'estado del sistema',
    'estado del servidor',
    'como esta el laboratorio',
    'como esta el sistema',
    'cual es el estado',
    'como estamos',
    'todo bien',
    'estado',
  ])) {
    return 'consultar_estado';
  }

  return 'desconocido';
}

double? leerTemperatura(Map data) {
  final sensor = data['sensor'];
  if (sensor is! Map) return null;
  return double.tryParse(sensor['temperatura']?.toString() ?? '');
}

double? leerHumedad(Map data) {
  final sensor = data['sensor'];
  if (sensor is! Map) return null;
  return double.tryParse(sensor['humedad']?.toString() ?? '');
}

String? tipoAlerta(double temperatura) {
  if (temperatura > umbralCalorCritico) return 'calor_critico';
  if (temperatura >= umbralCalorAdvertencia) return 'calor';
  if (temperatura < umbralFrioCritico) return 'frio_critico';
  if (temperatura < umbralFrioAdvertencia) return 'frio';
  return null;
}

String advertenciaPorTemperatura(double temperatura) {
  switch (tipoAlerta(temperatura)) {
    case 'calor_critico':
      return ' Advertencia: la temperatura es critica, esta demasiado alta. Revise el prototipo.';
    case 'calor':
      return ' Advertencia: la temperatura esta muy alta.';
    case 'frio_critico':
      return ' Advertencia: la temperatura es critica, esta demasiado baja. Revise el prototipo.';
    case 'frio':
      return ' Advertencia: la temperatura esta muy baja.';
    default:
      return '';
  }
}

String clasificarEstado(Map data) {
  final temp = leerTemperatura(data);
  final sensor = data['sensor'];
  final estadoSensor = sensor is Map
      ? sensor['estado']?.toString().trim().toUpperCase()
      : null;
  final alerta = temp != null ? tipoAlerta(temp) : null;

  if (estadoSensor == 'ERROR' ||
      estadoSensor == 'CRITICO' ||
      estadoSensor == 'CRÍTICO' ||
      alerta == 'calor_critico' ||
      alerta == 'frio_critico') {
    return 'critico';
  }
  if (alerta == 'calor' || alerta == 'frio') return 'advertencia';
  return 'normal';
}

String respuestaPorEstado(String nivel, double? temperatura) {
  final extra = temperatura == null
      ? ''
      : ' La temperatura actual es de ${temperatura.toStringAsFixed(1)} grados.';
  var detalle = '';
  if (temperatura != null) {
    switch (tipoAlerta(temperatura)) {
      case 'calor':
        detalle = ' La temperatura esta muy alta.';
      case 'calor_critico':
        detalle = ' La temperatura es critica, esta demasiado alta.';
      case 'frio':
        detalle = ' La temperatura esta muy baja.';
      case 'frio_critico':
        detalle = ' La temperatura es critica, esta demasiado baja.';
    }
  }

  switch (nivel) {
    case 'normal':
      return 'El sistema funciona correctamente.$extra';
    case 'advertencia':
      return 'El sistema presenta una advertencia. Se recomienda verificarlo.$extra$detalle';
    case 'critico':
      return 'Atencion. El sistema se encuentra en estado critico.$extra$detalle';
    default:
      return 'No pude clasificar el estado del sistema.';
  }
}

String responderConsulta(String intencion, Map? data) {
  if (intencion == 'ayuda') {
    return 'Puedes preguntarme la temperatura, la humedad o el estado del sistema. Tambien puedes decir: prende o apaga el ventilador, y prende o apaga el calentador.';
  }
  if (intencion == 'saludo') {
    return 'Listo. Soy el asistente del climatizador. Dime que necesitas.';
  }
  if (intencion == 'desconocido') {
    return fraseParaRepetir();
  }
  if (intencion == 'salir') {
    return 'Hasta luego.';
  }
  if (data == null) {
    return 'No pude consultar la informacion en Firebase. Verifica la conexion.';
  }

  if (intencion == 'consultar_temperatura') {
    final temperatura = leerTemperatura(data);
    if (temperatura == null) {
      return 'El dato de temperatura no existe en Firebase.';
    }
    return 'La temperatura actual es de ${temperatura.toStringAsFixed(1)} grados.${advertenciaPorTemperatura(temperatura)}';
  }

  if (intencion == 'consultar_advertencia') {
    final temperatura = leerTemperatura(data);
    if (temperatura == null) {
      return 'El dato de temperatura no existe en Firebase.';
    }
    final alerta = advertenciaPorTemperatura(temperatura);
    if (alerta.isNotEmpty) {
      return 'La temperatura actual es de ${temperatura.toStringAsFixed(1)} grados.$alerta';
    }
    return 'No hay advertencias. La temperatura es de ${temperatura.toStringAsFixed(1)} grados, dentro del rango normal.';
  }

  if (intencion == 'consultar_humedad') {
    final humedad = leerHumedad(data);
    if (humedad == null) return 'El dato de humedad no existe en Firebase.';
    return 'La humedad actual es del ${humedad.toStringAsFixed(0)} por ciento.';
  }

  if (intencion == 'consultar_estado') {
    return respuestaPorEstado(clasificarEstado(data), leerTemperatura(data));
  }

  if (intencion == 'consultar_seguridad') {
    return 'El dato de seguridad no existe en Firebase.';
  }

  if (intencion == 'prender_ventilador') {
    return 'Listo. Encendi el ventilador al maximo. El cambio ya esta en Firebase.';
  }
  if (intencion == 'apagar_ventilador') {
    return 'Listo. Apague el ventilador.';
  }
  if (intencion == 'prender_calentador') {
    return 'Listo. Encendi el calentador.';
  }
  if (intencion == 'apagar_calentador') {
    return 'Listo. Apague el calentador.';
  }

  return fraseParaRepetir();
}

bool esAccionActuador(String intencion) =>
    intencion == 'prender_ventilador' ||
    intencion == 'apagar_ventilador' ||
    intencion == 'prender_calentador' ||
    intencion == 'apagar_calentador';
