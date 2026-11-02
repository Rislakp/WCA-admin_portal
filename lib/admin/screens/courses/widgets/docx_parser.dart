import 'dart:convert';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:xml/xml.dart';

/// Represents a styled text run inside a DOCX paragraph.
class DocxRun {
  final String text;
  final bool isBold;
  final bool isItalic;
  final bool isUnderline;
  final bool isStrike;
  final double fontSize;
  final Color? color;
  final Color? highlightColor;
  final String? fontFamily;
  final DocxImageElement? image;

  const DocxRun({
    required this.text,
    this.isBold = false,
    this.isItalic = false,
    this.isUnderline = false,
    this.isStrike = false,
    this.fontSize = 13.0,
    this.color,
    this.highlightColor,
    this.fontFamily,
    this.image,
  });

  bool get isImage => image != null;
}

/// Abstract base class for elements within a DOCX document.
abstract class DocxElement {
  const DocxElement();
}

/// A paragraph in the document, which can be normal text, heading, or list item.
class DocxParagraph extends DocxElement {
  final List<DocxRun> runs;
  final int headingLevel; // 0 = normal, 1 = H1, 2 = H2, 3 = H3, etc.
  final bool isTitle;
  final bool isSubtitle;
  final TextAlign alignment;
  final bool isBullet;
  final bool isNumbered;
  final int listLevel;
  final double spacingBefore;
  final double spacingAfter;

  const DocxParagraph({
    required this.runs,
    this.headingLevel = 0,
    this.isTitle = false,
    this.isSubtitle = false,
    this.alignment = TextAlign.left,
    this.isBullet = false,
    this.isNumbered = false,
    this.listLevel = 0,
    this.spacingBefore = 0.0,
    this.spacingAfter = 6.0,
  });

  String get plainText => runs.map((r) => r.text).join();
  bool get isEmpty => runs.isEmpty || plainText.trim().isEmpty;
}

/// A cell in a DOCX table.
class DocxTableCell {
  final List<DocxElement> elements;
  final int colSpan;
  final Color? backgroundColor;

  const DocxTableCell({
    required this.elements,
    this.colSpan = 1,
    this.backgroundColor,
  });
}

/// A row in a DOCX table.
class DocxTableRow {
  final List<DocxTableCell> cells;
  final bool isHeader;

  const DocxTableRow({
    required this.cells,
    this.isHeader = false,
  });
}

/// A table in a DOCX document.
class DocxTable extends DocxElement {
  final List<DocxTableRow> rows;

  const DocxTable({required this.rows});
}

/// An embedded image inside a DOCX document.
class DocxImageElement extends DocxElement {
  final Uint8List imageBytes;
  final String? altText;
  final double? width;
  final double? height;

  const DocxImageElement({
    required this.imageBytes,
    this.altText,
    this.width,
    this.height,
  });
}

/// An explicit page break in the document.
class DocxPageBreak extends DocxElement {
  const DocxPageBreak();
}

/// A logical page grouping of DOCX elements.
class DocxPage {
  final int pageNumber;
  final List<DocxElement> elements;

  const DocxPage({
    required this.pageNumber,
    required this.elements,
  });
}

/// The parsed representation of an entire DOCX workbook/document.
class DocxDocument {
  final List<DocxElement> elements;
  final List<DocxPage> pages;
  final Map<String, Uint8List> images;
  final int totalParagraphs;
  final int totalTables;
  final int totalImages;
  final int wordCount;

  const DocxDocument({
    required this.elements,
    required this.pages,
    required this.images,
    required this.totalParagraphs,
    required this.totalTables,
    required this.totalImages,
    required this.wordCount,
  });

  bool get isEmpty => elements.isEmpty;
}

