import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:invoicely/features/sync/controller/sync_controller.dart';
import 'package:invoicely/features/sync/provider/sync_provider.dart';

enum SyncRole { host, client }

class SyncScreen extends ConsumerStatefulWidget {
  const SyncScreen({super.key});
  @override
  ConsumerState<ConsumerStatefulWidget> createState() => _SyncScreenState();
}

class _SyncScreenState extends ConsumerState<SyncScreen> {
  final TextEditingController _hostController = TextEditingController();
  SyncRole _selectedRole = SyncRole.host;

  @override
  void dispose() {
    _hostController.dispose();
    super.dispose();
  }

  String _formatLastSynced(DateTime? dateTime) {
    if (dateTime == null) return 'Never';
    final local = dateTime.toLocal();
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    return '${local.year}-${twoDigits(local.month)}-${twoDigits(local.day)} '
        '${twoDigits(local.hour)}:${twoDigits(local.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(SyncControllerProvider);
    final controller = ref.read(SyncControllerProvider.notifier);
    return Scaffold(
      appBar: AppBar(title: Text("Local Sync")),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SegmentedButton<SyncRole>(
              segments: [
                ButtonSegment<SyncRole>(
                  value: SyncRole.host,
                  label: Text('Host'),
                  icon: Icon(Icons.dns_outlined),
                ),
                ButtonSegment<SyncRole>(
                  value: SyncRole.client,
                  label: Text('Client'),
                  icon: Icon(Icons.sync_outlined),
                ),
              ],
              selected: {_selectedRole},
              onSelectionChanged: (newSelection) {
                setState(() {
                  _selectedRole = newSelection.first;
                });
              },
            ),

            const SizedBox(height: 20),
            if (_selectedRole == SyncRole.host)
              _HostView(
                state: state,
                onToggleServer: () => controller.toggleServer(),
              )
            else
              _ClientView(
                state: state,
                hostController: _hostController,
                onPingHost: () => controller.checkHost(_hostController.text),
                onSyncNow: () => controller.syncNow(_hostController.text),
              ),
            const SizedBox(height: 24),
            _StatusBar(
              lastSyncedText: _formatLastSynced(state.lastSyncedAt),
              errorMessage: state.errorMessage,
              statusMessage: state.statusMessage,
            ),
          ],
        ),
      ),
    );
  }
}

class _HostView extends StatelessWidget {
  const _HostView({required this.state, required this.onToggleServer});

  final SyncListState state;
  final VoidCallback onToggleServer;

  @override
  Widget build(BuildContext context) {
    final isRunning = state.isServerRunning;
    final port = state.serverPort;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  isRunning ? Icons.check_circle : Icons.pause_circle_outline,
                  color: isRunning ? Colors.green : Colors.grey,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    isRunning
                        ? 'Server running on port ${port ?? 8080}'
                        : 'Server stopped',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: state.isSyncing ? null : onToggleServer,
              icon: Icon(isRunning ? Icons.stop : Icons.play_arrow),
              label: Text(isRunning ? 'Stop Server' : 'Start Server'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ClientView extends StatelessWidget {
  const _ClientView({
    required this.state,
    required this.hostController,
    required this.onPingHost,
    required this.onSyncNow,
  });

  final SyncListState state;
  final TextEditingController hostController;
  final VoidCallback onPingHost;
  final VoidCallback onSyncNow;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: hostController,
              decoration: const InputDecoration(
                labelText: 'Host Address',
                hintText: '192.168.1.10:8080',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.lan_outlined),
              ),
              keyboardType: TextInputType.url,
              textInputAction: TextInputAction.done,
            ),
            const SizedBox(height: 16),
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: hostController,
              builder: (context, value, _) {
                final hasHost = value.text.trim().isNotEmpty;

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed:
                                (!hasHost ||
                                    state.isCheckingHost ||
                                    state.isSyncing)
                                ? null
                                : onPingHost,
                            icon: state.isCheckingHost
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.network_ping),
                            label: const Text('Ping Host'),
                          ),
                        ),
                        if (state.isHostReachable != null) ...[
                          const SizedBox(width: 12),
                          Icon(
                            state.isHostReachable!
                                ? Icons.check_circle
                                : Icons.cancel,
                            color: state.isHostReachable!
                                ? Colors.green
                                : Theme.of(context).colorScheme.error,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton.icon(
                      onPressed: (!hasHost || state.isSyncing)
                          ? null
                          : onSyncNow,
                      icon: state.isSyncing
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.sync),
                      label: Text(state.isSyncing ? 'Syncing...' : 'Sync Now'),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusBar extends StatelessWidget {
  const _StatusBar({
    required this.lastSyncedText,
    required this.errorMessage,
    required this.statusMessage,
  });

  final String lastSyncedText;
  final String? errorMessage;
  final String? statusMessage;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Last synced: $lastSyncedText',
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(color: colorScheme.onSurfaceVariant),
          textAlign: TextAlign.center,
        ),
        if (errorMessage != null) ...[
          const SizedBox(height: 8),
          Text(
            errorMessage!,
            style: TextStyle(color: colorScheme.error),
            textAlign: TextAlign.center,
          ),
        ] else if (statusMessage != null) ...[
          const SizedBox(height: 8),
          Text(
            statusMessage!,
            style: const TextStyle(color: Colors.green),
            textAlign: TextAlign.center,
          ),
        ],
      ],
    );
  }
}
