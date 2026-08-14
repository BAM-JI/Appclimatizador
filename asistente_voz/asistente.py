"""
Asistente de voz del Climatizador IoT.

Recibe una orden por voz (o texto), consulta Firebase Realtime Database
y responde segun el dato encontrado. Las acciones (prender/apagar) se
escriben en los mismos nodos que usan el celular, el reloj, la TV y el ESP32.

Uso:
    pip install -r requirements.txt
    python asistente.py              # escucha y responde por voz (sin pulsar ENTER)
    python asistente.py --texto      # solo teclado (si el microfono falla)

Habla cuando quieras. Di "salir" o pulsa Ctrl+C para terminar.
"""

from __future__ import annotations

import argparse
import random
import re
import sys
import time

import requests

# ---------------------------------------------------------------------------
# Firebase — mismo proyecto y misma ruta que la app Flutter
# ---------------------------------------------------------------------------
DATABASE_URL = "https://climatizador-iot-default-rtdb.firebaseio.com"
NODO_DISPOSITIVO = "dispositivo_esp32"

# Umbrales de clima (alta: app celular a 28 °C / critica 40 °C)
UMBRAL_CALOR_ADVERTENCIA = 28.0
UMBRAL_CALOR_CRITICO = 40.0
UMBRAL_FRIO_ADVERTENCIA = 18.0
UMBRAL_FRIO_CRITICO = 12.0

FRASES_MAS_AYUDA = (
    "Te puedo ayudar en algo mas?",
    "Necesitas algo mas?",
    "En que mas te puedo ayudar?",
)
FRASES_REPETIR = (
    "Puedes repetir la pregunta?",
    "No te escuche bien. Puedes repetir la pregunta?",
    "No entendi. Puedes repetirla, por favor?",
)
NO_ENTENDI = "__NO_ENTENDI__"


# ===========================================================================
# 1. Consulta y escritura en Firebase Realtime Database (REST API)
# ===========================================================================
def consultar_firebase() -> dict | None:
    """Lee todo el nodo del ESP32. Devuelve None si no hay dato o hay error."""
    url = f"{DATABASE_URL}/{NODO_DISPOSITIVO}.json"
    try:
        respuesta = requests.get(url, timeout=8)
        respuesta.raise_for_status()
        datos = respuesta.json()
        if datos is None:
            return None
        return datos
    except requests.RequestException as error:
        print(f"  [Firebase] Error de conexion: {error}")
        return None


def escribir_firebase(ruta: str, valores: dict) -> bool:
    """Actualiza (PATCH) una ruta relativa dentro de dispositivo_esp32."""
    url = f"{DATABASE_URL}/{NODO_DISPOSITIVO}/{ruta}.json"
    try:
        respuesta = requests.patch(url, json=valores, timeout=8)
        respuesta.raise_for_status()
        return True
    except requests.RequestException as error:
        print(f"  [Firebase] No se pudo escribir: {error}")
        return False


def obtener_campo(datos: dict, *camino) -> object:
    """Recorre un camino de claves. Devuelve None si alguna no existe."""
    actual: object = datos
    for clave in camino:
        if not isinstance(actual, dict) or clave not in actual:
            return None
        actual = actual[clave]
    return actual


# ===========================================================================
# 2. Toma de decisiones: clasifica el estado en 3 respuestas posibles
# ===========================================================================
def leer_temperatura(datos: dict) -> float | None:
    valor = obtener_campo(datos, "sensor", "temperatura")
    if valor is None:
        return None
    try:
        return float(valor)
    except (TypeError, ValueError):
        return None


def tipo_alerta(temperatura: float) -> str | None:
    """None, 'calor', 'calor_critico', 'frio' o 'frio_critico'."""
    if temperatura > UMBRAL_CALOR_CRITICO:
        return "calor_critico"
    if temperatura >= UMBRAL_CALOR_ADVERTENCIA:
        return "calor"
    if temperatura < UMBRAL_FRIO_CRITICO:
        return "frio_critico"
    if temperatura < UMBRAL_FRIO_ADVERTENCIA:
        return "frio"
    return None


