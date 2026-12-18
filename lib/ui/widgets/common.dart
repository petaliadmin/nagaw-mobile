import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/format/fcfa.dart';
import '../../core/theme/nagaw_colors.dart';
import '../../core/theme/nagaw_theme.dart';
import '../../domain/repositories.dart';
import '../brand/motifs.dart';
import '../brand/nagaw_icons.dart';
import 'buttons.dart';

/// Message lisible pour n'importe quelle erreur venue d'un dépôt.
String errorMessage(Object error) => switch (error) {
      BusinessException(:final message) => message,
      AuthException(:final message) => message,
      _ => 'Une erreur est survenue. Vérifiez la connexion puis réessayez.',
    };

/// Affiche le résultat d'un chargement : attente, erreur (avec « Réessayer »)
/// ou contenu. Évite de répéter le même FutureBuilder dans chaque écran.
class AsyncView<T> extends StatelessWidget {
  const AsyncView({super.key, required this.future, required this.onRetry, required this.builder});

  final Future<T>? future;
  final VoidCallback onRetry;
  final Widget Function(BuildContext context, T data) builder;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<T>(
      future: future,
      builder: (context, snap) {
        if (snap.hasError) {
          debugPrint('Chargement : ${snap.error}');
          return ErrorPanel(message: errorMessage(snap.error!), onRetry: onRetry);
        }
        final data = snap.data;
        if (snap.connectionState != ConnectionState.done || data == null) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(32),
              child: CircularProgressIndicator(strokeWidth: 3, color: NagawColors.indigo),
            ),
          );
        }
        return builder(context, data);
      },
    );
  }
}

class ErrorPanel extends StatelessWidget {
  const ErrorPanel({super.key, required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const IconChip(glyph: NagawGlyph.alerte, background: NagawColors.mangueTeinte, ink: NagawColors.mangueEncre),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center, style: NagawText.body()),
            const SizedBox(height: 12),
            TextButton(
              onPressed: onRetry,
              style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
              child: Text('Réessayer', style: NagawText.bodyStrong(color: NagawColors.indigo)),
            ),
          ],
        ),
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.glyph, required this.title, this.message});

  final NagawGlyph glyph;
  final String title;
  final String? message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
      child: Column(
        children: [
          IconChip(glyph: glyph, background: NagawColors.indigoTeinte, ink: NagawColors.indigo, size: 56, iconSize: 28),
          const SizedBox(height: 14),
          Text(title, textAlign: TextAlign.center, style: NagawText.bodyStrong()),
          if (message != null) ...[
            const SizedBox(height: 4),
            Text(message!, textAlign: TextAlign.center, style: NagawText.small()),
          ],
        ],
      ),
    );
  }
}

/// Titre de section (lu comme un titre par le lecteur d'écran).
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
      child: Row(
        children: [
          Expanded(child: Semantics(header: true, child: Text(text, style: NagawText.bodyStrong()))),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// Carte blanche cliquable (ou non) aux coins arrondis.
class Tile extends StatelessWidget {
  const Tile({super.key, required this.child, this.onTap, this.padding = const EdgeInsets.all(14), this.color = NagawColors.blanc});

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final body = Padding(padding: padding, child: child);
    return Material(
      color: color,
      borderRadius: NagawRadius.tile,
      clipBehavior: Clip.antiAlias,
      child: onTap == null ? body : InkWell(onTap: onTap, child: body),
    );
  }
}

/// Grande carte nuit avec un chiffre clé et le filet zigzag.
class HeroFigure extends StatelessWidget {
  const HeroFigure({super.key, required this.label, required this.amount, this.caption, this.color = NagawColors.nuit});

  final String label;
  final int amount;
  final String? caption;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: NagawRadius.card,
      child: ColoredBox(
        color: color,
        child: Stack(
          children: [
            const Positioned(right: -24, top: -24, child: DiamondShape(size: 110, color: NagawColors.nuitClaire, stroke: 10)),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label.toUpperCase(), style: NagawText.overline(color: NagawColors.texteDoux2)),
                      const SizedBox(height: 4),
                      Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(text: formatFcfa(amount, withUnit: false), style: NagawText.display(34, color: NagawColors.blanc)),
                            TextSpan(text: '  F CFA', style: NagawText.display(16, color: NagawColors.mangue)),
                          ],
                        ),
                        semanticsLabel: '$label : ${formatFcfa(amount, withUnit: false)} francs CFA',
                      ),
                      if (caption != null) ...[
                        const SizedBox(height: 6),
                        Text(caption!, style: NagawText.small(color: NagawColors.texteDoux2)),
                      ],
                    ],
                  ),
                ),
                const ZigzagStrip(height: 10),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Petit chiffre dans une carte blanche (grilles de rapports).