/// Pure Dart parser for DOCX files (OOXML format).
class DocxParser {
  /// Parses raw byte data of a `.docx` file into a [DocxDocument].
  static DocxDocument parse(Uint8List bytes) {
    final archive = ZipDecoder().decodeBytes(bytes);

    // 1. Parse relationship targets to map rId -> media path
    final relImages = _parseImageRelationships(archive);

    // 2. Parse main document XML
    final docFile = archive.findFile('word/document.xml');
    if (docFile == null) {
      throw FormatException('Invalid DOCX format: missing word/document.xml in archive.');
    }

    final docXmlStr = utf8.decode(docFile.content as List<int>);
    final xmlDoc = XmlDocument.parse(docXmlStr);

    final body = xmlDoc.findAllElements('w:body').firstOrNull;
    if (body == null) {
      throw const FormatException('Invalid DOCX format: missing <w:body> element.');
    }

    final List<DocxElement> elements = [];
    int tableCount = 0;
    int paragraphCount = 0;
    int imageCount = 0;
    int wordCount = 0;

    for (final child in body.children.whereType<XmlElement>()) {
      if (child.name.local == 'p') {
        final p = _parseParagraph(child, relImages);
        if (p != null) {
          elements.add(p);
          paragraphCount++;
          final text = p.plainText.trim();
          if (text.isNotEmpty) {
            wordCount += text.split(RegExp(r'\s+')).length;
          }
          for (final run in p.runs) {
            if (run.isImage) imageCount++;
          }
        }
      } else if (child.name.local == 'tbl') {
        final tbl = _parseTable(child, relImages);
        elements.add(tbl);
        tableCount++;
      } else if (child.name.local == 'sectPr') {
        // Section properties (margins, headers)
      }
    }

    // 3. Construct pages by grouping by DocxPageBreak or reasonable chunk size
    final pages = _paginateElements(elements);

    return DocxDocument(
      elements: elements,
      pages: pages,
      images: relImages,
      totalParagraphs: paragraphCount,
      totalTables: tableCount,
      totalImages: imageCount,
      wordCount: wordCount,
    );
  }

  static Map<String, Uint8List> _parseImageRelationships(Archive archive) {
    final Map<String, Uint8List> images = {};
    final relsFile = archive.findFile('word/_rels/document.xml.rels');
    if (relsFile == null) return images;

    try {
      final relsXml = XmlDocument.parse(utf8.decode(relsFile.content as List<int>));
      for (final rel in relsXml.findAllElements('Relationship')) {
        final id = rel.getAttribute('Id');
        final target = rel.getAttribute('Target');
        final type = rel.getAttribute('Type');

        if (id == null || target == null) continue;
        if (type != null && !type.contains('image')) continue;

        // Target is relative to word/ directory, e.g. "media/image1.png"
        String normalizedTarget = target.replaceAll(RegExp(r'^\.\.\/'), '');
        if (!normalizedTarget.startsWith('word/')) {
          normalizedTarget = 'word/$normalizedTarget';
        }

        ArchiveFile? imgFile = archive.findFile(normalizedTarget);
        if (imgFile == null) {
          // Fallback search across archive files
          final baseName = target.split('/').last.toLowerCase();
          for (final f in archive.files) {
            if (f.name.toLowerCase().endsWith(baseName)) {
              imgFile = f;
              break;
            }
          }
        }

        if (imgFile != null && imgFile.content is List<int>) {
          images[id] = Uint8List.fromList(imgFile.content as List<int>);
        }
      }
    } catch (e) {
      debugPrint('[DocxParser] Warning: Failed to parse relationships: $e');
    }
    return images;
  }

