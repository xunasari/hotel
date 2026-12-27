import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../localization/app_localizations.dart';
import '../providers/hotel_provider.dart';
import '../services/backend_sync_service.dart';

class ServerSettingsDialog extends StatefulWidget {
  const ServerSettingsDialog({super.key});

  static Future<void> show(BuildContext context) {
    return showDialog(
      context: context,
      builder: (_) => const ServerSettingsDialog(),
    );
  }

  @override
  State<ServerSettingsDialog> createState() => _ServerSettingsDialogState();
}

class _ServerSettingsDialogState extends State<ServerSettingsDialog> {
  late TextEditingController _urlController;
  bool _isTesting = false;
  String? _statusMessage;
  bool? _lastSuccess;

  @override
  void initState() {
    super.initState();
    final sync = context.read<HotelProvider>().syncService;
    _urlController = TextEditingController(text: sync.serverUrl);
  }

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  Future<void> _saveAndReconnect() async {
    setState(() {
      _isTesting = true;
      _statusMessage = null;
    });

    final hotel = context.read<HotelProvider>();
    final loc = AppLocalizations.of(context);
    final sync = hotel.syncService;

    if (!sync.isOnline) {
      sync.setNetworkOnline(true);
    }

    final ok = await sync.updateServerUrl(_urlController.text);
    if (ok) {
      await hotel.connectAndBootstrapLan();
    }

    if (!mounted) return;
    setState(() {
      _isTesting = false;
      _lastSuccess = ok;
      _statusMessage = ok
          ? loc.translate('connectionSucceeded')
          : loc.translate('connectionFailedOffline');
    });
  }

  Future<void> _manualSyncNow() async {
    setState(() {
      _isTesting = true;
      _statusMessage = null;
    });

    final hotel = context.read<HotelProvider>();
    final loc = AppLocalizations.of(context);
    final ok = await hotel.refreshFromLanServer();

    if (!mounted) return;
    setState(() {
      _isTesting = false;
      _lastSuccess = ok;
      _statusMessage = ok
          ? loc.translate('syncSuccess')
          : loc.translate('connectionFailedOffline');
    });
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final hotel = context.watch<HotelProvider>();
    final sync = hotel.syncService;

    return ListenableBuilder(
      listenable: sync,
      builder: (context, _) {
        final isConnected = sync.isOnline && sync.isConnected;
        final statusColor = isConnected
            ? Colors.green
            : (sync.isOnline ? Colors.orange : Colors.blueGrey);

        return Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Header
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: statusColor.withValues(alpha: 0.15),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          isConnected ? Icons.lan_rounded : Icons.cloud_off_rounded,
                          color: statusColor,
                          size: 26,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              loc.translate('serverSettings'),
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              loc.translate('serverSettingsSubtitle'),
                              style: TextStyle(
                                fontSize: 12,
                                color: isDark ? Colors.white60 : Colors.black54,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Live Status Card
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: isDark ? 0.16 : 0.08),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: statusColor.withValues(alpha: 0.35)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 10,
                                  height: 10,
                                  decoration: BoxDecoration(
                                    color: statusColor,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  isConnected
                                      ? loc.translate('lanOnline')
                                      : loc.translate('lanOffline'),
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: statusColor,
                                    fontSize: 14,
                                  ),
                                ),
                              ],
                            ),
                            Switch(
                              value: sync.isOnline,
                              activeTrackColor: Colors.green,
                              onChanged: (val) => sync.setNetworkOnline(val),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 12,
                          runSpacing: 6,
                          children: [
                            _statusPill(
                              icon: sync.isWebSocketConnected
                                  ? Icons.bolt_rounded
                                  : Icons.link_off_rounded,
                              label: sync.isWebSocketConnected
                                  ? loc.translate('webSocketLive')
                                  : loc.translate('webSocketDisconnected'),
                              color: sync.isWebSocketConnected ? Colors.teal : Colors.grey,
                            ),
                            _statusPill(
                              icon: Icons.queue_rounded,
                              label:
                                  '${loc.translate('pendingSyncItems')}: ${sync.pendingQueueCount}',
                              color: sync.pendingQueueCount > 0 ? Colors.orange : Colors.blueGrey,
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '${loc.translate('terminalIdLabel')}: ${sync.terminalId}',
                          style: TextStyle(
                            fontSize: 11,
                            color: isDark ? Colors.white60 : Colors.black54,
                          ),
                        ),
                        if (sync.lastSyncTime != null)
                          Text(
                            '${loc.translate('lastSync')}: ${DateFormat.yMd().add_jm().format(sync.lastSyncTime!)}',
                            style: TextStyle(
                              fontSize: 11,
                              color: isDark ? Colors.white60 : Colors.black54,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Server URL Input
                  TextField(
                    controller: _urlController,
                    decoration: InputDecoration(
                      labelText: loc.translate('serverUrlLabel'),
                      hintText: loc.translate('serverUrlHint'),
                      prefixIcon: const Icon(Icons.dns_rounded),
                      border: const OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      if (BackendSyncService.hasEnvApiBaseUrl)
                        ActionChip(
                          label: const Text('Cloud Demo (Build)', style: TextStyle(fontSize: 11)),
                          onPressed: () {
                            _urlController.text = BackendSyncService.defaultServerUrl;
                          },
                        ),
                      ActionChip(
                        label: const Text('localhost:3000', style: TextStyle(fontSize: 11)),
                        onPressed: () {
                          _urlController.text = 'http://localhost:3000';
                        },
                      ),
                      ActionChip(
                        label: const Text('192.168.1.100:3000', style: TextStyle(fontSize: 11)),
                        onPressed: () {
                          _urlController.text = 'http://192.168.1.100:3000';
                        },
                      ),
                    ],
                  ),

                  if (_statusMessage != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: (_lastSuccess == true ? Colors.green : Colors.orange)
                            .withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            _lastSuccess == true
                                ? Icons.check_circle_rounded
                                : Icons.info_outline_rounded,
                            color: _lastSuccess == true ? Colors.green : Colors.orange.shade800,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _statusMessage!,
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 18),
                  Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 10,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        icon: _isTesting
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.sync_rounded, size: 16),
                        label: Text(loc.translate('pullLatestSnapshot')),
                        onPressed: _isTesting ? null : _manualSyncNow,
                      ),
                      FilledButton.icon(
                        icon: const Icon(Icons.save_rounded, size: 16),
                        label: Text(loc.translate('saveAndReconnect')),
                        onPressed: _isTesting ? null : _saveAndReconnect,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _statusPill({
    required IconData icon,
    required String label,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: color),
          ),
        ],
      ),
    );
  }
}
