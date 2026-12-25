import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/app_strings.dart';
import '../services/platform_service.dart';
import '../services/socket_service.dart';
import '../services/sound_service.dart';
import '../services/update_service.dart';
import '../services/voice_service.dart';
import '../theme/app_theme.dart';

class SettingsScreen extends StatefulWidget {
  final AppStrings strings;
  final VoidCallback onToggleLang;

  const SettingsScreen({
    super.key,
    required this.strings,
    required this.onToggleLang,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  @override
  void initState() {
    super.initState();
    context.read<UpdateService>().loadCurrentVersion();
  }

  Future<void> _editServer(BuildContext context, SocketService socket) async {
    final s = widget.strings;
    final ctrl = TextEditingController(text: socket.serverUrl);
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.cardSurface,
        title: Text(s.serverUrl),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: ctrl, keyboardType: TextInputType.url),
            const SizedBox(height: 8),
            Text(s.serverTip, style: const TextStyle(fontSize: 12, color: AppTheme.textMuted)),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(s.cancel)),
          ElevatedButton(
            onPressed: () async {
              await socket.setServerUrl(ctrl.text);
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: Text(s.save),
          ),
        ],
      ),
    );
  }

  Future<void> _checkUpdates(BuildContext context) async {
    final s = widget.strings;
    final socket = context.read<SocketService>();
    final updater = context.read<UpdateService>();
    final update = await updater.checkForUpdate(socket.serverUrl);
    if (!context.mounted) return;

    if (update == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            s.isBn
                ? 'আপনি সর্বশেষ ভার্সনে আছেন (v${updater.currentVersionName})'
                : 'You are on the latest version (v${updater.currentVersionName})',
          ),
        ),
      );
      return;
    }

    showDialog(
      context: context,
      barrierDismissible: !update.forceUpdate,
      builder: (ctx) => Consumer<UpdateService>(
        builder: (_, up, __) => AlertDialog(
          backgroundColor: AppTheme.cardSurface,
          title: Text(
            s.isBn ? 'নতুন আপডেট! v${update.versionName}' : 'Update Available! v${update.versionName}',
            style: const TextStyle(color: AppTheme.goldSoft),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(s.isBn ? update.releaseNotesBn : update.releaseNotesEn),
              if (up.downloading) ...[
                const SizedBox(height: 14),
                LinearProgressIndicator(value: up.downloadProgress, color: AppTheme.gold),
                const SizedBox(height: 6),
                Text('${(up.downloadProgress * 100).round()}%'),
              ],
              if (up.error != null) ...[
                const SizedBox(height: 8),
                Text(up.error!, style: const TextStyle(color: AppTheme.danger, fontSize: 12)),
              ],
            ],
          ),
          actions: [
            if (!update.forceUpdate && !up.downloading)
              TextButton(onPressed: () => Navigator.pop(ctx), child: Text(s.cancel)),
            ElevatedButton(
              onPressed: up.downloading ? null : () => up.downloadAndInstall(update),
              child: Text(s.isBn ? 'আপডেট করুন' : 'Update Now'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    final socket = context.watch<SocketService>();
    final sound = context.watch<SoundService>();
    final voice = context.watch<VoiceService>();
    final updater = context.watch<UpdateService>();

    return Scaffold(
      appBar: AppBar(
        title: Text(s.isBn ? 'সেটিংস' : 'Settings'),
        backgroundColor: AppTheme.feltDark,
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment.topCenter,
            radius: 1.35,
            colors: [AppTheme.feltLight, AppTheme.feltGreen, AppTheme.feltDark],
          ),
        ),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Column(
                children: [
                  SwitchListTile(
                    secondary: Icon(
                      sound.enabled ? Icons.volume_up_rounded : Icons.volume_off_rounded,
                      color: AppTheme.goldSoft,
                    ),
                    title: Text(s.isBn ? 'গেম সাউন্ড এফেক্ট' : 'Game Sound Effects'),
                    subtitle: Text(
                      s.isBn ? 'কার্ড, চ্যাট ও জয়ের শব্দ' : 'Card, chat & win sounds',
                      style: const TextStyle(fontSize: 11, color: AppTheme.textMuted),
                    ),
                    value: sound.enabled,
                    activeThumbColor: AppTheme.gold,
                    onChanged: (_) => sound.toggle(),
                  ),
                  const Divider(height: 1, color: Colors.white12),
                  ListTile(
                    leading: const Icon(Icons.language_rounded, color: AppTheme.goldSoft),
                    title: Text(s.language),
                    trailing: Text(s.isBn ? 'বাংলা' : 'English', style: const TextStyle(color: AppTheme.goldSoft)),
                    onTap: widget.onToggleLang,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Technical & Diagnostics card
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: Icon(
                      Icons.dns_rounded,
                      color: socket.connected ? const Color(0xFF4ADE80) : AppTheme.danger,
                    ),
                    title: Text(s.serverUrl),
                    subtitle: Text(socket.serverUrl, style: const TextStyle(fontSize: 11, color: AppTheme.textMuted)),
                    trailing: const Icon(Icons.edit_rounded, size: 18),
                    onTap: () => _editServer(context, socket),
                  ),
                  const Divider(height: 1, color: Colors.white12),
                  ListTile(
                    leading: Icon(
                      Icons.mic_rounded,
                      color: socket.turnEnabled ? const Color(0xFF4ADE80) : AppTheme.gold,
                    ),
                    title: Text(s.isBn ? 'ভয়েস কল স্ট্যাটাস' : 'Voice Diagnostics'),
                    subtitle: Text(
                      s.isBn
                          ? 'স্ট্যাটাস: ${voice.callStatus} • TURN: ${socket.turnEnabled ? "চালু ✓" : "বন্ধ (শুধু Wi-Fi ভালো)"}'
                          : 'Status: ${voice.callStatus} • TURN: ${socket.turnEnabled ? "Enabled ✓" : "Off (STUN only)"}',
                      style: const TextStyle(fontSize: 11, color: AppTheme.textMuted),
                    ),
                  ),
                  const Divider(height: 1, color: Colors.white12),
                  ListTile(
                    leading: const Icon(Icons.battery_saver_rounded, color: AppTheme.goldSoft),
                    title: Text(s.isBn ? 'ব্যাকগ্রাউন্ডে চালু রাখুন' : 'Allow Background Running'),
                    subtitle: Text(
                      s.isBn ? 'অন্য অ্যাপে গেলেও কল ও গেম চলবে' : 'Disable battery restrictions for calls',
                      style: const TextStyle(fontSize: 11, color: AppTheme.textMuted),
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: PlatformService.openBatterySettings,
                  ),
                  const Divider(height: 1, color: Colors.white12),
                  ListTile(
                    leading: const Icon(Icons.system_update_rounded, color: AppTheme.goldSoft),
                    title: Text(s.isBn ? 'আপডেট চেক করুন' : 'Check for Updates'),
                    subtitle: Text(
                      'v${updater.currentVersionName} (build ${updater.currentVersionCode})',
                      style: const TextStyle(fontSize: 11, color: AppTheme.textMuted),
                    ),
                    trailing: updater.checking
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2, color: AppTheme.gold),
                          )
                        : const Icon(Icons.refresh_rounded),
                    onTap: updater.checking ? null : () => _checkUpdates(context),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            if (socket.isLoggedIn)
              Card(
                child: ListTile(
                  leading: const Icon(Icons.logout_rounded, color: AppTheme.danger),
                  title: Text(s.logout, style: const TextStyle(color: AppTheme.danger)),
                  onTap: () {
                    context.read<VoiceService>().leaveCall();
                    socket.logout();
                    Navigator.pop(context);
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}