def clasificar_estado(datos: dict) -> str | None:
    """
    Devuelve 'normal', 'advertencia' o 'critico'.
    None si no hay temperatura ni estado en Firebase.
    """
    temperatura = leer_temperatura(datos)
    estado_sensor = obtener_campo(datos, "sensor", "estado")

    if temperatura is None and estado_sensor is None:
        return None

    estado_texto = str(estado_sensor or "").strip().upper()
    alerta = tipo_alerta(temperatura) if temperatura is not None else None

    if estado_texto in {"ERROR", "CRITICO", "CRÍTICO"} or alerta in {"calor_critico", "frio_critico"}:
        return "critico"
    if alerta in {"calor", "frio"}:
        return "advertencia"
    return "normal"


def respuesta_por_estado(nivel: str, temperatura: float | None) -> str:
    """Selecciona una de las tres respuestas del enunciado del profesor."""
    extra = ""
    if temperatura is not None:
        extra = f" La temperatura actual es de {temperatura:.1f} grados."

    detalle = ""
    if temperatura is not None:
        alerta = tipo_alerta(temperatura)
        if alerta == "calor":
            detalle = " La temperatura esta muy alta."
        elif alerta == "calor_critico":
            detalle = " La temperatura es critica, esta demasiado alta."
        elif alerta == "frio":
            detalle = " La temperatura esta muy baja."
        elif alerta == "frio_critico":
            detalle = " La temperatura es critica, esta demasiado baja."

    if nivel == "normal":
        return "El sistema funciona correctamente." + extra
    if nivel == "advertencia":
        return (
            "El sistema presenta una advertencia. Se recomienda verificarlo."
            + extra
            + detalle
        )
    if nivel == "critico":
        return "Atencion. El sistema se encuentra en estado critico." + extra + detalle
    return "No pude clasificar el estado del sistema."


def advertencia_por_temperatura(temperatura: float) -> str:
    """Frase de alerta si hace demasiado calor o demasiado frio."""
    alerta = tipo_alerta(temperatura)
    if alerta == "calor_critico":
        return " Advertencia: la temperatura es critica, esta demasiado alta. Revise el prototipo."
    if alerta == "calor":
        return " Advertencia: la temperatura esta muy alta."
    if alerta == "frio_critico":
        return " Advertencia: la temperatura es critica, esta demasiado baja. Revise el prototipo."
    if alerta == "frio":
        return " Advertencia: la temperatura esta muy baja."
    return ""


def forzar_modo_manual() -> None:
    """Las apps bloquean actuadores en automatico; el comando de voz pasa a manual."""
    escribir_firebase("config", {"modo_automatico": False})


# ===========================================================================
# 3. Identificar la consulta (intenciones en espanol)
# No hace falta la frase exacta: busca palabras clave e ignora cortesias.
# ===========================================================================
_ultimo_dispositivo = None

FRASES_RELLENO = (
    "me podrias decir",
    "me puedes decir",
    "me podrias",
    "me puedes",
    "puedes decirme",
    "podrias decirme",
    "me dirias",
    "me dices",
    "te puedo pedir",
    "quisiera saber",
    "quiero saber",
    "por favor",
    "porfa",
    "gracias",
    "de nada",
    "ahora si",
    "a ver",
    "oye",
    "bueno",
    "okay",
    "okey",
    "vale",
    "este",
    "digame",
    "dime",
    "decir",
    "ahora",
    "luego",
    "despues",
    "tambien",
    "entonces",
)


def normalizar(texto: str) -> str:
    texto = texto.lower().strip()
    reemplazos = (
        ("á", "a"),
        ("é", "e"),
        ("í", "i"),
        ("ó", "o"),
        ("ú", "u"),
        ("ü", "u"),
        ("ñ", "n"),
        ("¿", ""),
        ("?", ""),
        ("¡", ""),
        ("!", ""),
        (".", ""),
        (",", ""),
        (";", ""),
    )
    for origen, destino in reemplazos:
        texto = texto.replace(origen, destino)
    for relleno in FRASES_RELLENO:
        texto = texto.replace(relleno, " ")
    texto = re.sub(r"\s+", " ", texto)
    return texto.strip()


def _contiene(frase: str, *palabras: str) -> bool:
    return any(p in frase for p in palabras)


