import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'theme_colors.dart';

// 2. Tarjetas con Bordes Brillantes y Sombras (Glow Effect)
class ActuatorCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final bool isActive;
  final Color activeColor;
  final Widget child;

  const ActuatorCard({
    super.key,
    required this.title,
    required this.icon,
    required this.isActive,
    required this.activeColor,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      padding: const EdgeInsets.all(18.0),
      decoration: BoxDecoration(
        color: AppColors.cardBg,
        borderRadius: BorderRadius.circular(14.0),
        border: Border.all(
          color: isActive 
              ? activeColor.withOpacity(0.45) 
              : AppColors.cardBorder,
          width: 1.0,
        ),
        boxShadow: [
          if (isActive)
            BoxShadow(
              color: activeColor.withOpacity(0.15),
              blurRadius: 20.0,
              spreadRadius: 2.0,
            ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header de la tarjeta
          Row(
            children: [
              // El punto brillante
              Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  color: isActive ? activeColor : AppColors.iconDefault.withOpacity(0.5),
                  shape: BoxShape.circle,
                  boxShadow: isActive ? [
                    BoxShadow(
                      color: activeColor,
                      blurRadius: 6.0,
                    )
                  ] : [],
                ),
              ),
              const SizedBox(width: 8),
              Icon(icon, color: isActive ? activeColor : AppColors.textMuted, size: 16),
              const SizedBox(width: 8),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.5,
                  color: AppColors.textMain,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          // Contenido de la tarjeta
          Center(child: child),
        ],
      ),
    );
  }
}

// 3. El Contenedor Circular del Icono (Active vs Inactive)
class IconContainer extends StatelessWidget {
  final Widget iconWidget;
  final bool isActive;
  final Color activeColor;

  const IconContainer({
    super.key,
    required this.iconWidget,
    required this.isActive,
    required this.activeColor,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 400),
      width: 90,
      height: 90,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: isActive 
            ? activeColor.withOpacity(0.12) 
            : AppColors.iconCircleBg,
        boxShadow: [
          if (isActive)
            BoxShadow(
              color: activeColor.withOpacity(0.25),
              blurRadius: 24.0,
            )
        ],
      ),
      child: Center(child: iconWidget),
    );
  }
}

// 4. Animación del Ventilador (Física Real basada en PWM)
class SpinningFanIcon extends StatefulWidget {
  final double pwm; // Valor de 0 a 255
  
  const SpinningFanIcon({super.key, required this.pwm});
  
  @override
  State<SpinningFanIcon> createState() => _SpinningFanIconState();
}

class _SpinningFanIconState extends State<SpinningFanIcon> with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    );
    _updateSpeed();
  }

  @override
  void didUpdateWidget(SpinningFanIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pwm != widget.pwm) {
      _updateSpeed();
    }
  }

  void _updateSpeed() {
    if (widget.pwm <= 0) {
      _controller.stop();
    } else {
      double durationSeconds = 2.0 - (widget.pwm / 255.0) * 1.8;
      durationSeconds = durationSeconds.clamp(0.2, 2.0);
      
      _controller.duration = Duration(milliseconds: (durationSeconds * 1000).toInt());
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RotationTransition(
      turns: _controller,
      child: FaIcon(
        FontAwesomeIcons.fan,
        size: 38, // Un poco más pequeño porque los de FontAwesome tienen menos margen
        color: widget.pwm > 0 ? AppColors.fan : AppColors.iconDefault,
      ),
    );
  }
}

// 5. Interruptor Personalizado (El Toggle Switch "ON/OFF" con texto)
class CustomToggleSwitch extends StatelessWidget {
  final bool value;
  final ValueChanged<bool>? onChanged;
  final Color activeColor;

  const CustomToggleSwitch({
    super.key,
    required this.value,
    this.onChanged,
    required this.activeColor,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        if (onChanged != null) onChanged!(!value);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        width: 72,
        height: 30,
        padding: const EdgeInsets.symmetric(horizontal: 4.0),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(34),
          color: value ? activeColor.withOpacity(0.2) : const Color(0xFF2E303D),
          border: Border.all(
            color: value ? activeColor : Colors.transparent,
            width: 1.0,
          ),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Texto indicativo de fondo
            AnimatedAlign(
              duration: const Duration(milliseconds: 300),
              alignment: value ? Alignment.centerLeft : Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8.0),
                child: Text(
                  value ? "ON" : "OFF",
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: value ? activeColor : const Color(0xFF888888),
                  ),
                ),
              ),
            ),
            // Círculo deslizante
            AnimatedAlign(
              duration: const Duration(milliseconds: 300),
              alignment: value ? Alignment.centerRight : Alignment.centerLeft,
              child: Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: value ? activeColor : const Color(0xFF666666),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
