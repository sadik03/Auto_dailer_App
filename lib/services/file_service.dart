import 'dart:io';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:file_picker/file_picker.dart';
import 'package:csv/csv.dart';
import 'package:excel/excel.dart';
import 'package:auto_dialer_by_sadik/models/contact_model.dart';

class FileImportResult {
  final List<ContactModel> contacts;
  final int totalFound;
  final int duplicatesRemoved;
  final int invalidRemoved;

  FileImportResult({
    required this.contacts,
    required this.totalFound,
    required this.duplicatesRemoved,
    required this.invalidRemoved,
  });
}

class FileService {
  Future<FileImportResult?> pickAndParseFile() async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['csv', 'txt', 'xlsx'],
      );

      if (result != null) {
        File file = File(result.files.single.path!);
        String extension = result.files.single.extension?.toLowerCase() ?? '';
        
        List<ContactModel> rawContacts = [];
        
        if (extension == 'xlsx') {
          rawContacts = await _parseExcel(file);
        } else {
          rawContacts = await _parseCSV(file);
        }
        
        return _processContacts(rawContacts);
      } else {
        // User canceled
        return null;
      }
    } catch (e) {
      debugPrint("Error picking file: $e");
      rethrow;
    }
  }

  FileImportResult _processContacts(List<ContactModel> raw) {
    int total = raw.length;
    int invalid = 0;
    
    
    List<ContactModel> validFormat = raw.where((c) {
      if (c.phoneNumber.isEmpty || c.phoneNumber.length < 3) {
        invalid++;
        return false;
      }
      return true;
    }).toList();

    
    Map<String, ContactModel> unique = {};
    for (var c in validFormat) {
      unique[c.phoneNumber] = c;
    }

    int duplicates = validFormat.length - unique.length;

    return FileImportResult(
      contacts: unique.values.toList(),
      totalFound: total,
      duplicatesRemoved: duplicates,
      invalidRemoved: invalid,
    );
  }

  Future<List<ContactModel>> _parseExcel(File file) async {
    var bytes = await file.readAsBytes();
    var excel = Excel.decodeBytes(bytes);
    List<ContactModel> contacts = [];

    // Assume first sheet
    if (excel.tables.isNotEmpty) {
      var table = excel.tables.values.first;
      
      bool headerSkipped = false;
      for (var row in table.rows) {
        if (!headerSkipped) {
          
          if (row.isNotEmpty && row[0] != null && 
              (row[0]!.value.toString().toLowerCase().contains('name') || 
               row[0]!.value.toString().toLowerCase().contains('phone'))) {
            headerSkipped = true;
            continue;
          }
          
          headerSkipped = true; 
       
        }
        
        List<dynamic> rowData = row.map((e) => e?.value).toList();
       
        try {
           contacts.add(ContactModel.fromList(rowData));
        } catch (e) {
           debugPrint("Error parsing excel row: $e");
        }
      }
    }
    return contacts;
  }

  Future<List<ContactModel>> _parseCSV(File file) async {
    final input = file.openRead();
    final fields = await input
        .transform(utf8.decoder)
        .transform(CsvToListConverter())
        .toList();

    List<ContactModel> contacts = [];

    
    bool isHeader(List<dynamic> row) {
      if (row.isEmpty) return false;
      
      String first = row[0].toString();
      if (first.toLowerCase().contains('name') || first.toLowerCase().contains('phone')) return true;
      return false;
    }

    int startIndex = 0;
    if (fields.isNotEmpty && isHeader(fields[0])) {
      startIndex = 1;
    }

    for (int i = startIndex; i < fields.length; i++) {
      try {
        contacts.add(ContactModel.fromList(fields[i]));
      } catch (e) {
        debugPrint("Error parsing row $i: $e");
      }
    }

    return contacts;
  }
}