def identificar_intencion(texto: str) -> str:
    global _ultimo_dispositivo
    frase = normalizar(texto)

    if _contiene(frase, "salir", "adios", "terminar", "apagar asistente", "ya no", "nada mas", "eso es todo"):
        return "salir"
    if _contiene(frase, "ayuda", "comandos", "que puedes hacer", "que haces"):
        return "ayuda"
    if _contiene(frase, "estas listo", "esta listo", "listo", "hola", "buenos dias", "buenas"):
        return "saludo"

    apagar = _contiene(
        frase, "apaga", "apagar", "apagalo", "desactiva", "desactivar",
        "cierra", "deten", "para el", "quita", "off",
    )
    prender = _contiene(
        frase, "prende", "prender", "prendelo", "enciende", "encender",
        "enciendelo", "activa", "activar", "prendele", "echale", "pon el", "ponlo", "on",
    )

    ventilador = _contiene(frase, "ventilador", "abanico", "ventila", "fan")
    calentador = _contiene(frase, "calentador", "calefactor", "foco", "luz", "lampara")

    if ventilador:
        _ultimo_dispositivo = "ventilador"
    elif calentador:
        _ultimo_dispositivo = "calentador"

    dispositivo = "ventilador" if ventilador else ("calentador" if calentador else _ultimo_dispositivo)

    if (apagar or prender) and dispositivo:
        accion = "apagar" if apagar else "prender"
        return f"{accion}_{dispositivo}"

    if _contiene(frase, "humedad", "humedo", "humeda"):
        return "consultar_humedad"
    if _contiene(
        frase,
        "advertencia", "advertencias", "alerta", "alertas",
        "hace frio", "hace calor", "muy alta", "muy baja",
        "muy caliente", "muy fria", "muy frio",
    ):
        return "consultar_advertencia"
    if _contiene(
        frase,
        "temperatura", "grados", "calor", "frio", "clima",
        "caliente", "cuantos grados", "a cuanto", "que temperatura",
    ):
        return "consultar_temperatura"
    if _contiene(frase, "seguridad", "nivel de seguridad"):
        return "consultar_seguridad"
    if _contiene(
        frase,
        "estado del sistema",
        "estado del servidor",
        "como esta el laboratorio",
        "como esta el sistema",
        "cual es el estado",
        "como estamos",
        "todo bien",
        "estado",
    ):
        return "consultar_estado"

    return "desconocido"


