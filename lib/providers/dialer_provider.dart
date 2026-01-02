import 'dart:async';
import 'package:flutter/material.dart';
import 'package:auto_dialer_by_sadik/models/contact_model.dart';
import 'package:auto_dialer_by_sadik/services/database_helper.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:phone_state/phone_state.dart';
import 'package:call_log/call_log.dart';
import 'package:flutter_phone_direct_caller/flutter_phone_direct_caller.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

class DialerProvider with ChangeNotifier {
  // Constants
  static const int _maxRetries = 2;
  static const Duration _callEndDelay = Duration(seconds: 3);
  static const Duration _callLogWindow = Duration(minutes: 5);

  List<ContactModel> _contacts = [];
  ContactListModel? _activeList;
  
  bool _isCalling = false;
  int _currentIndex = 0;
  StreamSubscription<PhoneState>? _phoneStateSubscription;
  PhoneStateStatus _lastPhoneStatus = PhoneStateStatus.NOTHING;
  String? _errorMessage;
  bool _isDisposed = false;
  bool _isLoading = false;

  // Services

  // Getters
  List<ContactModel> get contacts => _contacts;
  ContactListModel? get activeList => _activeList;
  bool get isCalling => _isCalling;
  bool get isLoading => _isLoading;
  int get currentIndex => _currentIndex;
  String? get errorMessage => _errorMessage;
  ContactModel? get currentContact =>
      (_currentIndex < _contacts.length) ? _contacts[_currentIndex] : null;

  DialerProvider() {
    _initPhoneStateListener();
  }

  void _initPhoneStateListener() {
    _phoneStateSubscription = PhoneState.stream.listen((event) {
        _handlePhoneStateChange(event.status);
    });
  }

  void _handlePhoneStateChange(PhoneStateStatus status) {
    debugPrint("Phone State Changed: $status");
    
    // Logic to detect call end and progress
    if (_isCalling && _lastPhoneStatus != status) {
       if (status == PhoneStateStatus.CALL_ENDED) {
         // Call ended
         // Wait a bit and dial next
         Future.delayed(_callEndDelay, () {
            if (!_isDisposed) {
              _checkCallStatusAndProceed();
            }
         });
       }
    }
    _lastPhoneStatus = status;
  }
  
  Future<void> loadListForSession(ContactListModel list) async {
    if (_isCalling) return; // Cannot switch while calling
    
    _isLoading = true;
    _errorMessage = null;
    _notify();
    
    try {
      _activeList = list;
      _contacts = await DatabaseHelper.instance.getContactsForList(list.id!);
      _currentIndex = 0;
      
      // Resume logic
      int firstPending = _contacts.indexWhere((c) => 
        c.status == CallStatus.pending || 
        c.status == CallStatus.unanswered || 
        (c.status == CallStatus.failed && c.retryCount < _maxRetries)
      );
      
      if (firstPending != -1) {
        _currentIndex = firstPending;
      }
      
    } catch (e) {
      _errorMessage = "Failed to load contacts: $e";
    } finally {
      _isLoading = false;
      _notify();
    }
  }

  Future<void> _checkCallStatusAndProceed() async {
    if (currentContact == null || !_isCalling) return;

    try {
      // Get the last outgoing call log
      Iterable<CallLogEntry> entries = await CallLog.query(
        dateFrom: DateTime.now().subtract(_callLogWindow).millisecondsSinceEpoch,
        type: CallType.outgoing,
      );

      // Check if we find a matching number
      bool answered = false;
      // Sanitize current contact phone
      String currentPhone = _normalizePhoneNumber(currentContact!.phoneNumber);
      
      // Look for the most recent call
      if (entries.isNotEmpty) {
        for (var entry in entries) {
           String logPhone = _normalizePhoneNumber(entry.number ?? '');
           
           // Match logic: strict or contains
           if (currentPhone.isNotEmpty && (logPhone.contains(currentPhone) || currentPhone.contains(logPhone))) {
               if ((entry.duration ?? 0) > 0) {
                 answered = true;
               }
               break; 
           }
        }
      }

      if (answered) {
        currentContact!.status = CallStatus.answered;
      } else {
        currentContact!.status = CallStatus.unanswered;
      }
      
      currentContact!.lastCalledAt = DateTime.now();

      // Update DB
      _updateContactInDb(currentContact!);
      
      _notify();
      _moveToNextOrRetry();

    } catch (e) {
      debugPrint("Error checking call log: $e");
    
      currentContact!.status = CallStatus.unanswered;
      currentContact!.lastCalledAt = DateTime.now();
      _updateContactInDb(currentContact!);
      _moveToNextOrRetry();
    }
  }
  
