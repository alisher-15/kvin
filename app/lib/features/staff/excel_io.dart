import 'dart:typed_data';

import 'package:excel/excel.dart';

/// A-5: Excel template / parsing for cars, and generic export of registries.
abstract final class ExcelIo {
  static const carColumns = ['VIN', 'Марка / Make', 'Модель / Model', 'Год / Year', 'Цвет / Color', 'Примечание / Notes'];

  static Uint8List carTemplate() {
    final x = Excel.createExcel();
    final sheet = x[x.getDefaultSheet()!];
    sheet.appendRow([for (final c in carColumns) TextCellValue(c)]);
    sheet.appendRow([
      TextCellValue('LVVDB11B0RD000001'),
      TextCellValue('Chery'),
      TextCellValue('Tiggo 7 Pro'),
      IntCellValue(2025),
      TextCellValue('White'),
      TextCellValue(''),
    ]);
    return Uint8List.fromList(x.encode()!);
  }

  /// Returns rows as maps for staff_import_cars; first row is treated as header if it has no VIN.
  static List<Map<String, dynamic>> parseCars(Uint8List bytes) {
    final x = Excel.decodeBytes(bytes);
    final sheet = x.tables[x.tables.keys.first]!;
    final out = <Map<String, dynamic>>[];
    for (var r = 0; r < sheet.maxRows; r++) {
      final row = sheet.row(r);
      String cell(int i) => i < row.length ? (row[i]?.value?.toString() ?? '').trim() : '';
      final vin = cell(0).replaceAll(RegExp(r'\s'), '').toUpperCase();
      if (vin.isEmpty) continue;
      if (r == 0 && vin.length != 17) continue; // header
      out.add({
        'vin': vin,
        'make': cell(1),
        'model': cell(2),
        'year': cell(3).replaceAll(RegExp(r'\.0$'), ''),
        'color': cell(4),
        'notes': cell(5),
      });
    }
    return out;
  }

  static Uint8List export(List<String> header, List<List<Object?>> data) {
    final x = Excel.createExcel();
    final sheet = x[x.getDefaultSheet()!];
    sheet.appendRow([for (final h in header) TextCellValue(h)]);
    for (final row in data) {
      sheet.appendRow([
        for (final v in row)
          v == null
              ? TextCellValue('')
              : v is int
                  ? IntCellValue(v)
                  : v is num
                      ? DoubleCellValue(v.toDouble())
                      : TextCellValue(v.toString()),
      ]);
    }
    return Uint8List.fromList(x.encode()!);
  }
}
