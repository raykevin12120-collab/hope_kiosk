import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../services/android_kiosk_bridge_service.dart';

class SafeBrowserScreen extends StatefulWidget {
  const SafeBrowserScreen({
    super.key,
    required this.homeUrl,
    required this.urlAllowlist,
    this.useDnsMode = true,
  });

  final String? homeUrl;
  final List<String> urlAllowlist;
  final bool useDnsMode;

  @override
  State<SafeBrowserScreen> createState() => _SafeBrowserScreenState();
}

class _SafeBrowserScreenState extends State<SafeBrowserScreen> {
  late final WebViewController _controller;
  final TextEditingController _urlController = TextEditingController();
  bool _isLoading = false;
  double _progress = 0;
  bool _dnsEnforced = false;

  static const String _defaultHomeUrl = 'https://www.google.com';

  // Hardcoded block list — catches what DNS might miss
  static const Set<String> _hardBlockedHosts = {
    // Social media
    'facebook.com',
    'fb.com',
    'instagram.com',
    'tiktok.com',
    'twitter.com',
    'x.com',
    'snapchat.com',
    'reddit.com',
    'pinterest.com',
    'tumblr.com',
    'discord.com',
    'telegram.org',
    'whatsapp.com',
    'signal.org',
    'linkedin.com',
    // Adult content
    'pornhub.com',
    'xvideos.com',
    'xnxx.com',
    'onlyfans.com',
    'chaturbate.com',
    'livejasmin.com',
    // VPNs & proxies
    'expressvpn.com',
    'nordvpn.com',
    'protonvpn.com',
    'surfshark.com',
    'hidemyass.com',
    'hide.me',
    'tunnelbear.com',
    'windscribe.com',
    'vyprvpn.com',
    'ipvanish.com',
    'privateinternetaccess.com',
    // Gambling
    'bet365.com',
    'fanduel.com',
    'draftkings.com',
    'pokerstars.com',
    '888.com',
    'williamhill.com',
    'betway.com',
    'bovada.lv',
    // Malware / phishing domains
    'file2store.com',
    'download-now.org',
    'free-downloads.net',
    // Tor / dark web
    'torproject.org',
    'onion.link',
    'onion.cab',
    'dark.fail',
    // Dating
    'tinder.com',
    'bumble.com',
    'hinge.co',
    'okcupid.com',
    'match.com',
    'grindr.com',
    'ashleymadison.com',
    'adultfriendfinder.com',
    // Illegal substances
    'leafly.com',
    'weedmaps.com',
  };

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (url) {
            setState(() {
              _isLoading = true;
              _progress = 0;
              _urlController.text = url;
            });
          },
          onPageFinished: (url) {
            setState(() {
              _isLoading = false;
            });
          },
          onProgress: (progress) {
            setState(() => _progress = progress / 100.0);
          },
          onNavigationRequest: (request) {
            if (_isUrlAllowed(request.url)) {
              return NavigationDecision.navigate;
            }
            _showBlockedPage(request.url);
            return NavigationDecision.prevent;
          },
          onWebResourceError: (error) {
            _showError('Page load error: ${error.description}');
          },
        ),
      )
      ..addJavaScriptChannel('hopeKiosk', onMessageReceived: (_) {});

    final startUrl = widget.homeUrl ?? _defaultHomeUrl;
    _urlController.text = startUrl;
    _controller.loadRequest(Uri.parse(startUrl));

    // Check DNS status
    _checkDnsStatus();
  }

  Future<void> _checkDnsStatus() async {
    try {
      final status = await AndroidKioskBridgeService.getPrivateDnsStatus();
      if (mounted) {
        setState(() {
          _dnsEnforced = (status['isEnforced'] as bool?) ?? false;
        });
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  bool _isUrlAllowed(String url) {
    // Step 1: Always check hardcoded block list (social media, adult, VPN, etc.)
    if (_isHardBlocked(url)) {
      return false;
    }

    // Step 2: DNS mode — free browsing (filtered at DNS level + hard block list)
    if (widget.useDnsMode) {
      return true;
    }

    // Step 3: Strict allowlist mode
    if (widget.urlAllowlist.isEmpty) {
      return true; // No allowlist = allow all
    }

    return _matchesAllowlist(url);
  }

  bool _isHardBlocked(String url) {
    try {
      final uri = Uri.parse(url);
      final host = uri.host.toLowerCase();

      // Check exact host match
      if (_hardBlockedHosts.contains(host)) {
        return true;
      }

      // Check subdomain matches (e.g., www.facebook.com → facebook.com)
      for (final blocked in _hardBlockedHosts) {
        if (host == blocked || host.endsWith('.$blocked')) {
          return true;
        }
      }
    } catch (_) {}
    return false;
  }

  bool _matchesAllowlist(String url) {
    try {
      final uri = Uri.parse(url);
      final host = uri.host.toLowerCase();
      for (final entry in widget.urlAllowlist) {
        final trimmed = entry.trim();
        if (trimmed.isEmpty) {
          continue;
        }
        if (host == trimmed || host.endsWith('.$trimmed')) {
          return true;
        }
        if (trimmed.startsWith('https://') || trimmed.startsWith('http://')) {
          final allowedUri = Uri.tryParse(trimmed);
          if (allowedUri != null && host == allowedUri.host) {
            return true;
          }
        }
      }
    } catch (_) {
      return false;
    }
    return false;
  }

  void _showBlockedPage(String url) {
    if (!mounted) {
      return;
    }
    String reason = 'outside the approved browsing policy';
    if (_isHardBlocked(url)) {
      reason =
          'blocked by content filtering (social media, adult, VPN, '
          'gambling, or other restricted content)';
    } else if (!widget.useDnsMode) {
      reason = 'outside the approved browsing allowlist';
    }
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('Blocked'),
        content: Text('This page is $reason:\n\n$url'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  void _showError(String message) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  void _navigateTo(String text) {
    String url = text.trim();
    if (url.isEmpty) {
      return;
    }
    if (!url.startsWith('http://') && !url.startsWith('https://')) {
      if (!url.contains('.')) {
        url = 'https://www.google.com/search?q=${Uri.encodeComponent(url)}';
      } else {
        url = 'https://$url';
      }
    }
    _controller.loadRequest(Uri.parse(url));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Safe Browser'),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        actions: [
          // DNS status chip
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: _dnsEnforced
                    ? Colors.green.shade100
                    : Colors.orange.shade100,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: _dnsEnforced
                      ? Colors.green.shade300
                      : Colors.orange.shade300,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    _dnsEnforced ? Icons.shield : Icons.warning_amber,
                    size: 14,
                    color: _dnsEnforced
                        ? Colors.green.shade700
                        : Colors.orange.shade700,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    _dnsEnforced ? 'DNS Safe' : 'No DNS',
                    style: TextStyle(
                      fontSize: 10,
                      color: _dnsEnforced
                          ? Colors.green.shade700
                          : Colors.orange.shade700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(56),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.arrow_back, size: 22),
                  onPressed: () => _controller.goBack(),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 36,
                    minHeight: 36,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.arrow_forward, size: 22),
                  onPressed: () => _controller.goForward(),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 36,
                    minHeight: 36,
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: SizedBox(
                    height: 36,
                    child: TextField(
                      controller: _urlController,
                      style: const TextStyle(fontSize: 13),
                      decoration: InputDecoration(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 0,
                        ),
                        border: const OutlineInputBorder(),
                        isDense: true,
                        hintText: widget.useDnsMode
                            ? 'DNS-filtered browsing — search or enter address'
                            : 'Search or enter address',
                      ),
                      onSubmitted: _navigateTo,
                      keyboardType: TextInputType.url,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                IconButton(
                  icon: const Icon(Icons.refresh, size: 22),
                  onPressed: () => _controller.reload(),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 36,
                    minHeight: 36,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      body: Column(
        children: [
          if (_isLoading) LinearProgressIndicator(value: _progress),
          // DNS enforcement banner
          if (widget.useDnsMode) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              color: _dnsEnforced
                  ? Colors.green.shade50
                  : Colors.orange.shade50,
              child: Row(
                children: [
                  Icon(
                    _dnsEnforced ? Icons.shield : Icons.info_outline,
                    size: 14,
                    color: _dnsEnforced
                        ? Colors.green.shade700
                        : Colors.orange.shade700,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      _dnsEnforced
                          ? 'Content filtered by AdGuard Family DNS'
                          : 'DNS filter not active — tap to enforce',
                      style: TextStyle(
                        fontSize: 11,
                        color: _dnsEnforced
                            ? Colors.green.shade700
                            : Colors.orange.shade700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          Expanded(child: WebViewWidget(controller: _controller)),
        ],
      ),
    );
  }
}
