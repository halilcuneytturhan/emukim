import 'package:material_ui/material_ui.dart';

import '../theme/palette.dart';
import 'pixel.dart';
import 'surfaces.dart';

class EmuButton extends StatelessWidget {
  const EmuButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.color = EmuColors.lavender,
    this.glyph,
    this.expand = true,
    this.busy = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final Color color;
  final PixelGlyph? glyph;
  final bool expand;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !busy;
    final fg = EmuColors.onCard(color);
    final child = AnimatedOpacity(
      duration: const Duration(milliseconds: 150),
      opacity: enabled ? 1 : 0.45,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: enabled ? onPressed : null,
          borderRadius: BorderRadius.circular(32),
          child: Ink(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: const Alignment(-1, -1),
                end: const Alignment(1, 1),
                colors: [
                  Color.lerp(color, Colors.white, 0.14)!,
                  color,
                  Color.lerp(color, Colors.black, 0.22)!,
                ],
              ),
              borderRadius: BorderRadius.circular(32),
              boxShadow: [
                BoxShadow(
                  color: color.withValues(alpha: enabled ? 0.35 : 0.0),
                  blurRadius: 26,
                  spreadRadius: -6,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 19),
            child: Row(
              mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (busy)
                  SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.4,
                      color: fg,
                    ),
                  )
                else if (glyph != null)
                  PixelIcon(
                    glyph!,
                    size: 22,
                    ink: fg,
                    fill: fg.withValues(alpha: 0.35),
                  ),
                if (busy || glyph != null) const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: fg,
                      fontWeight: FontWeight.w800,
                      fontSize: 18,
                      letterSpacing: -0.3,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return Padding(padding: const EdgeInsets.only(bottom: 4), child: child);
  }
}

class TabLabel extends StatelessWidget {
  const TabLabel(this.text, {super.key, this.color = EmuColors.label});
  final String text;
  final Color color;
  @override
  Widget build(BuildContext context) => Text(
    text.toUpperCase(),
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: TextStyle(
      color: color,
      fontSize: 13,
      fontWeight: FontWeight.w800,
      letterSpacing: 0.2,
    ),
  );
}

/// Daktilo karakterinde iri bölüm başlığı.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Text(
    text,
    style: EmuText.tab(
      EmuColors.ink,
      size: 24,
    ).copyWith(fontWeight: FontWeight.w700, letterSpacing: 0.5, height: 1.15),
  );
}

/// Ekran iskeleti: kâğıt zemin + güvenli alan + kaydırılabilir içerik.
class EmuPage extends StatelessWidget {
  const EmuPage({
    super.key,
    required this.child,
    this.bottom,
    this.scroll = true,
    this.padding = const EdgeInsets.fromLTRB(20, 12, 20, 16),
    this.header,
  });

  final Widget child;
  final Widget? bottom;
  final Widget? header;
  final bool scroll;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final body = scroll
        ? SingleChildScrollView(
            padding: padding,
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            child: child,
          )
        : Padding(padding: padding, child: child);
    return Scaffold(
      resizeToAvoidBottomInset: true,
      body: PaperBackground(
        // Liste öğelerinin dokunma efektleri kâğıt zeminin üstünde görünsün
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
            Expanded(child: TabLabel(title!))
          else
            const Spacer(),
          ?trailing,
        ],
      ),
    );
  }
}

/// "Telefonu Ece'ye ver" kapalı devir ekranı.
class HandoffView extends StatelessWidget {
  const HandoffView({
    super.key,
    required this.name,
    required this.subtitle,
    required this.onReady,
    this.color = EmuColors.midnight,
    this.onMenu,
    this.step,
    this.total,
  });

  /// İlerleme: kaçıncı kişi / kaç kişi (ör. 2/4).
  final int? step;
  final int? total;
  final String name;
  final String subtitle;
  final VoidCallback onReady;
  final Color color;
  final VoidCallback? onMenu;

  @override
  Widget build(BuildContext context) {
    return EmuPage(
      header: TopBar(
        title: 'Gizli ekran',
        trailing: onMenu == null
            ? null
            : IconButton(
                tooltip: 'Menü',
                onPressed: onMenu,
                icon: const Icon(
                  Icons.more_horiz_rounded,
                  color: EmuColors.ink,
                ),
              ),
      ),
      bottom: EmuButton(
        label: 'Hazırım',
        glyph: PixelGlyph.eye,
        onPressed: onReady,
      ),
      child: Column(
        children: [
          const SizedBox(height: 12),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 300),
            child: FolderCard(
              color: color,
              tabLabel: 'KAPALI',
              padding: const EdgeInsets.fromLTRB(22, 40, 22, 40),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const PixelIcon(
                    PixelGlyph.phone,
                    size: 64,
                    fill: EmuColors.lavender,
                  ),
                  const SizedBox(height: 22),
                  Text(
                    "Telefonu ${_dative(name)} ver",
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w800,
                      height: 1.1,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    subtitle,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 15, height: 1.35),
                  ),
                ],
              ),
            ),
          ),
          if (step != null && total != null) ...[
            const SizedBox(height: 22),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < total!; i++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: i == step! - 1 ? 26 : 9,
                    height: 9,
                    decoration: BoxDecoration(
                      color: i < step!
                          ? EmuColors.lavender
                          : EmuColors.paperDeep,
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '$step / $total kişi',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: EmuColors.label,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
          const SizedBox(height: 14),
          Text(
            'Ekranı yalnızca $name görsün. Hazır olunca dokun.',
            textAlign: TextAlign.center,
            style: const TextStyle(color: EmuColors.inkSoft),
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
    return DotMatrixText(
      t,
      dot: 3.2,
      color: s <= 10 ? EmuColors.burgundy : EmuColors.ink,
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