  static DocxParagraph? _parseParagraph(
    XmlElement pElem,
    Map<String, Uint8List> relImages,
  ) {
    final pPr = pElem.findElements('w:pPr').firstOrNull;

    int headingLevel = 0;
    bool isTitle = false;
    bool isSubtitle = false;
    TextAlign alignment = TextAlign.left;
    bool isBullet = false;
    bool isNumbered = false;
    int listLevel = 0;
    double spacingBefore = 0.0;
    double spacingAfter = 6.0;

    if (pPr != null) {
      // Heading / Title Style
      final pStyle = pPr.findElements('w:pStyle').firstOrNull?.getAttribute('w:val')?.toLowerCase() ?? '';
      if (pStyle.contains('title')) {
        isTitle = true;
      } else if (pStyle.contains('subtitle')) {
        isSubtitle = true;
      } else if (pStyle.contains('heading1') || pStyle == '1') {
        headingLevel = 1;
      } else if (pStyle.contains('heading2') || pStyle == '2') {
        headingLevel = 2;
      } else if (pStyle.contains('heading3') || pStyle == '3') {
        headingLevel = 3;
      } else if (pStyle.contains('heading4') || pStyle == '4') {
        headingLevel = 4;
      } else if (pStyle.contains('heading')) {
        headingLevel = 2;
      } else if (pStyle.contains('list') || pStyle.contains('bullet')) {
        isBullet = true;
      }

      // Alignment
      final jc = pPr.findElements('w:jc').firstOrNull?.getAttribute('w:val')?.toLowerCase();
      if (jc == 'center') {
        alignment = TextAlign.center;
      } else if (jc == 'right') {
        alignment = TextAlign.right;
      } else if (jc == 'both' || jc == 'distribute') {
        alignment = TextAlign.justify;
      }

      // Numbering / Bullet
      final numPr = pPr.findElements('w:numPr').firstOrNull;
      if (numPr != null) {
        final ilvlStr = numPr.findElements('w:ilvl').firstOrNull?.getAttribute('w:val');
        listLevel = int.tryParse(ilvlStr ?? '0') ?? 0;
        final numId = numPr.findElements('w:numId').firstOrNull?.getAttribute('w:val');
        if (numId == '1' || numId == '2') {
          isNumbered = true;
        } else {
          isBullet = true;
        }
      }

      // Spacing
      final spacing = pPr.findElements('w:spacing').firstOrNull;
      if (spacing != null) {
        final beforeStr = spacing.getAttribute('w:before');
        final afterStr = spacing.getAttribute('w:after');
        if (beforeStr != null) {
          final b = double.tryParse(beforeStr);
          if (b != null) spacingBefore = (b / 20.0).clamp(0.0, 48.0);
        }
        if (afterStr != null) {
          final a = double.tryParse(afterStr);
          if (a != null) spacingAfter = (a / 20.0).clamp(0.0, 48.0);
        }
      }
    }

    final List<DocxRun> runs = [];

    for (final child in pElem.children.whereType<XmlElement>()) {
      if (child.name.local == 'r') {
        _parseRun(child, runs, relImages, headingLevel, isTitle);
      } else if (child.name.local == 'hyperlink') {
        for (final rChild in child.findElements('w:r')) {
          _parseRun(rChild, runs, relImages, headingLevel, isTitle, isHyperlink: true);
        }
      }
    }

    return DocxParagraph(
      runs: runs,
      headingLevel: headingLevel,
      isTitle: isTitle,
      isSubtitle: isSubtitle,
      alignment: alignment,
      isBullet: isBullet,
      isNumbered: isNumbered,
      listLevel: listLevel,
      spacingBefore: spacingBefore,
      spacingAfter: spacingAfter,
    );
  }

