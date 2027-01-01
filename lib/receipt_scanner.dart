import 'dart:io';

import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';

import 'receipt_parser.dart';

enum ReceiptSource { camera, gallery }

typedef ReceiptScan = Future<ReceiptDraft?> Function(ReceiptSource source);

/// Picks a receipt image, runs OCR on-device, and deletes the temp image.
/// Raw OCR text stays in memory only; callers receive the structured draft.
Future<ReceiptDraft?> scanReceipt(ReceiptSource source) async {
  final picker = ImagePicker();
  final image = await picker.pickImage(
    source: source == ReceiptSource.camera
        ? ImageSource.camera
        : ImageSource.gallery,
  );
  if (image == null) return null;

  final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
  try {
    final result = await recognizer.processImage(
      InputImage.fromFilePath(image.path),
    );
    return parseReceiptText(result.text);
  } finally {
    await recognizer.close();
    try {
      await File(image.path).delete();
    } catch (_) {
      // Temp file may already be cleaned up by the OS; nothing to persist.
    }
  }
}
