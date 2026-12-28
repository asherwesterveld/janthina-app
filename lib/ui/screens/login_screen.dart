import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/jellyfin_discovery.dart';
import '../../core/logging/app_logger.dart';
import '../../core/models/media_models.dart';
import '../../core/providers/app_providers.dart';
import '../../l10n/l10n.dart';
import '../theme/app_theme.dart';
import '../widgets/artwork_image.dart';
import '../widgets/liquid_glass.dart';
import 'logs_screen.dart';

typedef ServerDiscoveryCallback =
    Future<List<DiscoveredJellyfinServer>> Function();

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({
    super.key,
    this.onSkip,
    this.autoDiscover = true,
    this.discoverServers,
  });

  final VoidCallback? onSkip;
  final bool autoDiscover;
  final ServerDiscoveryCallback? discoverServers;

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

  // LAN auto-discovery state
  bool _discovering = false;
  List<DiscoveredJellyfinServer> _discoveredServers = const [];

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
  void initState() {
    super.initState();
    if (widget.autoDiscover) {
      unawaited(_runDiscovery());
    }
  }

  Future<void> _runDiscovery() async {
    if (_discovering) return;
    setState(() => _discovering = true);
    try {
      final discover = widget.discoverServers ?? discoverJellyfinServers;
      final servers = await discover();
      if (!mounted) return;
      setState(() => _discoveredServers = servers);
    } finally {
      if (mounted) setState(() => _discovering = false);
    }
  }

  void _selectDiscoveredServer(DiscoveredJellyfinServer server) {
    _serverCtrl.text = server.address;
    unawaited(_connectServer());
  }

  void _openLogs() {
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const LogsScreen()),
      ),
    );
  }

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
    final l10n = l10nOf(context);
    final raw = _serverCtrl.text.replaceAll(RegExp(r'\s+'), '');
    if (raw.isEmpty) {
      setState(() => _error = l10n.loginEnterServerError);
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final client = ref.read(jellyfinClientProvider);
      final resolved = await client.resolveServer(raw);
      final usersFuture = client.getPublicUsers(resolved.serverUrl);
      final qcFuture = client.isQuickConnectEnabled(resolved.serverUrl);
      final users = await usersFuture;
      final qcEnabled = await qcFuture;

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
    final l10n = l10nOf(context);
    final server = _resolvedServerUrl;
    final user = _userCtrl.text.trim();
    if (server == null || user.isEmpty) {
      setState(() => _error = l10n.loginEnterUsernameError);
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      await ref
          .read(authProvider.notifier)
          .login(
            serverUrl: server,
            username: user,
            password: _passCtrl.text,
            serverName: _serverName,
          );
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = l10nOf(context)
              .loginSignInFailed(e.toString().replaceFirst('Exception: ', ''));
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
        if (!mounted ||
            _qcSession == null ||
            _qcSession!.secret != session.secret) {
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
          if (!mounted ||
              _qcSession == null ||
              _qcSession!.secret != session.secret) {
            timer.cancel();
            return;
          }
          _qcErrorCount = 0;
          if (authed) {
            timer.cancel();
            await ref
                .read(authProvider.notifier)
                .loginWithQuickConnect(
                  serverUrl: server,
                  secret: session.secret,
                  deviceId: deviceId,
                  serverName: _serverName,
                );
            if (!mounted) return;
          }
        } catch (e) {
          if (!mounted ||
              _qcSession == null ||
              _qcSession!.secret != session.secret) {
            timer.cancel();
            return;
          }
          AppLogger.instance.log('Quick Connect poll failed: $e', level: 'D');
          _qcErrorCount++;
          if (_qcErrorCount >= 5) {
            timer.cancel();
            setState(() {
              _qcSession = null;
              _error = l10nOf(context).loginQuickConnectLost;
            });
          }
        } finally {
          _qcPolling = false;
        }
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = l10nOf(context).loginQuickConnectStartFailed('$e');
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
    final l10n = l10nOf(context);
    final liquidGlass = watchLiquidGlassUi(ref);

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
          child: Stack(
            children: [
              Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 240),
                      child: _qcSession != null
                          ? _buildQuickConnectView(scheme, liquidGlass)
                          : _resolvedServerUrl == null
                          ? _buildServerStep(scheme, liquidGlass)
                          : _buildCredentialsStep(scheme, liquidGlass),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 4,
                right: 4,
                child: LiquidGlassIconButton(
                  enabled: liquidGlass,
                  tooltip: l10n.accountAppLogs,
                  icon: Icons.receipt_long_outlined,
                  iconColor: scheme.onSurfaceVariant.withValues(alpha: 0.65),
                  onPressed: _openLogs,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildServerStep(ColorScheme scheme, bool liquidGlass) {
    final l10n = l10nOf(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final logoAsset = isDark
        ? 'assets/logos/janthina_full_logo_light.png'
        : 'assets/logos/janthina_full_logo_dark.png';
    return Column(
      key: const ValueKey('server_step'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Image.asset(
            logoAsset,
            height: 54,
            fit: BoxFit.contain,
            semanticLabel: l10n.appTitle,
            errorBuilder: (_, _, _) => Text(
              l10n.appTitle,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          l10n.appTagline,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: 32),
        TextField(
          controller: _serverCtrl,
          keyboardType: TextInputType.url,
          autocorrect: false,
          enableSuggestions: false,
          textInputAction: TextInputAction.go,
          inputFormatters: [FilteringTextInputFormatter.deny(RegExp(r'\s'))],
          onSubmitted: (_) => unawaited(_connectServer()),
          decoration: InputDecoration(
            labelText: l10n.loginServerAddressLabel,
            hintText: l10n.loginServerAddressHint,
            prefixIcon: const Icon(Icons.dns_rounded),
          ),
        ),
        if (_discovering || _discoveredServers.isNotEmpty) ...[
          const SizedBox(height: 12),
          Row(
            children: [
              if (_discovering) ...[
                SizedBox(
                  width: 12,
                  height: 12,
                  child: CircularProgressIndicator(
                    strokeWidth: 1.8,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.loginDiscoveringServers,
                    style: TextStyle(
                      fontSize: 12,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ] else ...[
                Expanded(
                  child: Text(
                    l10n.loginDiscoveredServers,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: l10n.loginRescanServers,
                  iconSize: 18,
                  visualDensity: VisualDensity.compact,
                  icon: Icon(
                    Icons.refresh_rounded,
                    color: scheme.onSurfaceVariant,
                  ),
                  onPressed: _runDiscovery,
                ),
              ],
            ],
          ),
          if (_discoveredServers.isNotEmpty) ...[
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _discoveredServers
                  .map(
                    (server) => liquidGlass
                        ? IgnorePointer(
                            ignoring: _loading,
                            child: Opacity(
                              opacity: _loading ? 0.5 : 1.0,
                              child: LiquidGlassPill(
                                label: server.name,
                                icon: Icons.dns_outlined,
                                selected: false,
                                onTap: () => _selectDiscoveredServer(server),
                              ),
                            ),
                          )
                        : ActionChip(
                            avatar: const Icon(Icons.dns_outlined, size: 16),
                            label: Text(
                              server.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            onPressed: _loading
                                ? null
                                : () => _selectDiscoveredServer(server),
                          ),
                  )
                  .toList(),
            ),
          ],
        ],
        if (_error != null) ...[
          const SizedBox(height: 14),
          Text(_error!, style: TextStyle(color: scheme.error, fontSize: 13)),
        ],
        const SizedBox(height: 22),
        LiquidGlassButton(
          enabled: liquidGlass,
          expand: true,
          radius: 14,
          padding: const EdgeInsets.symmetric(vertical: 16),
          onPressed: _loading ? null : _connectServer,
          label: _loading
              ? const SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(
                  l10n.loginConnect,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
        ),
        if (widget.onSkip != null) ...[
          const SizedBox(height: 12),
          TextButton(
            onPressed: widget.onSkip,
            child: Text(l10n.loginContinuePodcastsOnly),
          ),
        ],
      ],
    );
  }

  Widget _buildCredentialsStep(ColorScheme scheme, bool liquidGlass) {
    final l10n = l10nOf(context);
    final textScale = MediaQuery.textScalerOf(context)
        .scale(1.0)
        .clamp(1.0, 2.5);
    return Column(
      key: const ValueKey('creds_step'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            LiquidGlassBackButton(
              enabled: liquidGlass,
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
            l10n.loginSelectUser,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 68 + 24 * textScale,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _publicUsers.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (context, i) {
                final user = _publicUsers[i];
                final selected = _userCtrl.text.trim() == user.name;
                return Semantics(
                  button: true,
                  selected: selected,
                  label: l10n.loginSelectUserSemantics(user.name),
                  child: liquidGlass
                      ? SizedBox(
                          width: 78,
                          child: LiquidGlassCard(
                            enabled: true,
                            enableBlur: false,
                            radius: 14,
                            tintColor: selected ? scheme.primary : null,
                            tintOpacity: selected ? 0.28 : null,
                            padding: const EdgeInsets.all(6),
                            onTap: () =>
                                setState(() => _userCtrl.text = user.name),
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
                        )
                      : InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () =>
                              setState(() => _userCtrl.text = user.name),
                          child: Container(
                            width: 78,
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: selected
                                  ? scheme.primaryContainer.withValues(
                                      alpha: 0.45,
                                    )
                                  : scheme.surfaceContainerLow,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: selected
                                    ? scheme.primary
                                    : AppTheme.glassTintLight.withValues(
                                        alpha: 0.06,
                                      ),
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
          decoration: InputDecoration(
            labelText: l10n.loginUsernameLabel,
            prefixIcon: const Icon(Icons.person_outline_rounded),
          ),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _passCtrl,
          obscureText: _obscure,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => unawaited(_submitPasswordLogin()),
          decoration: InputDecoration(
            labelText: l10n.loginPasswordLabel,
            prefixIcon: const Icon(Icons.lock_outline_rounded),
            suffixIcon: IconButton(
              tooltip: _obscure
                  ? l10n.loginShowPassword
                  : l10n.loginHidePassword,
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
        LiquidGlassButton(
          enabled: liquidGlass,
          expand: true,
          radius: 14,
          padding: const EdgeInsets.symmetric(vertical: 16),
          onPressed: _loading ? null : _submitPasswordLogin,
          label: _loading
              ? const SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(
                  l10n.loginSignIn,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
        ),
        if (_quickConnectEnabled) ...[
          const SizedBox(height: 12),
          LiquidGlassButton(
            enabled: liquidGlass,
            style: LiquidGlassButtonStyle.tonal,
            expand: true,
            radius: 14,
            padding: const EdgeInsets.symmetric(vertical: 15),
            onPressed: _loading ? null : _startQuickConnect,
            icon: const Icon(Icons.bolt_rounded),
            label: Text(
              l10n.loginQuickConnectButton,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildQuickConnectView(ColorScheme scheme, bool liquidGlass) {
    final l10n = l10nOf(context);
    final code = _qcSession!.code;
    void copyCode() {
      unawaited(Clipboard.setData(ClipboardData(text: code)));
      ScaffoldMessenger.of(context).showSnackBar(
        buildLiquidGlassSnackBar(
          context,
          liquidGlass: liquidGlass,
          message: l10n.loginQuickConnectCopied,
        ),
      );
    }

    final codeContent = Column(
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
          l10n.loginQuickConnectTapToCopy,
          style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
        ),
      ],
    );

    return Column(
      key: const ValueKey('qc_step'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Icon(Icons.bolt_rounded, size: 48, color: scheme.primary),
        const SizedBox(height: 14),
        Text(
          l10n.loginQuickConnectTitle,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Text(
          l10n.loginQuickConnectInstructions,
          textAlign: TextAlign.center,
          style: TextStyle(color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: 24),
        Semantics(
          button: true,
          label: l10n.loginQuickConnectCopySemantics,
          child: liquidGlass
              ? LiquidGlassCard(
                  enabled: true,
                  tintColor: scheme.primary,
                  tintOpacity: 0.16,
                  padding: const EdgeInsets.symmetric(
                    vertical: 22,
                    horizontal: 16,
                  ),
                  onTap: copyCode,
                  child: codeContent,
                )
              : InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: copyCode,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      vertical: 22,
                      horizontal: 16,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: scheme.primary.withValues(alpha: 0.5),
                      ),
                    ),
                    child: codeContent,
                  ),
                ),
        ),
        const SizedBox(height: 24),
        TextButton(
          onPressed: _cancelQuickConnect,
          child: Text(l10n.loginUsePasswordInstead),
        ),
      ],
    );
  }
}