  static void _parseRun(
    XmlElement rElem,
    List<DocxRun> runs,
    Map<String, Uint8List> relImages,
    int headingLevel,
    bool isTitle, {
    bool isHyperlink = false,
  }) {
    final rPr = rElem.findElements('w:rPr').firstOrNull;

    bool isBold = isTitle || headingLevel > 0;
    bool isItalic = false;
    bool isUnderline = isHyperlink;
    bool isStrike = false;
    double fontSize = isTitle
        ? 20.0
        : headingLevel == 1
            ? 18.0
            : headingLevel == 2
                ? 16.0
                : headingLevel == 3
                    ? 14.0
                    : 13.0;
    Color? color = isHyperlink ? const Color(0xFF2563EB) : null;
    Color? highlightColor;
    String? fontFamily;

    if (rPr != null) {
      if (rPr.findElements('w:b').isNotEmpty) {
        final val = rPr.findElements('w:b').first.getAttribute('w:val');
        isBold = val != '0' && val != 'false' && val != 'off';
      }
      if (rPr.findElements('w:i').isNotEmpty) {
        final val = rPr.findElements('w:i').first.getAttribute('w:val');
        isItalic = val != '0' && val != 'false' && val != 'off';
      }
      if (rPr.findElements('w:u').isNotEmpty) {
        final val = rPr.findElements('w:u').first.getAttribute('w:val');
        isUnderline = val != 'none';
      }
      if (rPr.findElements('w:strike').isNotEmpty || rPr.findElements('w:dstrike').isNotEmpty) {
        isStrike = true;
      }
      final szStr = rPr.findElements('w:sz').firstOrNull?.getAttribute('w:val');
      if (szStr != null) {
        final halfPts = double.tryParse(szStr);
        if (halfPts != null && halfPts > 0) {
          fontSize = (halfPts / 2.0).clamp(8.0, 36.0);
        }
      }
      final colorHex = rPr.findElements('w:color').firstOrNull?.getAttribute('w:val');
      if (colorHex != null && colorHex.length == 6) {
        try {
          color = Color(int.parse('0xFF$colorHex'));
        } catch (_) {}
      }
      final highlightVal = rPr.findElements('w:highlight').firstOrNull?.getAttribute('w:val');
      if (highlightVal != null) {
        highlightColor = _parseHighlightColor(highlightVal);
      }
      fontFamily = rPr.findElements('w:rFonts').firstOrNull?.getAttribute('w:ascii');
    }

    // Check for drawings / embedded images
    for (final drawing in rElem.findAllElements('w:drawing')) {
      final img = _parseDrawing(drawing, relImages);
      if (img != null) {
        runs.add(DocxRun(
          text: '',
          image: img,
        ));
      }
    }

    // Check for text
    final textBuffer = StringBuffer();
    for (final child in rElem.children.whereType<XmlElement>()) {
      if (child.name.local == 't') {
        textBuffer.write(child.innerText);
      } else if (child.name.local == 'br') {
        textBuffer.write('\n');
      } else if (child.name.local == 'tab') {
        textBuffer.write('    ');
      }
    }

    final runText = textBuffer.toString();
    if (runText.isNotEmpty) {
      runs.add(DocxRun(
        text: runText,
        isBold: isBold,
        isItalic: isItalic,
        isUnderline: isUnderline,
        isStrike: isStrike,
        fontSize: fontSize,
        color: color,
        highlightColor: highlightColor,
        fontFamily: fontFamily,
      ));
    }
  }

  static DocxImageElement? _parseDrawing(
    XmlElement drawing,
    Map<String, Uint8List> relImages,
  ) {
    // 1. Look for blip with embed attribute
    String? relId;
    for (final blip in drawing.findAllElements('a:blip')) {
      relId = blip.getAttribute('r:embed') ?? blip.getAttribute('embed') ?? blip.getAttribute('r:link');
      if (relId != null) break;
    }

    // Fallback: search any element with attribute ending in :embed or :id
    if (relId == null) {
      for (final desc in drawing.descendants.whereType<XmlElement>()) {
        for (final attr in desc.attributes) {
          if (attr.name.local == 'embed' || attr.name.local == 'id') {
            if (relImages.containsKey(attr.value)) {
              relId = attr.value;
              break;
            }
          }
        }
        if (relId != null) break;
      }
    }

    if (relId == null || !relImages.containsKey(relId)) return null;

    final bytes = relImages[relId]!;

    // Check dimensions in EMUs: 1 inch = 914400 EMUs, 1 point = 12700 EMUs
    double? width;
    double? height;
    final extent = drawing.findAllElements('wp:extent').firstOrNull;
    if (extent != null) {
      final cx = double.tryParse(extent.getAttribute('cx') ?? '');
      final cy = double.tryParse(extent.getAttribute('cy') ?? '');
      if (cx != null && cx > 0) {
        width = (cx / 12700.0).clamp(20.0, 700.0);
      }
      if (cy != null && cy > 0) {
        height = (cy / 12700.0).clamp(20.0, 800.0);
      }
    }

    return DocxImageElement(
      imageBytes: bytes,
      width: width,
      height: height,
    );
  }