# ===========================================================================
# 4. Ejecutar la intencion: consultar Firebase y decidir la respuesta
# ===========================================================================
def ejecutar_intencion(intencion: str) -> str:
    if intencion == "ayuda":
        return (
            "Puedes preguntarme la temperatura, la humedad o el estado del sistema. "
            "Tambien puedes decir: prende o apaga el ventilador, y prende o apaga el calentador."
        )

    if intencion == "saludo":
        return "Listo. Soy el asistente del climatizador. Dime que necesitas."

    if intencion == "desconocido":
        return random.choice(FRASES_REPETIR)

    datos = consultar_firebase()
    if datos is None:
        return "No pude consultar la informacion en Firebase. Verifica la conexion."

    if intencion == "consultar_temperatura":
        temperatura = leer_temperatura(datos)
        if temperatura is None:
            if obtener_campo(datos, "sensor", "temperatura") is None:
                return "El dato de temperatura no existe en Firebase."
            return "El dato de temperatura no es valido."
        mensaje = f"La temperatura actual es de {temperatura:.1f} grados."
        return mensaje + advertencia_por_temperatura(temperatura)

    if intencion == "consultar_advertencia":
        temperatura = leer_temperatura(datos)
        if temperatura is None:
            return "El dato de temperatura no existe en Firebase."
        alerta = advertencia_por_temperatura(temperatura)
        if alerta:
            return f"La temperatura actual es de {temperatura:.1f} grados.{alerta}"
        return (
            f"No hay advertencias. La temperatura es de {temperatura:.1f} grados, "
            "dentro del rango normal."
        )

    if intencion == "consultar_humedad":
        valor = obtener_campo(datos, "sensor", "humedad")
        if valor is None:
            return "El dato de humedad no existe en Firebase."
        try:
            humedad = float(valor)
        except (TypeError, ValueError):
            return "El dato de humedad no es valido."
        return f"La humedad actual es del {humedad:.0f} por ciento."

    if intencion == "consultar_estado":
        nivel = clasificar_estado(datos)
        if nivel is None:
            return "El dato de estado no existe en Firebase."
        return respuesta_por_estado(nivel, leer_temperatura(datos))

    if intencion == "consultar_seguridad":
        valor = obtener_campo(datos, "sistema", "seguridad")
        if valor is None:
            valor = obtener_campo(datos, "sensor", "seguridad")
        if valor is None:
            return "El dato de seguridad no existe en Firebase."
        return f"El nivel de seguridad es {valor}."

    if intencion == "prender_ventilador":
        forzar_modo_manual()
        if not escribir_firebase("actuadores", {"ventilador_pwm": 255}):
            return "No pude enviar la orden a Firebase."
        return "Listo. Encendi el ventilador al maximo. El cambio ya esta en Firebase."

    if intencion == "apagar_ventilador":
        forzar_modo_manual()
        if not escribir_firebase("actuadores", {"ventilador_pwm": 0}):
            return "No pude enviar la orden a Firebase."
        return "Listo. Apague el ventilador."

    if intencion == "prender_calentador":
        forzar_modo_manual()
        if not escribir_firebase("actuadores", {"calentador_onoff": True}):
            return "No pude enviar la orden a Firebase."
        return "Listo. Encendi el calentador."

    if intencion == "apagar_calentador":
        forzar_modo_manual()
        if not escribir_firebase("actuadores", {"calentador_onoff": False}):
            return "No pude enviar la orden a Firebase."
        return "Listo. Apague el calentador."

    return "No identifique la consulta."


# ===========================================================================
# 5. Voz: reconocimiento (SpeechRecognition) y respuesta (pyttsx3)
# En Windows el motor SAPI se queda mudo si se reutiliza; se crea uno nuevo
# en cada frase para que TODAS las respuestas se escuchen, no solo el saludo.
# ===========================================================================
_id_voz = None
_voz_detectada = False


def _elegir_voz(motor) -> None:
    global _id_voz, _voz_detectada
    if _voz_detectada:
        if _id_voz:
            motor.setProperty("voice", _id_voz)
        return
    _voz_detectada = True
    for voz in motor.getProperty("voices"):
        nombre = (voz.name or "").lower()
        idioma = ",".join(voz.languages).lower() if getattr(voz, "languages", None) else ""
        if any(clave in nombre or clave in idioma for clave in ("spanish", "espanol", "es-mx", "sabina", "helena")):
            _id_voz = voz.id
            motor.setProperty("voice", voz.id)
            return


def hablar(usar_voz: bool, texto: str) -> None:
    print(f"\n  ASISTENTE: {texto}\n")
    if not usar_voz:
        return
    try:
        import pyttsx3
    except ImportError:
        print("  Instala pyttsx3:  pip install pyttsx3")
        return

    motor = pyttsx3.init()
    try:
        motor.setProperty("rate", 175)
        _elegir_voz(motor)
        motor.say(texto)
        motor.runAndWait()
    finally:
        try:
            motor.stop()
        except Exception:
            pass
        del motor


def escuchar_microfono(reconocedor, fuente) -> str | None:
    try:
        import speech_recognition as sr
    except ImportError:
        print("  Instala SpeechRecognition:  pip install SpeechRecognition")
        return None

    print("  Escuchando... (habla ahora)")
    try:
        audio = reconocedor.listen(fuente, timeout=None, phrase_time_limit=7)
    except OSError as error:
        print(f"  No hay microfono disponible: {error}")
        return None
    except Exception as error:
        print(f"  Error de microfono: {error}")
        return None

    try:
        frase = reconocedor.recognize_google(audio, language="es-MX")
        print(f"  TE ESCUCHE: {frase}")
        return frase
    except sr.UnknownValueError:
        print("  No entendi el audio.")
        return NO_ENTENDI
    except sr.RequestError as error:
        print(f"  Error del servicio de voz: {error}")
        return None