  void _updateContactInDb(ContactModel contact) {
      if (contact.id != null) {
          DatabaseHelper.instance.updateContact(contact);
      }
  }

  Future<void> updateCurrentContactStatus(CallStatus status) async {
    if (currentContact == null) return;
    currentContact!.status = status;
    currentContact!.lastCalledAt = DateTime.now();
  
    currentContact!.lastCalledAt ??= DateTime.now();
    
    _updateContactInDb(currentContact!);
    _notify();
  }

  Future<void> updateCurrentContactNotes(String notes) async {
    if (currentContact == null) return;
    currentContact!.notes = notes;
    _updateContactInDb(currentContact!);
    _notify();
  }

  String _normalizePhoneNumber(String phone) {
    return phone.replaceAll(RegExp(r'[^0-9]'), '');
  }

  Future<void> pickFile() async {
    _errorMessage = "Use the Lists tab to import contacts.";
    _notify();
  }

  Future<void> startCalling() async {
    if (_contacts.isEmpty) return;
    _errorMessage = null;

    // Request permissions
    Map<Permission, PermissionStatus> statuses = await [
      Permission.phone,
      Permission.ignoreBatteryOptimizations, 
      Permission.contacts, 
      Permission.systemAlertWindow, 
      
    ].request();
    
    // Check crucial permissions
    if (statuses[Permission.phone] != PermissionStatus.granted) {
          _errorMessage = "Permissions denied. Cannot start calling.";
          _notify();
          return;
    }

    // Enable Wakelock to keep app running
    WakelockPlus.enable();
    
    _isCalling = true;
    _dialCurrent();
    _notify();
  }

  void stopCalling() {
    _isCalling = false;
    WakelockPlus.disable();
    _notify();
  }

  void _dialCurrent() async {
    if (!_isCalling) return;
    if (_currentIndex >= _contacts.length) {
      stopCalling();
      return;
    }

    ContactModel contact = _contacts[_currentIndex];

    // Skip if already answered
    if (contact.status == CallStatus.answered) {
      _currentIndex++;
      Future.microtask(() => _dialCurrent());
      return;
    }

    // Check retries
    if (contact.retryCount >= _maxRetries) {
      // Max retries reached, skip
      if (contact.status != CallStatus.answered) {
         contact.status = CallStatus.failed;
         _updateContactInDb(contact);
      }
      _currentIndex++;
      Future.microtask(() => _dialCurrent());
      return;
    }

    // Perform Call
    contact.status = CallStatus.dialing;
    _updateContactInDb(contact);
    _notify();
    
    try {
      // Use Direct Caller
      bool? res = await FlutterPhoneDirectCaller.callNumber(contact.phoneNumber);
      if (res != true) {
         debugPrint("Direct call failed, trying fallback");
         _handleLaunchError();
      }
    } catch (e) {
      debugPrint("Error launching call: $e");
      _handleLaunchError();
    }
  }
  
  void _handleLaunchError() {
    
      Future.delayed(Duration(seconds: 1), () {
          if (!_isDisposed) {
              _moveToNextOrRetry();
          }
      });
  }

  void _moveToNextOrRetry() {
    if (!_isCalling) return;
    
    ContactModel contact = _contacts[_currentIndex];
    
    // If it was answered, we are done with this contact
    if (contact.status == CallStatus.answered) {
      _currentIndex++;
    } else {
      // Not answered
      contact.retryCount++;
      if (contact.retryCount >= _maxRetries) {
        
        _currentIndex++;
      } else {
      
      }
    }
    
    _notify();
    _dialCurrent();
  }
  
  void _notify() {
    if (!_isDisposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    _phoneStateSubscription?.cancel();
    WakelockPlus.disable();
    super.dispose();
  }
}
