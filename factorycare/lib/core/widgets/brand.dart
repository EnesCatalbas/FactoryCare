// P-16.4 – Marka ve uygulama simgesi
import 'package:flutter/material.dart';

/// The FactoryCare emblem (gear, wrench and check mark) without any text. It
/// is drawn for light backgrounds.
class BrandEmblem extends StatelessWidget {
  const BrandEmblem({super.key, required this.size});

  final double size;

  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/images/emblem.png',
    width: size,
    height: size,
    filterQuality: FilterQuality.medium,
    excludeFromSemantics: true,
  );
}
