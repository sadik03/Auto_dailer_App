import 'dart:io';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:auto_dialer_by_sadik/services/database_helper.dart';
import 'package:auto_dialer_by_sadik/models/contact_model.dart';
import 'package:path_provider/path_provider.dart';
import 'package:csv/csv.dart';
import 'package:share_plus/share_plus.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool _isExporting = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Reports'),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Daily (Today)'),
            Tab(text: 'Weekly (Last 7 Days)'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildReportView(isWeekly: false),
          _buildReportView(isWeekly: true),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _isExporting ? null : () => _handleExport(),
        label: _isExporting 
            ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
            : const Text("Export CSV"),
        icon: _isExporting ? null : const Icon(Icons.download),
      ),
    );
  }

  Widget _buildReportView({required bool isWeekly}) {
    DateTime now = DateTime.now();
    DateTime start;
    DateTime end = now;

    if (isWeekly) {
      start = now.subtract(const Duration(days: 7));
      // Reset time to start of day
      start = DateTime(start.year, start.month, start.day);
    } else {
      start = DateTime(now.year, now.month, now.day);
    }
    
    // End of today
    end = DateTime(now.year, now.month, now.day, 23, 59, 59);

    return FutureBuilder<Map<String, int>>(
      future: DatabaseHelper.instance.getStatsByDateRange(start, end),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        
        if (snapshot.hasError) {
          return Center(child: Text("Error: ${snapshot.error}"));
        }
        
        final stats = snapshot.data ?? {};
        
        if (stats.isEmpty) {
          return const Center(child: Text("No calls recorded in this period."));
        }
        
        int totalCalls = stats.values.fold(0, (sum, count) => sum + count);

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
             Card(
               child: Padding(
                 padding: const EdgeInsets.all(16.0),
                 child: Column(
                   children: [
                     Text(isWeekly ? "Weekly Summary" : "Daily Summary", style: Theme.of(context).textTheme.titleLarge),
                     const SizedBox(height: 8),
                     Text("${DateFormat.yMMMd().format(start)} - ${DateFormat.yMMMd().format(end)}"),
                     const Divider(),
                     Text("$totalCalls", style: const TextStyle(fontSize: 48, fontWeight: FontWeight.bold, color: Colors.blue)),
                     const Text("Total Calls"),
                   ],
                 ),
               ),
             ),
             const SizedBox(height: 16),
             const Text("Breakdown by Status", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
             const SizedBox(height: 8),
             ...stats.entries.map((e) => _buildStatItem(e.key, e.value, totalCalls)),
          ],
        );
      },
    );
  }

  Widget _buildStatItem(String status, int count, int total) {
    double percentage = total > 0 ? count / total : 0;
    Color color = _getColorForStatus(status);
    
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: CircleAvatar(backgroundColor: color, child: Icon(_getIconForStatus(status), color: Colors.white, size: 20)),
        title: Text(status),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text("$count", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(width: 8),
            Text("(${ (percentage * 100).toStringAsFixed(1) }%)", style: const TextStyle(color: Colors.grey)),
          ],
        ),
      ),
    );
  }
  
  Color _getColorForStatus(String status) {
    switch (status.toLowerCase()) {
      case 'answered': return Colors.green;
      case 'unanswered': return Colors.orange;
      case 'failed': return Colors.red;
      case 'skipped': return Colors.grey;
      case 'donotdisturb': return Colors.purple;
      case 'dialing': return Colors.blue;
      default: return Colors.blueGrey;
    }
  }
  
  IconData _getIconForStatus(String status) {
    switch (status.toLowerCase()) {
      case 'answered': return Icons.check;
      case 'unanswered': return Icons.call_missed;
      case 'failed': return Icons.error;
      case 'skipped': return Icons.skip_next;
      case 'donotdisturb': return Icons.do_not_disturb;
      case 'dialing': return Icons.phone;
      default: return Icons.phone_android;
    }
  }

  Future<void> _handleExport() async {
    setState(() => _isExporting = true);
    
    try {
      bool isWeekly = _tabController.index == 1;
      DateTime now = DateTime.now();
      DateTime start = isWeekly 
          ? DateTime(now.year, now.month, now.day).subtract(const Duration(days: 7))
          : DateTime(now.year, now.month, now.day);
      DateTime end = DateTime(now.year, now.month, now.day, 23, 59, 59);
      
      List<ContactModel> contacts = await DatabaseHelper.instance.getContactsForExport(start, end);
      
      if (contacts.isEmpty) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("No data to export.")));
        return;
      }

      // Convert to CSV
      List<List<dynamic>> rows = [];
      // Header
      rows.add(["Name", "Phone", "Status", "Notes", "Last Called", "Retry Count"]);
      
      for (var c in contacts) {
        rows.add([
          c.name,
          c.phoneNumber,
          c.status.name,
          c.notes ?? "",
          c.lastCalledAt?.toIso8601String() ?? "",
          c.retryCount
        ]);
      }
      
      String csvData = const ListToCsvConverter().convert(rows);
      
      // Save file
      final directory = await getApplicationDocumentsDirectory();
      String fileName = "report_${isWeekly ? 'weekly' : 'daily'}_${DateFormat('yyyyMMdd_HHmm').format(now)}.csv";
      final path = "${directory.path}/$fileName";
      final file = File(path);
      await file.writeAsString(csvData);
      
      // Share
      await Share.shareXFiles([XFile(path)], text: 'Call Report CSV', subject: 'Call Report');
      
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Export failed: $e")));
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }
}
