import 'package:flutter/material.dart';

/// Clean responsive layout wrapper that displays [master] and [detail] side by
/// side on tablets / foldables (`width >= breakpoint`), and only [master] on
/// standard phones.
class ResponsiveTwoPane extends StatelessWidget {
  final Widget master;
  final Widget? detail;
  final double breakpoint;
  final double masterFlex;
  final double detailFlex;

  const ResponsiveTwoPane({
    super.key,
    required this.master,
    this.detail,
    this.breakpoint = 720,
    this.masterFlex = 0.42,
    this.detailFlex = 0.58,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (detail == null || constraints.maxWidth < breakpoint) {
          return master;
        }
        return Row(
          children: [
            Flexible(
              flex: (masterFlex * 100).round(),
              child: master,
            ),
            const VerticalDivider(width: 1),
            Flexible(
              flex: (detailFlex * 100).round(),
              child: detail!,
            ),
          ],
        );
      },
    );
  }
}
