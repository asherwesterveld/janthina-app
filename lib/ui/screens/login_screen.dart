import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/models/media_models.dart';
import '../../core/providers/app_providers.dart';
import '../widgets/artwork_image.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key, this.onSkip});

  final VoidCallback? onSkip;

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _serverCtrl = TextEditingController();
  final _userCtrl = TextEditingController();
  final _passCtrl = TextEditingController();

  bool _loading = false;
  bool _obscure = true;
  String? _error;

  // Step 2 state once server is resolved
  String? _resolvedServerUrl;
  String? _serverName;
  List<PublicUser> _publicUsers = const [];
  bool _quickConnectEnabled = false;

  // Quick Connect polling state
  QuickConnectSession? _qcSession;
  Timer? _qcTimer;
  bool _qcPolling = false;
  int _qcErrorCount = 0;

  @override
  void dispose() {
    _qcTimer?.cancel();
    _qcPolling = false;
    _qcErrorCount = 0;
    _serverCtrl.dispose();
    _userCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _connectServer() async {
    final raw = _serverCtrl.text.replaceAll(RegExp(r'\s+'), '');
    if (raw.isEmpty) {
      setState(() => _error = 'Enter your Jellyfin server address.');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final client = ref.read(jellyfinClientProvider);
      final resolved = await client.resolveServer(raw);
      final results = await Future.wait([
        client.getPublicUsers(resolved.serverUrl),
        client.isQuickConnectEnabled(resolved.serverUrl),
      ]);

      final users = results[0] as List<PublicUser>;
      final qcEnabled = results[1] as bool;

      if (!mounted) return;
      setState(() {
        _resolvedServerUrl = resolved.serverUrl;
        _serverName = resolved.serverName;
        _publicUsers = users;
        _quickConnectEnabled = qcEnabled;
        if (users.length == 1 && _userCtrl.text.isEmpty) {
          _userCtrl.text = users.first.name;
        }
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString().replaceFirst('Exception: ', '');
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _submitPasswordLogin() async {
    final server = _resolvedServerUrl;
    final user = _userCtrl.text.trim();
    if (server == null || user.isEmpty) {
      setState(() => _error = 'Select or enter a username.');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      await ref.read(authProvider.notifier).login(
            serverUrl: server,
            username: user,
            password: _passCtrl.text,
            serverName: _serverName,
          );
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = 'Sign in failed: ${e.toString().replaceFirst('Exception: ', '')}';
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _startQuickConnect() async {
    final server = _resolvedServerUrl;
    if (server == null) return;

    _qcTimer?.cancel();
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final deviceId = ref.read(appStorageProvider).getOrCreateDeviceId();
      final client = ref.read(jellyfinClientProvider);
      final session = await client.initiateQuickConnect(
        serverUrl: server,
        deviceId: deviceId,
      );
      if (!mounted) return;
      _qcTimer?.cancel();
      _qcPolling = false;
      _qcErrorCount = 0;
      setState(() {
        _qcSession = session;
        _loading = false;
      });

      _qcTimer = Timer.periodic(const Duration(seconds: 2), (timer) async {
        if (!mounted) {
          timer.cancel();
          return;
        }
        if (_qcPolling) return;
        _qcPolling = true;
        try {
          final authed = await client.checkQuickConnect(
            serverUrl: server,
            secret: session.secret,
            deviceId: deviceId,
          );
          if (!mounted) {
            timer.cancel();
            return;
          }
          _qcErrorCount = 0;
          if (authed) {
            timer.cancel();
            await ref.read(authProvider.notifier).loginWithQuickConnect(
                  serverUrl: server,
                  secret: session.secret,
                  deviceId: deviceId,
                  serverName: _serverName,
                );
            if (!mounted) return;
          }
        } catch (_) {
          _qcErrorCount++;
          if (_qcErrorCount >= 5) {
            timer.cancel();
            if (mounted) {
              setState(() {
                _qcSession = null;
                _error = 'Quick Connect connection lost. Please try again.';
              });
            }
          }
        } finally {
          _qcPolling = false;
        }
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Could not start Quick Connect: $e';
        });
      }
    }
  }

  void _cancelQuickConnect() {
    _qcTimer?.cancel();
    _qcPolling = false;
    _qcErrorCount = 0;
    setState(() {
      _qcSession = null;
    });
  }

  void _resetServer() {
    _qcTimer?.cancel();
    _qcPolling = false;
    _qcErrorCount = 0;
    setState(() {
      _resolvedServerUrl = null;
      _serverName = null;
      _publicUsers = const [];
      _quickConnectEnabled = false;
      _qcSession = null;
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              scheme.primary.withValues(alpha: 0.22),
              scheme.surface,
              scheme.surface,
            ],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 240),
                  child: _qcSession != null
                      ? _buildQuickConnectView(scheme)
                      : _resolvedServerUrl == null
                          ? _buildServerStep(scheme)
                          : _buildCredentialsStep(scheme),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildServerStep(ColorScheme scheme) {
    return Column(
      key: const ValueKey('server_step'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: 112,
            height: 112,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [scheme.primary, scheme.secondary],
              ),
              boxShadow: [
                BoxShadow(
                  color: scheme.primary.withValues(alpha: 0.28),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: ClipOval(
              child: ColoredBox(
                color: Colors.black,
                child: Image.asset(
                  'assets/logos/janthina_snail.gif',
                  width: 106,
                  height: 106,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => Image.asset(
                    'assets/logos/janthina_icon.png',
                    width: 72,
                    height: 72,
                    fit: BoxFit.contain,
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 18),
        Text(
          'Janthina',
          textAlign: TextAlign.center,
          style: Theme.of(context)
              .textTheme
              .headlineMedium
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Text(
          'Music, audiobooks & podcasts • Offline-first • Cast & car ready',
          textAlign: TextAlign.center,
          style: Theme.of(context)
              .textTheme
              .bodyMedium
              ?.copyWith(color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: 32),
        TextField(
          controller: _serverCtrl,
          keyboardType: TextInputType.url,
          autocorrect: false,
          enableSuggestions: false,
          textInputAction: TextInputAction.go,
          inputFormatters: [
            FilteringTextInputFormatter.deny(RegExp(r'\s')),
          ],
          onSubmitted: (_) => _connectServer(),
          decoration: const InputDecoration(
            labelText: 'Server address',
            hintText: 'jellyfin.example.com or 192.168.1.10:8096',
            prefixIcon: Icon(Icons.dns_rounded),
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: 14),
          Text(_error!, style: TextStyle(color: scheme.error, fontSize: 13)),
        ],
        const SizedBox(height: 22),
        FilledButton(
          onPressed: _loading ? null : _connectServer,
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          child: _loading
              ? const SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text(
                  'Connect',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                ),
        ),
        if (widget.onSkip != null) ...[
          const SizedBox(height: 12),
          TextButton(
            onPressed: widget.onSkip,
            child: const Text('Continue with Podcasts only'),
          ),
        ],
      ],
    );
  }

  Widget _buildCredentialsStep(ColorScheme scheme) {
    return Column(
      key: const ValueKey('creds_step'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton(
              icon: const Icon(Icons.arrow_back_rounded),
              onPressed: _resetServer,
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _serverName ?? 'Jellyfin',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    _resolvedServerUrl ?? '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),

        if (_publicUsers.isNotEmpty) ...[
          Text(
            'Select a user',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 92,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _publicUsers.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (context, i) {
                final user = _publicUsers[i];
                final selected = _userCtrl.text.trim() == user.name;
                return InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => setState(() => _userCtrl.text = user.name),
                  child: Container(
                    width: 78,
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: selected
                          ? scheme.primaryContainer.withValues(alpha: 0.45)
                          : scheme.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: selected
                            ? scheme.primary
                            : Colors.white.withValues(alpha: 0.06),
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        ArtworkImage(
                          url: user.avatarUrl,
                          size: 46,
                          circular: true,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          user.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 18),
        ],

        TextField(
          controller: _userCtrl,
          autocorrect: false,
          enableSuggestions: false,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(
            labelText: 'Username',
            prefixIcon: Icon(Icons.person_outline_rounded),
          ),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _passCtrl,
          obscureText: _obscure,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _submitPasswordLogin(),
          decoration: InputDecoration(
            labelText: 'Password',
            prefixIcon: const Icon(Icons.lock_outline_rounded),
            suffixIcon: IconButton(
              icon: Icon(
                _obscure
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
              ),
              onPressed: () => setState(() => _obscure = !_obscure),
            ),
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: 14),
          Text(_error!, style: TextStyle(color: scheme.error, fontSize: 13)),
        ],
        const SizedBox(height: 22),
        FilledButton(
          onPressed: _loading ? null : _submitPasswordLogin,
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          child: _loading
              ? const SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text(
                  'Sign In',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                ),
        ),
        if (_quickConnectEnabled) ...[
          const SizedBox(height: 12),
          FilledButton.tonalIcon(
            onPressed: _loading ? null : _startQuickConnect,
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 15),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            icon: const Icon(Icons.bolt_rounded),
            label: const Text(
              'Sign in with Quick Connect',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildQuickConnectView(ColorScheme scheme) {
    final code = _qcSession!.code;
    return Column(
      key: const ValueKey('qc_step'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Icon(Icons.bolt_rounded, size: 48, color: scheme.primary),
        const SizedBox(height: 14),
        const Text(
          'Quick Connect',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Text(
          'Open Jellyfin on another device, go to Profile → Quick Connect, and enter this code:',
          textAlign: TextAlign.center,
          style: TextStyle(color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: 24),
        InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () {
            Clipboard.setData(ClipboardData(text: code));
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Quick Connect code copied')),
            );
          },
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 16),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: scheme.primary.withValues(alpha: 0.5)),
            ),
            child: Column(
              children: [
                Text(
                  code,
                  style: TextStyle(
                    fontSize: 38,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 8,
                    color: scheme.primary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Tap to copy • Waiting for approval...',
                  style: TextStyle(
                    fontSize: 12,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 24),
        TextButton(
          onPressed: _cancelQuickConnect,
          child: const Text('Use password instead'),
        ),
      ],
    );
  }
}