class StatTile extends StatelessWidget {
  const StatTile({super.key, required this.label, required this.value, this.hint});

  final String label;
  final String value;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    return Tile(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: NagawText.small()),
          const SizedBox(height: 4),
          Text(value, style: NagawText.display(20)),
          if (hint != null) Text(hint!, style: NagawText.small().copyWith(fontSize: 12)),
        ],
      ),
    );
  }
}

/// Pastille d'état (« Bas », « Épuisé », « Annulée »…).
class StatusBadge extends StatelessWidget {
  const StatusBadge(this.text, {super.key, required this.background, required this.foreground});

  final String text;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(8)),
      child: Text(text, style: NagawText.smallStrong(color: foreground).copyWith(fontSize: 12)),
    );
  }
}

/// Champ de montant en F CFA (chiffres seulement).
class AmountField extends StatelessWidget {
  const AmountField({super.key, required this.controller, required this.label, this.validator, this.autofocus = false});

  final TextEditingController controller;
  final String label;
  final String? Function(String?)? validator;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      autofocus: autofocus,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      style: NagawText.display(20),
      decoration: InputDecoration(labelText: label, suffixText: 'F'),
      validator: validator,
    );
  }
}

/// Fiche de saisie en bas d'écran, au-dessus du clavier.
Future<T?> showFormSheet<T>(BuildContext context, {required String title, required Widget Function(BuildContext) builder}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    backgroundColor: NagawColors.nuage,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (context) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title, style: NagawText.h2),
              const SizedBox(height: 16),
              builder(context),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Demande une confirmation avec motif obligatoire (annulation…).
Future<String?> askReason(BuildContext context, {required String title, required String confirmLabel, String? message}) {
  final controller = TextEditingController();
  final formKey = GlobalKey<FormState>();
  return showFormSheet<String>(
    context,
    title: title,
    builder: (context) => Form(
      key: formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (message != null) ...[Text(message, style: NagawText.small()), const SizedBox(height: 12)],
          TextFormField(
            controller: controller,
            autofocus: true,
            maxLength: 500,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Motif'),
            validator: (v) => (v == null || v.trim().isEmpty) ? 'Indiquez le motif' : null,
          ),
          const SizedBox(height: 8),
          ActionButton(
            label: confirmLabel,
            color: NagawColors.nuit,
            textColor: NagawColors.blanc,
            onPressed: () {
              if (formKey.currentState?.validate() ?? false) Navigator.of(context).pop(controller.text.trim());
            },
          ),
        ],
      ),
    ),
  );
}

/// Route simple vers un écran.
Future<T?> push<T>(BuildContext context, Widget screen) =>
    Navigator.of(context).push<T>(MaterialPageRoute<T>(builder: (_) => screen));

String shortDate(DateTime d) => '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';

String timeOf(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

const _weekdays = ['lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi', 'dimanche'];
const _months = ['janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre'];

/// « Aujourd'hui », « Hier », sinon « mardi 15 décembre ».
String dayLabel(DateTime d) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(d.year, d.month, d.day);
  final diff = today.difference(day).inDays;
  if (diff == 0) return 'Aujourd\'hui';
  if (diff == 1) return 'Hier';
  return '${_weekdays[d.weekday - 1]} ${d.day} ${_months[d.month - 1]}';
}
