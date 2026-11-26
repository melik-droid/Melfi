import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/database/database_provider.dart';
import '../../core/sync/supabase_sync_service.dart';
import '../../core/utils/money.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final _urlCtrl = TextEditingController();
  final _anonCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  bool _busy = false;
  String? _statusMsg;

  @override
  void initState() {
    super.initState();
    _loadSyncConfig();
  }

  Future<void> _loadSyncConfig() async {
    final cfg = await ref.read(syncServiceProvider).loadConfig();
    if (!mounted) return;
    setState(() {
      _urlCtrl.text = cfg.supabaseUrl;
      _anonCtrl.text = cfg.supabaseAnonKey;
    });
  }

  @override
  void dispose() {
    _urlCtrl.dispose();
    _anonCtrl.dispose();
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveSupabaseConfig() async {
    final svc = ref.read(syncServiceProvider);
    await svc.saveConfig(url: _urlCtrl.text, anonKey: _anonCtrl.text);
    final ok = await svc.ensureInitialized();
    setState(() {
      _statusMsg = ok
          ? 'Supabase bağlantısı hazır. Giriş yapabilirsin.'
          : 'URL ve Anon Key kaydedildi (bağlantı bilgilerini kontrol et).';
    });
  }

  Future<void> _signIn({required bool isSignUp}) async {
    setState(() => _busy = true);
    try {
      final svc = ref.read(syncServiceProvider);
      if (isSignUp) {
        await svc.signUpWithPassword(
          email: _emailCtrl.text,
          password: _passCtrl.text,
        );
        setState(() => _statusMsg = 'Kayıt oluşturuldu, giriş yapıldı.');
      } else {
        await svc.signInWithPassword(
          email: _emailCtrl.text,
          password: _passCtrl.text,
        );
        setState(() => _statusMsg = 'Giriş başarılı.');
      }
    } catch (e) {
      setState(() => _statusMsg = 'Hata: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _runSync() async {
    setState(() => _busy = true);
    try {
      final res = await ref.read(syncServiceProvider).pushPendingOutbox();
      setState(() => _statusMsg = res.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final accounts = ref.watch(accountsStreamProvider).value ?? const [];
    final pendingSync = ref.watch(pendingSyncCountProvider).value ?? 0;
    final themeMode = ref.watch(themeModeProvider);
    final syncSvc = ref.watch(syncServiceProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Ayarlar, Hesaplar & Sync',
            style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // TEMA
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Görünüm Teması',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 10),
                  SegmentedButton<ThemeMode>(
                    segments: const [
                      ButtonSegment(value: ThemeMode.system, label: Text('Sistem')),
                      ButtonSegment(value: ThemeMode.light, label: Text('Açık')),
                      ButtonSegment(value: ThemeMode.dark, label: Text('Koyu')),
                    ],
                    selected: {themeMode},
                    onSelectionChanged: (s) =>
                        ref.read(themeModeProvider.notifier).setMode(s.first),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // HESAPLARIM
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Banka & Nakit Hesaplarım',
                          style: TextStyle(fontWeight: FontWeight.w700)),
                      TextButton.icon(
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text('Hesap Ekle'),
                        onPressed: () => _showAddAccountDialog(context),
                      ),
                    ],
                  ),
                  for (final a in accounts)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(a.name),
                      subtitle: Text('${a.bankName ?? ''} · ${a.type}'),
                      trailing: Text(
                        MoneyUtils.formatKurus(a.balanceKurus),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // SUPABASE BULUT SENKRONİZASYONU
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Mobil ↔ Web Bulut Sync (Supabase)',
                          style: TextStyle(fontWeight: FontWeight.w700)),
                      Chip(
                        label: Text('$pendingSync bekliyor'),
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Verilerin önce cihazındaki SQLite veritabanına yazılır (çevrimdışı tam çalışır). Supabase projeni bağlayarak telefonundaki uygulama ile bilgisayardaki web sürümünü eşitleyebilirsin.',
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _urlCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Supabase Project URL',
                      hintText: 'https://xxxxx.supabase.co',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _anonCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Supabase Anon Key',
                    ),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton(
                    onPressed: _saveSupabaseConfig,
                    child: const Text('Bağlantı Bilgilerini Kaydet'),
                  ),
                  const Divider(height: 24),
                  if (syncSvc.isSignedIn) ...[
                    Text('Oturum açık: ${syncSvc.currentUserEmail ?? ''}'),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        FilledButton.icon(
                          onPressed: _busy ? null : _runSync,
                          icon: const Icon(Icons.sync),
                          label: const Text('Şimdi Senkronize Et'),
                        ),
                        const SizedBox(width: 8),
                        TextButton(
                          onPressed: () async {
                            await syncSvc.signOut();
                            setState(() => _statusMsg = 'Çıkış yapıldı.');
                          },
                          child: const Text('Çıkış'),
                        ),
                      ],
                    ),
                  ] else ...[
                    TextField(
                      controller: _emailCtrl,
                      decoration: const InputDecoration(labelText: 'E-posta'),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _passCtrl,
                      obscureText: true,
                      decoration: const InputDecoration(labelText: 'Şifre'),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      children: [
                        FilledButton(
                          onPressed: _busy ? null : () => _signIn(isSignUp: false),
                          child: const Text('Giriş Yap'),
                        ),
                        OutlinedButton(
                          onPressed: _busy ? null : () => _signIn(isSignUp: true),
                          child: const Text('Hesap Oluştur'),
                        ),
                      ],
                    ),
                  ],
                  if (_statusMsg != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      _statusMsg!,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showAddAccountDialog(BuildContext context) async {
    final nameCtrl = TextEditingController();
    final bankCtrl = TextEditingController(text: 'İş Bankası');
    final balCtrl = TextEditingController(text: '0');
    var type = 'checking';

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('Yeni Hesap Ekle'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: type,
                decoration: const InputDecoration(labelText: 'Hesap Türü'),
                items: const [
                  DropdownMenuItem(value: 'checking', child: Text('Vadesiz Banka')),
                  DropdownMenuItem(value: 'cash', child: Text('Nakit')),
                  DropdownMenuItem(value: 'savings', child: Text('Birikim Hesabı')),
                ],
                onChanged: (v) => setLocal(() => type = v ?? 'checking'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Hesap Adı'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: bankCtrl,
                decoration: const InputDecoration(labelText: 'Banka'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: balCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Açılış Bakiyesi (TL)',
                  prefixText: '₺ ',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('İptal'),
            ),
            FilledButton(
              onPressed: () async {
                final kurus = MoneyUtils.parseToKurus(balCtrl.text) ?? 0;
                if (nameCtrl.text.trim().isNotEmpty) {
                  await ref.read(databaseProvider).createAccount(
                        name: nameCtrl.text.trim(),
                        type: type,
                        bankName: bankCtrl.text.trim(),
                        balanceKurus: kurus,
                      );
                }
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('Ekle'),
            ),
          ],
        ),
      ),
    );
  }
}