  static DocxTable _parseTable(
    XmlElement tblElem,
    Map<String, Uint8List> relImages,
  ) {
    final List<DocxTableRow> rows = [];
    bool isFirstRow = true;

    for (final tr in tblElem.findElements('w:tr')) {
      final List<DocxTableCell> cells = [];
      for (final tc in tr.findElements('w:tc')) {
        final tcPr = tc.findElements('w:tcPr').firstOrNull;
        int colSpan = 1;
        Color? bgColor;

        if (tcPr != null) {
          final gridSpanStr = tcPr.findElements('w:gridSpan').firstOrNull?.getAttribute('w:val');
          if (gridSpanStr != null) {
            colSpan = int.tryParse(gridSpanStr) ?? 1;
          }
          final shd = tcPr.findElements('w:shd').firstOrNull?.getAttribute('w:fill');
          if (shd != null && shd.length == 6 && shd.toLowerCase() != 'auto') {
            try {
              bgColor = Color(int.parse('0xFF$shd'));
            } catch (_) {}
          }
        }

        final List<DocxElement> cellElements = [];
        for (final p in tc.findElements('w:p')) {
          final parsedP = _parseParagraph(p, relImages);
          if (parsedP != null) cellElements.add(parsedP);
        }

        cells.add(DocxTableCell(
          elements: cellElements,
          colSpan: colSpan,
          backgroundColor: bgColor,
        ));
      }

      rows.add(DocxTableRow(
        cells: cells,
        isHeader: isFirstRow,
      ));
      isFirstRow = false;
    }

    return DocxTable(rows: rows);
  }

  static Color? _parseHighlightColor(String name) {
    switch (name.toLowerCase()) {
      case 'yellow':
        return const Color(0xFFFEF08A);
      case 'green':
        return const Color(0xFFBBF7D0);
      case 'cyan':
        return const Color(0xFFA5F3FC);
      case 'magenta':
      case 'pink':
        return const Color(0xFFFBCFE8);
      case 'blue':
        return const Color(0xFFBFDBFE);
      case 'red':
        return const Color(0xFFFECACA);
      case 'darkgray':
        return const Color(0xFF94A3B8);
      case 'lightgray':
        return const Color(0xFFE2E8F0);
      default:
        return null;
    }
  }

  static List<DocxPage> _paginateElements(List<DocxElement> elements) {
    final List<DocxPage> pages = [];
    List<DocxElement> currentPage = [];
    int pageNum = 1;

    for (final el in elements) {
      if (el is DocxPageBreak) {
        if (currentPage.isNotEmpty) {
          pages.add(DocxPage(pageNumber: pageNum++, elements: List.from(currentPage)));
          currentPage.clear();
        }
      } else {
        currentPage.add(el);
        // Fallback natural page break if single page accumulates over 24 paragraphs
        if (currentPage.length >= 24) {
          pages.add(DocxPage(pageNumber: pageNum++, elements: List.from(currentPage)));
          currentPage.clear();
        }
      }
    }

    if (currentPage.isNotEmpty || pages.isEmpty) {
      pages.add(DocxPage(pageNumber: pageNum, elements: currentPage));
    }

    return pages;
  }
}

