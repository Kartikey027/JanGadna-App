import 'dart:typed_data';
import 'package:excel/excel.dart';
import 'voter.dart';

Uint8List workbook(List<Voter> voters) {
  final book = Excel.createExcel();
  book.rename('Sheet1', 'Voters');
  final sheet = book['Voters'];
  const widths = [28.0, 28.0, 16.0, 16.0, 30.0, 16.0, 18.0];
  final header = CellStyle(
    bold: true,
    fontColorHex: ExcelColor.white,
    backgroundColorHex: ExcelColor.fromHexString('#14574F'),
  );
  for (final f in Field.values) {
    sheet.setColumnWidth(f.index, widths[f.index]);
    sheet.cell(CellIndex.indexByColumnRow(columnIndex: f.index, rowIndex: 0))
      ..value = TextCellValue(f.label)
      ..cellStyle = header;
  }
  for (final v in voters) {
    // Explicit text keeps leading zeros, slashes and formula-like input intact.
    sheet.appendRow([for (final f in Field.values) TextCellValue(v[f])]);
  }
  return Uint8List.fromList(book.encode()!);
}
