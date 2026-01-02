import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:auto_dialer_by_sadik/providers/dialer_provider.dart';
import 'package:auto_dialer_by_sadik/models/contact_model.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  DialerProvider? _provider;

  @override
  void initState() {
    super.initState();
    // Listen for errors
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _provider = Provider.of<DialerProvider>(context, listen: false);
      _provider?.addListener(_onError);
    });
  }

  void _onError() {
    if (!mounted) return;
    final provider = _provider;
    if (provider != null && provider.errorMessage != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(provider.errorMessage!),
          backgroundColor: Colors.red,
        ),
      );
    }
  }
  
  @override
  void dispose() {
    _provider?.removeListener(_onError);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Use Consumer to rebuild when provider changes
    return Consumer<DialerProvider>(
      builder: (context, dialerProvider, child) {
        
        return Scaffold(
          appBar: AppBar(
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Auto Dialer', style: TextStyle(fontSize: 18)),
                if (dialerProvider.activeList != null)
                  Text(
                    dialerProvider.activeList!.name,
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.normal),
                  ),
              ],
            ),
          ),
          body: dialerProvider.isLoading 
              ? const Center(child: CircularProgressIndicator())
              : Column(
            children: [
              _buildControlPanel(context, dialerProvider),
              Expanded(
                child: dialerProvider.contacts.isEmpty
                    ? const Center(
                        child: Padding(
                          padding: EdgeInsets.all(24.0),
                          child: Text(
                            'No list selected.\nGo to the "Lists" tab to select a contact list.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.grey, fontSize: 16),
                          ),
                        ),
                      )
                    : ListView.builder(
                        itemCount: dialerProvider.contacts.length,
                        itemBuilder: (context, index) {
                          final contact = dialerProvider.contacts[index];
                          final isActive = index == dialerProvider.currentIndex;
                          return ListTile(
                            leading: CircleAvatar(
                              backgroundColor: isActive && dialerProvider.isCalling ? Colors.green : null,
                              child: Text(contact.name.isNotEmpty ? contact.name[0] : '?'),
                            ),
                            title: Text(contact.name),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(contact.phoneNumber),
                                if (contact.notes != null && contact.notes!.isNotEmpty)
                                  Text(
                                    contact.notes!, 
                                    style: TextStyle(fontStyle: FontStyle.italic, color: Colors.grey[600], fontSize: 12),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                              ],
                            ),
                            trailing: _buildStatusIndicator(contact),
                            selected: isActive && dialerProvider.isCalling,
                            tileColor: (isActive && dialerProvider.isCalling)
                                ? Colors.blue.withValues(alpha: 0.1)
                                : null,
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildControlPanel(BuildContext context, DialerProvider provider) {
    // Current Contact for easy access
    final currentContact = provider.currentContact;

    return Column(
      children: [
        if (currentContact != null)
           Card(
             margin: const EdgeInsets.all(8.0),
             color: Colors.blue[50],
             child: Padding(
               padding: const EdgeInsets.all(12.0),
               child: Column(
                 crossAxisAlignment: CrossAxisAlignment.start,
                 children: [
                    Text("Current Contact:", style: Theme.of(context).textTheme.labelLarge),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(currentContact.name, style: Theme.of(context).textTheme.titleMedium),
                        Text(currentContact.phoneNumber, style: Theme.of(context).textTheme.titleMedium),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            "Notes: ${currentContact.notes ?? 'None'}",
                            style: TextStyle(fontStyle: FontStyle.italic, color: Colors.grey[800]),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.edit_note),
                          tooltip: "Edit Notes",
                          onPressed: () => _showEditNotesDialog(context, provider, currentContact),
                        ),
                        IconButton(
                          icon: const Icon(Icons.label),
                          tooltip: "Update Status",
                          onPressed: () => _showStatusDialog(context, provider, currentContact),
                        ),
                      ],
                    ),
                 ],
               ),
             ),
           ),

        Container(
          padding: const EdgeInsets.all(16.0),
          color: Colors.grey[200],
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                "Progress: ${provider.currentIndex} / ${provider.contacts.length}",
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              ElevatedButton.icon(
                onPressed: provider.contacts.isEmpty
                    ? null
                    : () {
                        if (provider.isCalling) {
                          provider.stopCalling();
                        } else {
                          provider.startCalling();
                        }
                      },
                icon: Icon(provider.isCalling ? Icons.stop : Icons.play_arrow),
                label: Text(provider.isCalling ? "Stop Calling" : "Start Calling"),
                style: ElevatedButton.styleFrom(
                  backgroundColor: provider.isCalling ? Colors.red : Colors.blue,
                  foregroundColor: Colors.white,
                ),
              )
            ],
          ),
        ),
      ],
    );
  }

  void _showEditNotesDialog(BuildContext context, DialerProvider provider, ContactModel contact) {
    TextEditingController controller = TextEditingController(text: contact.notes);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text("Notes for ${contact.name}"),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(hintText: "Enter post-call notes"),
          maxLines: 3,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Cancel")),
          TextButton(
            onPressed: () {
              provider.updateCurrentContactNotes(controller.text);
              Navigator.pop(ctx);
            },
            child: const Text("Save"),
          ),
        ],
      ),
    );
  }

  void _showStatusDialog(BuildContext context, DialerProvider provider, ContactModel contact) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Set Status"),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: CallStatus.values.map((status) {
              return ListTile(
                title: Text(status.name),
                leading: Radio<CallStatus>(
                  value: status,
                  groupValue: contact.status,
                  onChanged: (CallStatus? value) {
                    if (value != null) {
                      provider.updateCurrentContactStatus(value);
                      Navigator.pop(ctx);
                    }
                  },
                ),
                onTap: () {
                  provider.updateCurrentContactStatus(status);
                  Navigator.pop(ctx);
                },
              );
            }).toList(),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Cancel")),
        ],
      ),
    );
  }

  Widget _buildStatusIndicator(ContactModel contact) {
    IconData icon;
    Color color;

    switch (contact.status) {
      case CallStatus.pending:
        icon = Icons.access_time;
        color = Colors.grey;
        break;
      case CallStatus.dialing:
        icon = Icons.phone_forwarded;
        color = Colors.blue;
        break;
      case CallStatus.answered:
        icon = Icons.check_circle;
        color = Colors.green;
        break;
      case CallStatus.unanswered:
        icon = Icons.cancel;
        color = Colors.orange;
        break;
      case CallStatus.skipped:
        icon = Icons.skip_next;
        color = Colors.grey;
        break;
      case CallStatus.failed:
        icon = Icons.error;
        color = Colors.red;
        break;
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (contact.retryCount > 0)
          Padding(
            padding: const EdgeInsets.only(right: 8.0),
            child: Text("Retry: ${contact.retryCount}", style: const TextStyle(fontSize: 12)),
          ),
        Icon(icon, color: color),
      ],
    );
  }
}
