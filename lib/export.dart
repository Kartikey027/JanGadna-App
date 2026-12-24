import 'dart:typed_data';

import 'package:excel/excel.dart';

import 'voter.dart';
import 'language.dart';

Uint8List exportWorkbook((List<Voter>, bool) request) =>
    workbook(request.$1, hindi: request.$2);

Uint8List workbook(List<Voter> voters, {bool hindi = false}) {
  final t = Words(hindi);
  final title = t('Voters', 'मतदाता');
  final book = Excel.createExcel();
  book.rename('Sheet1', title);
  final sheet = book[title];
  const widths = [28.0, 28.0, 16.0, 16.0, 30.0, 16.0, 18.0];
  final header = CellStyle(
    bold: true,
    fontColorHex: ExcelColor.white,
    backgroundColorHex: ExcelColor.fromHexString('#14574F'),
  );
  for (final f in Field.values) {
    sheet.setColumnWidth(f.index, widths[f.index]);
    sheet.cell(CellIndex.indexByColumnRow(columnIndex: f.index, rowIndex: 0))
      ..value = TextCellValue(t.field(f))
      ..cellStyle = header;
  }
  for (final v in voters) {
    // Explicit text keeps leading zeros, slashes and formula-like input intact.
    sheet.appendRow([for (final f in Field.values) TextCellValue(v[f])]);
  }
  return Uint8List.fromList(book.encode()!);
}
