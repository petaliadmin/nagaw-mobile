import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app_scope.dart';
import '../../core/config.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/nagaw_colors.dart';
import '../../core/theme/nagaw_theme.dart';
import '../../domain/phone.dart';
import '../../domain/repositories.dart';
import '../../ui/brand/boutique_illustration.dart';
import '../../ui/brand/motifs.dart';
import '../../ui/brand/nagaw_icons.dart';
import '../../ui/brand/nagaw_logo.dart';
import '../../ui/widgets/buttons.dart';
import '../home/home_screen.dart';

/// Écran 1 — connexion : numéro (une fois, mémorisé) puis code à 4 chiffres
/// (`POST /auth/phone/sign-in`, ADR-058).
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> with SingleTickerProviderStateMixin {
  static const _pinLength = 4;

  /// Numéro en chiffres internationaux ; null tant qu'il n'est pas saisi.
  String? _phone;
  bool _phoneLoaded = false;
  String _pin = '';
  bool _checking = false;
  late final AnimationController _shake = AnimationController(vsync: this, duration: const Duration(milliseconds: 420));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_phoneLoaded) {
      _phoneLoaded = true;
      AppScope.of(context).auth.savedPhone().then((p) {
        if (mounted) setState(() => _phone = p);
      });
    }
  }

  @override
  void dispose() {
    _shake.dispose();
    super.dispose();
  }

  void _press(String digit) {
    if (_checking || _pin.length >= _pinLength) return;
    HapticFeedback.selectionClick();
    setState(() => _pin += digit);
    if (_pin.length == _pinLength) _verify();
  }

  void _erase() {
    if (_checking || _pin.isEmpty) return;
    setState(() => _pin = _pin.substring(0, _pin.length - 1));
  }

  Future<void> _changePhone() async {
    await AppScope.of(context).auth.forgetPhone();
    if (!mounted) return;
    setState(() {
      _phone = null;
      _pin = '';
    });
  }

  Future<void> _verify() async {
    final phone = _phone;
    if (phone == null) return;
    setState(() => _checking = true);
    final scope = AppScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final seller = await scope.auth.signIn(phone: phone, pin: _pin);
      if (!mounted) return;
      scope.session.signIn(seller);
      Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (_) => const HomeScreen()));
    } on AuthException catch (e) {
      await _fail(e.message, messenger);
    } catch (e) {
      // Réponse inattendue : on le dit, sans bloquer le clavier.
      await _fail('Connexion impossible. Réessayez dans un instant.', messenger);
      debugPrint('Connexion : $e');
    }
  }

  Future<void> _fail(String message, ScaffoldMessengerState messenger) async {
    HapticFeedback.heavyImpact();
    if (mounted && !NagawMotion.reduced(context)) await _shake.forward(from: 0);
    if (!mounted) return;
    setState(() {
      _pin = '';
      _checking = false;
    });
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final phone = _phone;
    return Scaffold(
      backgroundColor: NagawColors.nuit,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const FadeUp(child: NagawWordmark(color: NagawColors.blanc, animate: true)),
                  const SizedBox(height: 16),
                  FadeUp(
                    index: 1,
                    child: Text.rich(
                      TextSpan(
                        style: NagawText.display(32, color: NagawColors.blanc),
                        children: const [
                          TextSpan(text: 'Votre boutique,\n'),
                          TextSpan(text: 'simplement.', style: TextStyle(color: NagawColors.mangue)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            const BoutiqueIllustration(),
            Expanded(
              child: Container(
                width: double.infinity,
                decoration: const BoxDecoration(
                  color: NagawColors.nuage,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
                ),
                child: SafeArea(
                  top: false,
                  child: !_phoneLoaded
                      ? const SizedBox.shrink()
                      : AnimatedSwitcher(
                          duration: const Duration(milliseconds: 250),
                          child: phone == null
                              ? _PhoneStep(key: const ValueKey('phone'), onPhone: (p) => setState(() => _phone = p))
                              : _pinStep(phone),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _pinStep(String phone) {
    return LayoutBuilder(
      key: const ValueKey('pin'),
      builder: (context, c) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: math.max(0.0, c.maxHeight - 36)),
          child: Column(
            children: [
              _PhoneChip(phone: phone, onChange: _checking ? null : _changePhone),
              const SizedBox(height: 12),
              Text('Entrez votre code secret', style: NagawText.small()),
              const SizedBox(height: 14),
              AnimatedBuilder(
                animation: _shake,
                builder: (context, child) => Transform.translate(
                  offset: Offset(10 * (1 - _shake.value) * math.sin(_shake.value * 6 * math.pi), 0),
                  child: child,
                ),
                child: _checking
                    ? const SizedBox(
                        height: 22,
                        width: 22,
                        child: CircularProgressIndicator(strokeWidth: 3, color: NagawColors.indigo),
                      )
                    : _PinDots(filled: _pin.length, length: _pinLength),
              ),
              const SizedBox(height: 18),
              _PinPad(onDigit: _press, onErase: _erase, enabled: !_checking),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Demandez au gérant, ou changez votre code sur le site Nagaw.')),
                ),
                style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
                child: Text('Code oublié ?', style: NagawText.smallStrong(color: NagawColors.indigo)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PhoneStep extends StatefulWidget {
  const _PhoneStep({super.key, required this.onPhone});

  final ValueChanged<String> onPhone;

  @override
  State<_PhoneStep> createState() => _PhoneStepState();
}

class _PhoneStepState extends State<_PhoneStep> {
  final _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final phone = internationalPhone(_controller.text, countryCode: AppConfig.defaultCountryCode);
    if (phone == null) {
      setState(() => _error = 'Numéro de téléphone invalide');
      return;
    }
    widget.onPhone(phone);
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Votre numéro', style: NagawText.h2),
          const SizedBox(height: 6),
          Text('Celui de votre compte Nagaw. Il sera gardé sur ce téléphone.', style: NagawText.small()),
          const SizedBox(height: 18),
          TextField(
            controller: _controller,
            autofocus: true,
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.next,
            onSubmitted: (_) => _submit(),
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9 +]'))],
            style: NagawText.display(22),
            decoration: InputDecoration(
              labelText: 'Numéro de téléphone',
              hintText: '77 123 45 67',
              prefixText: '+${AppConfig.defaultCountryCode} ',
              errorText: _error,
            ),
          ),
          const SizedBox(height: 18),
          ActionButton(
            label: 'Continuer',
            onPressed: _submit,
            trailing: const NagawIcon(NagawGlyph.fleche, size: 20),
          ),
        ],
      ),
    );
  }
}

class _PhoneChip extends StatelessWidget {
  const _PhoneChip({required this.phone, required this.onChange});

  final String phone;
  final VoidCallback? onChange;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
            decoration: BoxDecoration(color: NagawColors.blanc, borderRadius: BorderRadius.circular(22)),
            child: Text(
              displayPhone(phone, countryCode: AppConfig.defaultCountryCode),
              style: NagawText.bodyStrong(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
        const SizedBox(width: 4),
        TextButton(
          onPressed: onChange,
          style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
          child: Text('Changer', style: NagawText.smallStrong(color: NagawColors.indigo)),
        ),
      ],
    );
  }
}

class _PinDots extends StatelessWidget {
  const _PinDots({required this.filled, required this.length});

  final int filled;
  final int length;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      label: '$filled chiffres saisis sur $length',
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < length; i++)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: AnimatedScale(
                  scale: i < filled ? 1.15 : 1,
                  duration: const Duration(milliseconds: 150),
                  child: DiamondDot(
                    size: 16,
                    color: i < filled ? NagawColors.mangue : Colors.transparent,
                    outline: i < filled ? NagawColors.mangue : NagawColors.texteDoux2,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PinPad extends StatelessWidget {
  const _PinPad({required this.onDigit, required this.onErase, required this.enabled});

  final ValueChanged<String> onDigit;
  final VoidCallback onErase;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    const keys = ['1', '2', '3', '4', '5', '6', '7', '8', '9', '', '0', '⌫'];
    return GridView.count(
      crossAxisCount: 3,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      childAspectRatio: 2.0,
      children: [
        for (final k in keys)
          if (k.isEmpty)
            const SizedBox.shrink()
          else if (k == '⌫')
            _Key(
              label: 'Effacer',
              onTap: enabled ? onErase : null,
              background: Colors.transparent,
              child: const NagawIcon(NagawGlyph.effacer, size: 26),
            )
          else
            _Key(
              label: k,
              onTap: enabled ? () => onDigit(k) : null,
              child: Text(k, style: NagawText.key()),
            ),
      ],
    );
  }
}

class _Key extends StatelessWidget {
  const _Key({required this.label, required this.onTap, required this.child, this.background = NagawColors.blanc});

  final String label;
  final VoidCallback? onTap;
  final Widget child;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return PressScale(
      scale: 0.93,
      child: Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        child: Material(
          color: background,
          borderRadius: BorderRadius.circular(18),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            splashColor: NagawColors.indigoTeinte,
            child: Center(child: child),
          ),
        ),
      ),
    );
  }
}
