// The rich row of DrawnUi.ListBench (RowTemplates.xaml RichRowTemplate / UnevenRowTemplate, RichRowCell.cs):
// avatar with initials, name, email, optional bio, two tag pills, score pill, department, status dot.
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import 'data.dart';
import 'probe.dart';

class RowPalette {
  final Color surface, text, pill, onPill, page, header;
  const RowPalette(this.surface, this.text, this.pill, this.onPill, this.page, this.header);

  static const light = RowPalette(Color(0xFFE6E0E9), Color(0xFF212121), Color(0xFFE8DEF8), Color(0xFF4A4458),
      Colors.white, Color(0xFFF3EDF7));
  static const dark = RowPalette(Color(0xFF36343B), Colors.white, Color(0xFF4A4458), Color(0xFFE8DEF8),
      Color(0xFF141218), Color(0xFF2B2930));

  // in the browser always dark, as the app's theme there (and the DrawnUI twin)
  static RowPalette of(BuildContext context) =>
      kIsWeb || MediaQuery.platformBrightnessOf(context) == Brightness.dark ? dark : light;
}

/// Line height as a multiple of the font size: DrawnUI's labels (ascent + descent of the font, no extra line gap),
/// so the row is as tall as in the DrawnUI lists (80 points with its 8-point gap).
const _lineHeight = 1.165;

class RichRow extends StatelessWidget {
  final BenchmarkItem item;
  final bool withBio;
  final RowPalette p;
  const RichRow({super.key, required this.item, required this.withBio, required this.p});

  @override
  Widget build(BuildContext context) {
    Probe.rowBuilds++;
    final text = p.text;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: DecoratedBox(
        decoration: BoxDecoration(color: p.surface, borderRadius: BorderRadius.circular(14)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: item.avatarColor, shape: BoxShape.circle),
                child: Text(item.initials,
                    style: const TextStyle(height: _lineHeight, fontSize: 15, fontWeight: FontWeight.bold, color: Colors.white)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 3,
                  children: [
                    Text(item.title,
                        maxLines: 1, style: TextStyle(height: _lineHeight, fontSize: 15, fontWeight: FontWeight.bold, color: text)),
                    Text(item.email, maxLines: 1, style: TextStyle(height: _lineHeight, fontSize: 11, color: text.withValues(alpha: 0.7))),
                    if (withBio) Text(item.bio, style: TextStyle(height: _lineHeight, fontSize: 12, color: text.withValues(alpha: 0.85))),
                    Row(spacing: 4, children: [_pill(item.tag1), _pill(item.tag2)]),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                spacing: 4,
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(color: item.scoreColor, borderRadius: BorderRadius.circular(10)),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                      child: Text(item.scoreText,
                          style: const TextStyle(height: _lineHeight, fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white)),
                    ),
                  ),
                  Text(item.department, style: TextStyle(height: _lineHeight, fontSize: 10, color: text.withValues(alpha: 0.75))),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 5,
                    children: [
                      DecoratedBox(
                        decoration: BoxDecoration(color: item.statusColor, shape: BoxShape.circle),
                        child: const SizedBox(width: 8, height: 8),
                      ),
                      Text(item.statusLabel, style: TextStyle(height: _lineHeight, fontSize: 10, color: text)),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _pill(String label) => DecoratedBox(
        decoration: BoxDecoration(color: p.pill, borderRadius: BorderRadius.circular(9)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
          child: Text(label, style: TextStyle(height: _lineHeight, fontSize: 10, color: p.onPill)),
        ),
      );
}
