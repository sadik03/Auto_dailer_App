import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:auto_dialer_by_sadik/providers/lists_provider.dart';
import 'package:auto_dialer_by_sadik/providers/dialer_provider.dart';
import 'package:auto_dialer_by_sadik/models/contact_model.dart';
import 'package:auto_dialer_by_sadik/screens/import_list_screen.dart';

class ListsScreen extends StatelessWidget {
  final Function(int) onTabChange;

  const ListsScreen({super.key, required this.onTabChange});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Saved Lists")),
      body: Consumer<ListsProvider>(
        builder: (context, listsProvider, child) {
          if (listsProvider.isLoading) {
            return const Center(child: CircularProgressIndicator());
          }
          
          if (listsProvider.savedLists.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.list_alt, size: 64, color: Colors.grey),
                  const SizedBox(height: 16),
                  const Text("No lists found.", style: TextStyle(fontSize: 18, color: Colors.grey)),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (context) => const ImportListScreen()),
                      );
                    },
                    child: const Text("Import Your First List"),
                  ),
                ],
              ),
            );
          }
          
          return ListView.builder(
            itemCount: listsProvider.savedLists.length,
            itemBuilder: (context, index) {
              final list = listsProvider.savedLists[index];
              return Card(
                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: ListTile(
                  title: Text(list.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text("${list.totalCount} contacts • ${list.createdAt.toString().split(' ')[0]}"),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.delete, color: Colors.red),
                        onPressed: () => _confirmDelete(context, listsProvider, list.id!),
                      ),
                      const Icon(Icons.chevron_right),
                    ],
                  ),
                  onTap: () => _showListOptions(context, list),
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const ImportListScreen()),
          );
        },
        child: const Icon(Icons.add),
      ),
    );
  }

  void _confirmDelete(BuildContext context, ListsProvider provider, int id) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Delete List?"),
        content: const Text("This will remove the list and all its contacts permanently."),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Cancel")),
          TextButton(
            onPressed: () {
              provider.deleteList(id);
              Navigator.pop(ctx);
            },
            child: const Text("Delete", style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  void _showListOptions(BuildContext context, ContactListModel list) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.play_arrow, color: Colors.green),
              title: const Text("Start Calling Session"),
              subtitle: const Text("Load this list to the dialer"),
              onTap: () {
                Navigator.pop(ctx);
                _loadListToDialer(context, list);
              },
            ),
            ListTile(
              leading: const Icon(Icons.info),
              title: const Text("View Details (Future)"),
              onTap: () {
                Navigator.pop(ctx);
                // Future: Show contacts in this list
              },
            ),
          ],
        ),
      ),
    );
  }

  void _loadListToDialer(BuildContext context, ContactListModel list) async {
    final dialer = Provider.of<DialerProvider>(context, listen: false);
    await dialer.loadListForSession(list);
    
    if (context.mounted) {
       // Switch to Dialer Tab
       onTabChange(0); // Assuming Tab 0 is Dialer
       
       ScaffoldMessenger.of(context).showSnackBar(
         SnackBar(content: Text("Loaded '${list.name}' to Dialer")),
       );
    }
  }
}
