// Presenta el símbolo oficial y los nombres de GD-Tickets de forma reutilizable.
import 'package:flutter/material.dart';

class BrandMark extends StatelessWidget {
  const BrandMark({super.key, required this.size});

  final double size;

  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/branding/mark.png',
    width: size,
    height: size,
    fit: BoxFit.contain,
    excludeFromSemantics: true,
  );
}

class BrandTitle extends StatelessWidget {
  const BrandTitle({super.key});

  @override
  Widget build(BuildContext context) => const Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      BrandMark(size: 32),
      SizedBox(width: 8),
      Flexible(child: Text('GD-Tickets', overflow: TextOverflow.ellipsis)),
    ],
  );
}

class BrandPanel extends StatelessWidget {
  const BrandPanel({super.key, required this.wide});

  final bool wide;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        BrandMark(size: wide ? 144 : 88),
        const SizedBox(height: 12),
        Text(
          'Global Data Tickets',
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w700,
            color: const Color(0xFF16364A),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Soporte TI',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium,
        ),
      ],
    );
  }
}