# ===========================================================================
# 6. Interfaz del prototipo (para el video)
# ===========================================================================
BANNER = r"""
============================================================
   ASISTENTE DE VOZ  |  Climatizador IoT
   Firebase: climatizador-iot  /  dispositivo_esp32
============================================================
  Ordenes:
    - Estas listo?
    - Cual es la temperatura?
    - Cual es la humedad?
    - Cual es el estado del sistema?
    - Hay alguna advertencia?
    - Prende / apaga el ventilador
    - Prende / apaga el calentador
    - ayuda   |   salir (o Ctrl+C)
  Habla directo. No hace falta pulsar ENTER.
============================================================
"""


def mostrar_snapshot() -> None:
    datos = consultar_firebase()
    if not datos:
        print("  [Firebase] Sin datos.")
        return
    temp = obtener_campo(datos, "sensor", "temperatura")
    hum = obtener_campo(datos, "sensor", "humedad")
    estado = obtener_campo(datos, "sensor", "estado")
    pwm = obtener_campo(datos, "actuadores", "ventilador_pwm")
    calef = obtener_campo(datos, "actuadores", "calentador_onoff")
    print("  --- Lectura actual de Firebase ---")
    print(f"  temperatura : {temp}")
    print(f"  humedad     : {hum}")
    print(f"  estado      : {estado}")
    print(f"  ventilador  : {pwm}")
    print(f"  calentador  : {calef}")
    print("  ----------------------------------")


def procesar_frase(frase: str, usar_voz: bool) -> bool:
    """Ejecuta la orden. Devuelve False si el usuario quiere salir."""
    intencion = identificar_intencion(frase)
    print(f"  INTENCION : {intencion}")

    if intencion == "salir":
        hablar(usar_voz, "Hasta luego.")
        return False

    respuesta = ejecutar_intencion(intencion)
    if intencion == "desconocido":
        hablar(usar_voz, respuesta)
    else:
        hablar(usar_voz, f"{respuesta} {random.choice(FRASES_MAS_AYUDA)}")
    mostrar_snapshot()
    return True


def bucle_principal(solo_texto: bool) -> None:
    print(BANNER)
    mostrar_snapshot()

    usar_voz = not solo_texto
    if usar_voz:
        try:
            import pyttsx3  # noqa: F401
        except ImportError:
            print("  Instala pyttsx3:  pip install pyttsx3")
            usar_voz = False

    if solo_texto:
        hablar(False, "Asistente del climatizador listo. Escribe una orden.")
        while True:
            entrada = input("  > ").strip()
            if not entrada:
                print("  Escribe una orden o 'salir'.")
                continue
            if entrada.lower() in {"salir", "exit", "q"}:
                hablar(False, "Hasta luego.")
                break
            if not procesar_frase(entrada, usar_voz=False):
                break
        return

    try:
        import speech_recognition as sr
    except ImportError:
        print("  Instala SpeechRecognition:  pip install SpeechRecognition")
        return

    reconocedor = sr.Recognizer()
    reconocedor.pause_threshold = 0.8
    reconocedor.dynamic_energy_threshold = True

    with sr.Microphone() as fuente:
        print("  Calibrando microfono (un momento, silencio)...")
        reconocedor.adjust_for_ambient_noise(fuente, duration=0.8)
        hablar(usar_voz, "Asistente del climatizador listo. Puedes hablar.")
        time.sleep(0.4)

        while True:
            frase = escuchar_microfono(reconocedor, fuente)
            if frase == NO_ENTENDI:
                hablar(usar_voz, random.choice(FRASES_REPETIR))
                time.sleep(0.4)
                continue
            if not frase:
                continue
            if not procesar_frase(frase, usar_voz):
                break
            time.sleep(0.4)


def parsear_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="Asistente de voz del climatizador IoT")
    parser.add_argument(
        "--texto",
        action="store_true",
        help="No usa microfono ni altavoz; todo por teclado (util si PyAudio falla).",
    )
    return parser.parse_args()


if __name__ == "__main__":
    args = parsear_args()
    try:
        bucle_principal(solo_texto=args.texto)
    except KeyboardInterrupt:
        print("\n  Asistente detenido.")
        sys.exit(0)
