import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart' as archive;

Uint8List normalizeExcelWorkbookRelationships(Uint8List bytes) {
  try {
    final sourceArchive = archive.ZipDecoder().decodeBytes(bytes, verify: false);
    final normalizedArchive = archive.Archive();
    var changed = false;

    for (final sourceFile in sourceArchive.files) {
      if (!sourceFile.isFile) {
        final directory = archive.ArchiveFile(sourceFile.name, 0, null)..isFile = false;
        normalizedArchive.addFile(directory);
        continue;
      }

      var content = Uint8List.fromList(sourceFile.content as List<int>);
      if (sourceFile.name == 'xl/_rels/workbook.xml.rels') {
        final text = utf8.decode(content);
        final normalizedText = text.replaceAll('Target="/xl/', 'Target="');
        if (normalizedText != text) {
          content = Uint8List.fromList(utf8.encode(normalizedText));
          changed = true;
        }
      } else if (sourceFile.name.startsWith('xl/worksheets/') && sourceFile.name.endsWith('.xml')) {
        final text = utf8.decode(content);
        final normalizedText = text.replaceAllMapped(RegExp(r'<c\b[^>]*>[\s\S]*?</c>'), (match) {
          final cellXml = match.group(0)!;
          final hasFormulaTextType = cellXml.contains(' t="str"') || cellXml.contains(' t="e"');
          if (!hasFormulaTextType || cellXml.contains('<v')) {
            return cellXml;
          }

          return cellXml.replaceFirst(RegExp(r'\s+t="(?:str|e)"'), '');
        });
        if (normalizedText != text) {
          content = Uint8List.fromList(utf8.encode(normalizedText));
          changed = true;
        }
      }

      normalizedArchive.addFile(archive.ArchiveFile(sourceFile.name, content.length, content));
    }

    if (!changed) {
      return bytes;
    }

    final encodedBytes = archive.ZipEncoder().encode(normalizedArchive);
    return encodedBytes == null ? bytes : Uint8List.fromList(encodedBytes);
  } catch (_) {
    return bytes;
  }
}
