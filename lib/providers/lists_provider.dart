import 'package:flutter/material.dart';
import 'package:auto_dialer_by_sadik/models/contact_model.dart';
import 'package:auto_dialer_by_sadik/services/database_helper.dart';
import 'package:auto_dialer_by_sadik/services/file_service.dart';

class ListsProvider with ChangeNotifier {
  List<ContactListModel> _savedLists = [];
  bool _isLoading = false;
  String? _error;
  
  List<ContactListModel> get savedLists => _savedLists;
  bool get isLoading => _isLoading;
  String? get error => _error;
  
  ListsProvider() {
    loadLists();
  }
  
  Future<void> loadLists() async {
    _isLoading = true;
    notifyListeners();
    
    try {
      _savedLists = await DatabaseHelper.instance.getAllLists();
    } catch (e) {
      _error = "Failed to load lists: $e";
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
  
  Future<void> saveNewList(String name, FileImportResult importResult) async {
    _isLoading = true;
    notifyListeners();
    
    try {
      // 1. Create List entry
      ContactListModel newList = ContactListModel(
        name: name,
        createdAt: DateTime.now(),
        totalCount: importResult.contacts.length,
      );
      
      int listId = await DatabaseHelper.instance.createList(newList);
      
      // 2. Save Contacts
      await DatabaseHelper.instance.insertContacts(listId, importResult.contacts);
      
      // 3. Reload
      await loadLists();
      
    } catch (e) {
      _error = "Failed to save list: $e";
      debugPrint(_error);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
  
  Future<void> deleteList(int id) async {
     try {
       await DatabaseHelper.instance.deleteList(id);
       await loadLists();
     } catch (e) {
       _error = "Failed to delete list: $e";
       notifyListeners();
     }
  }
  
  void clearError() {
    _error = null;
    notifyListeners();
  }
}
