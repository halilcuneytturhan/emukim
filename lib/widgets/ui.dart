import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/palette.dart';
import 'faces.dart';
import 'surfaces.dart';

/// Ana düğme krem ve dolu; ikincil düğme cam gibi saydam.
class EmuButton extends StatelessWidget {
  const EmuButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.secondary = false,
    this.busy = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool secondary;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !busy;
    final fg = secondary ? EmuColors.ink : EmuColors.inkDark;
    final radius = BorderRadius.circular(32);
    return Pressable(
      onTap: enabled
          ? () {
              HapticFeedback.lightImpact();
              onPressed!();
            }
          : null,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 180),
        opacity: enabled || busy ? 1 : 0.38,
        child: Container(
          constraints: BoxConstraints(minHeight: secondary ? 56 : 64),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          alignment: Alignment.center,
          decoration: secondary
              ? glass(radius: 32, alpha: 0.08)
              : BoxDecoration(
                  borderRadius: radius,
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFFFFF6E9), EmuColors.play],
                  ),
                  boxShadow: [
                    if (enabled)
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.30),
                        blurRadius: 22,
                        offset: const Offset(0, 10),
                      ),
                  ],
                ),
          child: busy
              ? SizedBox.square(
                  dimension: 22,
                  child: CircularProgressIndicator(strokeWidth: 2.4, color: fg),
                )
              : FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    style: TextStyle(
                      color: fg,
                      fontWeight: FontWeight.w700,
                      fontSize: secondary ? 17 : 21,
                      letterSpacing: -0.3,
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}

/// Ekran iskeleti: gece zemini + güvenli alan + kaydırılabilir içerik.
class EmuPage extends StatelessWidget {
  const EmuPage({
    super.key,
    required this.child,
    this.bottom,
    this.fillMin,
    this.padding = const EdgeInsets.fromLTRB(20, 12, 20, 16),
    this.header,
  });

  final Widget child;
  final Widget? bottom;
  final Widget? header;

  /// Verilirse içerik ekranı tam doldurur (boşluk kalmaz); ekran bundan
  /// alçaksa (klavye açık, küçük telefon) kaydırılır.
  final double? fillMin;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    Widget scroller(Widget c) => SingleChildScrollView(
      padding: padding,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      child: c,
    );
    final min = fillMin;
    final body = min == null
        ? scroller(child)
        : LayoutBuilder(
            builder: (context, c) => scroller(
              SizedBox(
                height: math.max(min, c.maxHeight - padding.vertical),
                child: child,
              ),
            ),
          );
    return Scaffold(
      resizeToAvoidBottomInset: true,
      body: NightBackground(
        // Liste öğelerinin dokunma efektleri zeminin üstünde görünsün
        child: Material(
          type: MaterialType.transparency,
          child: SafeArea(
            child: Column(
              children: [
                ?header,
                Expanded(child: body),
                if (bottom != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
                    child: bottom,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class TopBar extends StatelessWidget {
  const TopBar({super.key, this.title, this.onClose, this.trailing});
  final String? title;
  final VoidCallback? onClose;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 12, 0),
      child: Row(
        children: [
          if (onClose != null)
            IconButton(
              tooltip: 'Kapat',
              onPressed: onClose,
              icon: const Icon(Icons.close_rounded, color: EmuColors.ink),
            )
          else
            const SizedBox(width: 12),
          if (title != null)
            Expanded(
              child: Text(
                title!,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
            )
          else
            const Spacer(),
          ?trailing,
        ],
      ),
    );
  }
}

/// Boş yer: "+" ile oyuncu ekle ya da arkadaş çağır.
class AddTile extends StatelessWidget {
  const AddTile({super.key, required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    excludeSemantics: true,
    child: Pressable(
      onTap: onTap,
      child: Container(
        decoration: glass(radius: 30, alpha: 0.04),
        padding: const EdgeInsets.all(8),
        alignment: Alignment.center,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: glass(radius: 28, alpha: 0.10),
                child: const Icon(
                  Icons.add_rounded,
                  size: 28,
                  color: EmuColors.play,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: EmuColors.inkSoft,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// "Telefonu Ece'ye ver" kapalı devir ekranı.
class HandoffView extends StatelessWidget {
  const HandoffView({
    super.key,
    required this.name,
    required this.face,
    required this.onReady,
    this.onMenu,
  });

  final String name;
  final int face;
  final VoidCallback onReady;
  final VoidCallback? onMenu;

  @override
  Widget build(BuildContext context) {
    return EmuPage(
      header: TopBar(onClose: onMenu),
      fillMin: 300,
      bottom: EmuButton(label: 'Benim!', onPressed: onReady),
      child: Column(
        children: [
          Expanded(child: FaceTile(face: face)),
          const SizedBox(height: 18),
          const SizedBox(
            height: 28,
            child: AutoText(
              'Telefonu',
              max: 19,
              weight: FontWeight.w500,
              color: EmuColors.inkSoft,
            ),
          ),
          SizedBox(
            height: 60,
            child: AutoText('${dativeName(name)} ver', max: 42),
          ),
        ],
      ),
    );
  }
}

/// Türkçe yönelme hâli eki: Ece'ye, Mert'e, Can'a, Zeynep'e.
String _dative(String name) {
  const back = 'aıou';
  const front = 'eiöü';
  const vowels = 'aeıioöuüAEIİOÖUÜ';
  final lower = name.toLowerCase();
  String? lastVowel;
  for (var i = lower.length - 1; i >= 0; i--) {
    final ch = lower[i];
    if (back.contains(ch) || front.contains(ch)) {
      lastVowel = ch;
      break;
    }
  }
  if (lastVowel == null) return name;
  final suffixVowel = back.contains(lastVowel) ? 'a' : 'e';
  final endsWithVowel = vowels.contains(name[name.length - 1]);
  return "$name'${endsWithVowel ? 'y' : ''}$suffixVowel";
}

String dativeName(String name) => _dative(name);

class CountdownText extends StatelessWidget {
  const CountdownText({super.key, required this.secondsLeft});
  final int secondsLeft;
  @override
  Widget build(BuildContext context) {
    final s = secondsLeft.clamp(0, 5999);
    final t =
        '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';
    return Text(
      t,
      style: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        fontFeatures: const [FontFeature.tabularFigures()],
        color: s <= 10 ? EmuColors.roseLight : EmuColors.ink,
      ),
    );
  }
}

void showEmuSnack(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// EmuKim logosu (yuvarlatılmış kare).
class EmuLogo extends StatelessWidget {
  const EmuLogo({super.key, this.size = 48});
  final double size;
  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'EmuKim',
      image: true,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(size * 0.26),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF14203E).withValues(alpha: 0.25),
              blurRadius: 14,
              spreadRadius: -4,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(size * 0.26),
          child: Image.asset(
            'assets/brand/emukim_logo.png',
            fit: BoxFit.cover,
            filterQuality: FilterQuality.medium,
          ),
        ),
      ),
    );
  }
}

/// Harf sınırı. Oyun ve sunucu emojinin parçalarını ayrı sayar ("👨‍👩‍👧" = 5);
/// TextField.maxLength ise tek harf sayar, bu yüzden tek başına yetmez.
class MaxRunes extends TextInputFormatter {
  const MaxRunes(this.max);
  final int max;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (newValue.text.runes.length <= max) return newValue;
    final out = StringBuffer();
    var n = 0;
    for (final c in newValue.text.characters) {
      n += c.runes.length;
      if (n > max) break;
      out.write(c);
    }
    final text = out.toString();
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}
