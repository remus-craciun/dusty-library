import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../data/library_repository.dart';

/// Width in pixels of a cover thumbnail: sharp on a 200-point-wide grid tile
/// at 2x, while staying a small PNG.
const coverWidth = 400.0;

/// Draws the first page of [doc] as a PNG [coverWidth] pixels wide, on white.
/// Null if the document has no pages or the page cannot be drawn.
Future<Uint8List?> renderPdfCover(PdfDocument doc) async {
  if (doc.pages.isEmpty) return null;
  final page = doc.pages.first;
  if (page.width <= 0 || page.height <= 0) return null;
  final width = coverWidth;
  final height = (width * page.height / page.width).roundToDouble();
  final rendered = await page.render(
    width: width.toInt(),
    height: height.toInt(),
    fullWidth: width,
    fullHeight: height,
    backgroundColor: 0xFFFFFFFF,
  );
  if (rendered == null) return null;
  try {
    final image = await rendered.createImage();
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data?.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  } finally {
    rendered.dispose();
  }
}

/// Renders the cover of a PDF given as bytes; null when it cannot be read.
Future<Uint8List?> renderPdfCoverFromBytes(Uint8List bytes, String name) async {
  try {
    final doc = await PdfDocument.openData(bytes, sourceName: name);
    try {
      return await renderPdfCover(doc);
    } finally {
      await doc.dispose();
    }
  } catch (_) {
    return null;
  }
}

/// Cover image bytes of a book, from this device or the server. Keyed by id
/// and whether the server has one, so a newly saved cover is picked up.
final bookCoverProvider = FutureProvider.family<Uint8List?, ({int id, bool onServer})>(
  (ref, key) => ref
      .watch(libraryRepositoryProvider)
      .cover(key.id, onServer: key.onServer),
);
