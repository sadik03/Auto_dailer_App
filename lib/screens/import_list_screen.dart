import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:auto_dialer_by_sadik/services/file_service.dart';
import 'package:auto_dialer_by_sadik/providers/lists_provider.dart';

class ImportListScreen extends StatefulWidget {
  const ImportListScreen({super.key});

  @override
  State<ImportListScreen> createState() => _ImportListScreenState();
}

class _ImportListScreenState extends State<ImportListScreen> {
  final FileService _fileService = FileService();
  final TextEditingController _nameController = TextEditingController();
  
  FileImportResult? _importResult;
  bool _isProcessing = false;

  Future<void> _pickFile() async {
    setState(() {
      _isProcessing = true;
      _importResult = null;
    });

    try {
      final result = await _fileService.pickAndParseFile();
      setState(() {
        _importResult = result;
        if (result != null && _nameController.text.isEmpty) {
           // Default name? "List - Date"
           _nameController.text = "List ${DateTime.now().toString().split('.')[0]}";
        }
      });
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error picking file: $e"), backgroundColor: Colors.red),
      );
    } finally {
      setState(() {
        _isProcessing = false;
      });
    }
  }

  Future<void> _saveList() async {
    if (_importResult == null) return;
    if (_nameController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please enter a list name")),
      );
      return;
    }

    final provider = Provider.of<ListsProvider>(context, listen: false);
    await provider.saveNewList(_nameController.text.trim(), _importResult!);
    
    if (mounted) {
      if (provider.error != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(provider.error!), backgroundColor: Colors.red),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("List saved successfully"), backgroundColor: Colors.green),
        );
        Navigator.pop(context);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Import Contact List")),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ElevatedButton.icon(
              onPressed: _isProcessing ? null : _pickFile,
              icon: const Icon(Icons.upload_file),
              label: Text(_isProcessing ? "Processing..." : "Select Excel or CSV File"),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
            ),
            const SizedBox(height: 20),
            
            if (_importResult != null) ...[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    children: [
                      _buildStatRow("Total Found", "${_importResult!.totalFound}"),
                      _buildStatRow("Invalid (No Phone)", "${_importResult!.invalidRemoved}", color: Colors.red),
                      _buildStatRow("Duplicates Removed", "${_importResult!.duplicatesRemoved}", color: Colors.orange),
                      const Divider(),
                      _buildStatRow("Ready to Import", "${_importResult!.contacts.length}", color: Colors.green, isBold: true),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              TextField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: "List Name",
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: _saveList,
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  backgroundColor: Theme.of(context).primaryColor,
                  foregroundColor: Colors.white,
                ),
                child: const Text("Save List"),
              ),
            ] else if (!_isProcessing) 
              const Center(
                child: Padding(
                  padding: EdgeInsets.only(top: 40),
                  child: Text("Select a file to preview contents", style: TextStyle(color: Colors.grey)),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatRow(String label, String value, {Color? color, bool isBold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(fontWeight: isBold ? FontWeight.bold : FontWeight.normal)),
          Text(
            value, 
            style: TextStyle(
              fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
