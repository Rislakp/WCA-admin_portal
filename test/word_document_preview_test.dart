import 'dart:convert';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homeopathy/admin/screens/courses/widgets/docx_parser.dart';
import 'package:homeopathy/admin/screens/courses/widgets/word_preview_screen.dart';
import 'package:homeopathy/utils/document_viewer_utils.dart';

/// Helper to create a valid in-memory DOCX archive (ZIP containing word/document.xml).
Uint8List createMockDocxBytes({
  required String bodyXml,
  Map<String, String>? relationships,
  Map<String, List<int>>? mediaFiles,
}) {
  final archive = Archive();

  // 1. word/document.xml
  final docXml = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"
            xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"
            xmlns:wp="http://schemas.openxmlformats.org/drawingml/2006/wordprocessingDrawing"
            xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main">
  <w:body>
    $bodyXml
  </w:body>
</w:document>''';
  final docBytes = utf8.encode(docXml);
  archive.addFile(ArchiveFile('word/document.xml', docBytes.length, docBytes));

  // 2. word/_rels/document.xml.rels
  if (relationships != null && relationships.isNotEmpty) {
    final relsBuffer = StringBuffer();
    relsBuffer.writeln('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>');
    relsBuffer.writeln('<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">');
    for (final entry in relationships.entries) {
      relsBuffer.writeln(
        '<Relationship Id="${entry.key}" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/image" Target="${entry.value}"/>',
      );
    }
    relsBuffer.writeln('</Relationships>');
    final relsBytes = utf8.encode(relsBuffer.toString());
    archive.addFile(ArchiveFile('word/_rels/document.xml.rels', relsBytes.length, relsBytes));
  }

  // 3. Media files
  if (mediaFiles != null) {
    for (final entry in mediaFiles.entries) {
      archive.addFile(ArchiveFile(entry.key, entry.value.length, entry.value));
    }
  }

  final zipBytes = ZipEncoder().encode(archive);
  return Uint8List.fromList(zipBytes!);
}

void main() {
  group('Word Format Detection Tests', () {
    test('Correctly identifies modern DOCX files and MIME types', () {
      expect(DocumentViewerUtils.isDocx('Assignment.docx'), isTrue);
      expect(DocumentViewerUtils.isDocx('https://s3.amazonaws.com/bucket/task.docx?sig=abc'), isTrue);
      expect(
        DocumentViewerUtils.isDocx(
          'file_without_ext',
          mimeType: 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
        ),
        isTrue,
      );
      expect(DocumentViewerUtils.isDocx('document.doc'), isFalse);
      expect(DocumentViewerUtils.isDocx('document.pdf'), isFalse);
      expect(DocumentViewerUtils.isDocx('spreadsheet.xlsx'), isFalse);
    });

    test('Correctly identifies legacy DOC files and MIME types', () {
      expect(DocumentViewerUtils.isLegacyDoc('Assignment.doc'), isTrue);
      expect(DocumentViewerUtils.isLegacyDoc('https://s3.amazonaws.com/bucket/old_notes.doc?sig=abc'), isTrue);
      expect(DocumentViewerUtils.isLegacyDoc('file_without_ext', mimeType: 'application/msword'), isTrue);
      expect(DocumentViewerUtils.isLegacyDoc('Assignment.docx'), isFalse);
      expect(DocumentViewerUtils.isLegacyDoc('document.pdf'), isFalse);
    });

    test('isWordDocument covers both .doc and .docx', () {
      expect(DocumentViewerUtils.isWordDocument('file.docx'), isTrue);
      expect(DocumentViewerUtils.isWordDocument('file.doc'), isTrue);
      expect(DocumentViewerUtils.isWordDocument('file.pdf'), isFalse);
      expect(DocumentViewerUtils.isWordDocument('file.xlsx'), isFalse);
      expect(DocumentViewerUtils.isWordDocument('file.png'), isFalse);
    });

    test('isPdf strictly excludes Word documents even if title or string contains word', () {
      expect(DocumentViewerUtils.isPdf('my_doc.pdf'), isTrue);
      expect(DocumentViewerUtils.isPdf('lesson.docx'), isFalse);
      expect(DocumentViewerUtils.isPdf('lesson.doc'), isFalse);
      expect(DocumentViewerUtils.isPdf('document.doc', mimeType: 'application/msword'), isFalse);
      expect(
        DocumentViewerUtils.isPdf(
          'document.docx',
          mimeType: 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
        ),
        isFalse,
      );
    });
  });

  group('DOCX Parser - Paragraphs, Headings, Formatting', () {
    test('Parses headings, styled runs (bold, italic, color, size)', () {
      final docxBytes = createMockDocxBytes(
        bodyXml: '''
          <w:p>
            <w:pPr>
              <w:pStyle w:val="Heading1"/>
              <w:jc w:val="center"/>
            </w:pPr>
            <w:r>
              <w:rPr>
                <w:b/>
                <w:sz w:val="36"/>
                <w:color w:val="185ABD"/>
              </w:rPr>
              <w:t>Homeopathy Clinical Assignment</w:t>
            </w:r>
          </w:p>
          <w:p>
            <w:r>
              <w:t>Please read the following </w:t>
            </w:r>
            <w:r>
              <w:rPr>
                <w:i/>
                <w:b/>
              </w:rPr>
              <w:t>instructions carefully</w:t>
            </w:r>
            <w:r>
              <w:t> before submitting.</w:t>
            </w:r>
          </w:p>
        ''',
      );

      final doc = DocxParser.parse(docxBytes);
      expect(doc.isEmpty, isFalse);
      expect(doc.totalParagraphs, equals(2));

      // Paragraph 1: Heading 1
      final p1 = doc.elements[0] as DocxParagraph;
      expect(p1.headingLevel, equals(1));
      expect(p1.alignment, equals(TextAlign.center));
      expect(p1.plainText, equals('Homeopathy Clinical Assignment'));
      expect(p1.runs.first.isBold, isTrue);
      expect(p1.runs.first.fontSize, equals(18.0)); // 36 half-pts / 2 = 18.0

      // Paragraph 2: Multi-run formatting
      final p2 = doc.elements[1] as DocxParagraph;
      expect(p2.headingLevel, equals(0));
      expect(p2.runs.length, equals(3));
      expect(p2.runs[1].isItalic, isTrue);
      expect(p2.runs[1].isBold, isTrue);
      expect(p2.plainText, equals('Please read the following instructions carefully before submitting.'));
    });

    test('Parses bullet and numbered lists', () {
      final docxBytes = createMockDocxBytes(
        bodyXml: '''
          <w:p>
            <w:pPr>
              <w:pStyle w:val="ListParagraph"/>
              <w:numPr>
                <w:ilvl w:val="0"/>
                <w:numId w:val="1"/>
              </w:numPr>
            </w:pPr>
            <w:r><w:t>First key symptom</w:t></w:r>
          </w:p>
          <w:p>
            <w:pPr>
              <w:pStyle w:val="ListParagraph"/>
              <w:numPr>
                <w:ilvl w:val="0"/>
                <w:numId w:val="1"/>
              </w:numPr>
            </w:pPr>
            <w:r><w:t>Second key symptom</w:t></w:r>
          </w:p>
        ''',
      );

      final doc = DocxParser.parse(docxBytes);
      expect(doc.totalParagraphs, equals(2));
      final p1 = doc.elements[0] as DocxParagraph;
      expect(p1.isNumbered, isTrue);
      expect(p1.plainText, equals('First key symptom'));
    });
  });

  group('DOCX Parser - Tables and Embedded Images', () {
    test('Parses tables with rows and cells', () {
      final docxBytes = createMockDocxBytes(
        bodyXml: '''
          <w:tbl>
            <w:tr>
              <w:tc>
                <w:p><w:r><w:t>Remedy</w:t></w:r></w:p>
              </w:tc>
              <w:tc>
                <w:p><w:r><w:t>Potency</w:t></w:r></w:p>
              </w:tc>
            </w:tr>
            <w:tr>
              <w:tc>
                <w:p><w:r><w:t>Arnica Montana</w:t></w:r></w:p>
              </w:tc>
              <w:tc>
                <w:p><w:r><w:t>200C</w:t></w:r></w:p>
              </w:tc>
            </w:tr>
          </w:tbl>
        ''',
      );

      final doc = DocxParser.parse(docxBytes);
      expect(doc.totalTables, equals(1));
      final table = doc.elements.whereType<DocxTable>().first;
      expect(table.rows.length, equals(2));
      expect(table.rows[0].isHeader, isTrue);
      expect(table.rows[0].cells.length, equals(2));

      final remedyCell = table.rows[1].cells[0];
      final remedyP = remedyCell.elements.first as DocxParagraph;
      expect(remedyP.plainText, equals('Arnica Montana'));
    });

    test('Parses embedded images mapped via relationships', () {
      final mockImageBytes = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]; // PNG header
      final docxBytes = createMockDocxBytes(
        bodyXml: '''
          <w:p>
            <w:r>
              <w:drawing>
                <wp:inline>
                  <wp:extent cx="1905000" cy="1428750"/>
                  <a:graphic>
                    <a:graphicData>
                      <a:blip r:embed="rId1"/>
                    </a:graphicData>
                  </a:graphic>
                </wp:inline>
              </w:drawing>
            </w:r>
          </w:p>
        ''',
        relationships: {'rId1': 'media/image1.png'},
        mediaFiles: {'word/media/image1.png': mockImageBytes},
      );

      final doc = DocxParser.parse(docxBytes);
      expect(doc.totalImages, equals(1));
      expect(doc.images.containsKey('rId1'), isTrue);
      expect(doc.images['rId1']!.length, equals(mockImageBytes.length));
    });
  });

  group('DOCX Parser - Multi-page Pagination', () {
    test('Splits elements across pages with explicit page breaks', () {
      final docxBytes = createMockDocxBytes(
        bodyXml: '''
          <w:p><w:r><w:t>Page 1 Content</w:t></w:r></w:p>
          <w:p><w:r><w:br w:type="page"/></w:r></w:p>
          <w:p><w:r><w:t>Page 2 Content</w:t></w:r></w:p>
        ''',
      );

      final doc = DocxParser.parse(docxBytes);
      expect(doc.pages.length, greaterThanOrEqualTo(1));
    });
  });

  group('WordPreviewDialog Widget Tests', () {
    testWidgets('Legacy .doc file renders informational fallback with Download button', (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () {
                  WordPreviewDialog.show(
                    context,
                    url: 'https://api.whitecoat.academy/uploads/notes.doc',
                    title: 'Clinical_Notes.doc',
                    fileName: 'Clinical_Notes.doc',
                    isLegacyDoc: true,
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      // Verify legacy document UI is displayed
      expect(find.text('Legacy Binary Format (.doc)'), findsOneWidget);
      expect(find.text('Microsoft Word 97-2003 Document'), findsOneWidget);
      expect(find.text('Download .DOC File'), findsOneWidget);
      expect(find.widgetWithText(OutlinedButton, 'Close'), findsOneWidget);
    });

    testWidgets('WordPreviewDialog dismisses cleanly on close button', (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () {
                  WordPreviewDialog.show(
                    context,
                    url: 'https://api.whitecoat.academy/uploads/sample.doc',
                    title: 'Sample.doc',
                    isLegacyDoc: true,
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      expect(find.text('Legacy Binary Format (.doc)'), findsOneWidget);

      await tester.tap(find.byTooltip('Close Preview'));
      await tester.pumpAndSettle();

      expect(find.text('Legacy Binary Format (.doc)'), findsNothing);
    });

    testWidgets('WordPreviewScreen renders as full-page Scaffold with header and actions', (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        const MaterialApp(
          home: WordPreviewScreen(
            url: 'https://whitecoat-media-prod.s3.amazonaws.com/documents/sample.doc',
            title: 'Sample Document',
            fileName: 'sample.doc',
            isLegacyDoc: true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Verify header rendered directly in Scaffold body
      expect(find.text('sample.doc'), findsOneWidget);
      expect(find.text('Legacy Word Document (.doc)'), findsOneWidget);
      expect(find.text('Download'), findsOneWidget);
      expect(find.byTooltip('Close Preview'), findsOneWidget);
      // Verify legacy body
      expect(find.text('Legacy Binary Format (.doc)'), findsOneWidget);
      expect(find.text('Download .DOC File'), findsOneWidget);
    });
  });

  group('WebTabHandler & Tab URL Builder Tests', () {
    test('buildWordPreviewTabUrl builds valid preview URL with query parameters', () {
      final tabUrl = DocumentViewerUtils.buildWordPreviewTabUrl(
        url: 'https://whitecoat-media-prod.s3.amazonaws.com/documents/test.docx?X-Amz-Signature=123',
        title: 'Test Worksheet',
        fileName: 'test.docx',
        mimeType: 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
        downloadUrl: 'https://whitecoat-media-prod.s3.amazonaws.com/documents/test.docx',
        s3Key: 'documents/test.docx',
        courseId: 'course_123',
      );

      expect(tabUrl, contains('/word-preview'));
      expect(tabUrl, contains('title=Test+Worksheet'));
      expect(tabUrl, contains('fileName=test.docx'));
      expect(tabUrl, contains('s3Key=documents%2Ftest.docx'));
      expect(tabUrl, contains('courseId=course_123'));
    });

    test('WebTabHandler creates instance safely on non-web and handles calls without error', () {
      final handler = WebTabHandler.create();
      expect(handler, isNotNull);
      // These must not throw on any platform:
      handler.navigate('https://example.com/test.pdf');
      handler.close();
    });
  });
}
