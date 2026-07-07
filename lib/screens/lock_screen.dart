import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/android_kiosk_bridge_service.dart';
import '../services/lock_pin_service.dart';

class LockScreen extends StatefulWidget {
  const LockScreen({super.key});

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  final TextEditingController _pinController = TextEditingController();
  String _statusMessage = '';
  String _title = 'Enter Lock PIN';
  bool _loading = false;
  bool _isSettingUp =
      false; // true when user is creating a PIN for the first time
  String? _firstPin; // stored first entry during setup
  bool _showPowerOptions = false;
  int _batteryLevel = 0;
  DateTime _now = DateTime.now();
  late final _timerStream = Stream<DateTime>.periodic(
    const Duration(seconds: 1),
    (_) => DateTime.now(),
  );

  @override
  void initState() {
    super.initState();
    _loadBattery();
    _checkPinStatus();
  }

  @override
  void dispose() {
    _pinController.dispose();
    super.dispose();
  }

  Future<void> _loadBattery() async {
    try {
      final level = await AndroidKioskBridgeService.getBatteryLevel();
      if (!mounted) return;
      setState(() => _batteryLevel = level);
    } catch (_) {}
  }

  Future<void> _checkPinStatus() async {
    final hasPin = await LockPinService.hasPin();
    if (!mounted) return;
    setState(() {
      _isSettingUp = !hasPin;
      _title = hasPin ? 'Enter Lock PIN' : 'Create Lock PIN';
    });
  }

  void _onKeyTap(String value) {
    if (_loading) return;

    if (value == '⌫') {
      if (_pinController.text.isNotEmpty) {
        _pinController.text = _pinController.text.substring(
          0,
          _pinController.text.length - 1,
        );
      }
    } else if (value == 'C') {
      _pinController.clear();
      setState(() => _statusMessage = '');
    } else {
      if (_pinController.text.length < 6) {
        _pinController.text += value;
      }
    }

    // Auto-submit when 6 digits entered
    if (_pinController.text.length == 6 && value != '⌫' && value != 'C') {
      if (_isSettingUp) {
        _handleSetupSubmit();
      } else {
        _verifyPin();
      }
    }
  }

  void _handleSetupSubmit() {
    final entered = _pinController.text;

    if (_firstPin == null) {
      // First entry — store and ask for confirmation
      setState(() {
        _firstPin = entered;
        _title = 'Confirm Lock PIN';
        _statusMessage = '';
        _pinController.clear();
      });
    } else {
      // Second entry — confirm they match
      if (entered == _firstPin) {
        _saveAndUnlock(entered);
      } else {
        HapticFeedback.vibrate();
        setState(() {
          _statusMessage = 'PINs do not match. Try again.';
          _firstPin = null;
          _title = 'Create Lock PIN';
          _pinController.clear();
        });
      }
    }
  }

  Future<void> _saveAndUnlock(String pin) async {
    setState(() => _loading = true);
    try {
      await LockPinService.setPin(pin);
      if (!mounted) return;
      HapticFeedback.heavyImpact();
      Navigator.of(context).pop(); // Dismiss lock screen
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _statusMessage = 'Error saving PIN';
        _loading = false;
      });
    }
  }

  Future<void> _verifyPin() async {
    setState(() => _loading = true);
    try {
      final ok = await LockPinService.verifyPin(_pinController.text);
      if (!mounted) return;

      if (ok) {
        HapticFeedback.heavyImpact();
        Navigator.of(context).pop(); // Dismiss lock screen
      } else {
        HapticFeedback.vibrate();
        setState(() {
          _statusMessage = 'Incorrect PIN';
          _loading = false;
        });
        _pinController.clear();
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _statusMessage = 'Error verifying PIN';
        _loading = false;
      });
      _pinController.clear();
    }
  }

  Future<void> _confirmReboot() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reboot Device'),
        content: const Text('Are you sure you want to restart the device?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Reboot'),
          ),
        ],
      ),
    );

    if (confirm == true && mounted) {
      try {
        await AndroidKioskBridgeService.reboot();
      } catch (_) {}
    }
  }

  Future<void> _confirmPowerOff() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Power Off'),
        content: const Text(
          'This will lock and put the screen to sleep. '
          'Press the power button to wake the device.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Power Off'),
          ),
        ],
      ),
    );

    if (confirm == true && mounted) {
      try {
        await AndroidKioskBridgeService.lockScreen();
      } catch (_) {}
    }
  }

  @override
  Widget build(BuildContext context) {
    final pinLength = _pinController.text.length;

    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: StreamBuilder<DateTime>(
                stream: _timerStream,
                builder: (context, snapshot) {
                  final dt = snapshot.data ?? _now;
                  final timeStr =
                      '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
                  final dateStr =
                      '${_weekday(dt.weekday)}, ${_monthShort(dt.month)} ${dt.day}';

                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(height: 40),

                      // Time
                      Text(
                        timeStr,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 64,
                          fontWeight: FontWeight.w300,
                          letterSpacing: 2,
                        ),
                      ),

                      // Date
                      Text(
                        dateStr,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.7),
                          fontSize: 18,
                        ),
                      ),
                      const SizedBox(height: 8),

                      // Battery
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _batteryLevel > 75
                                ? Icons.battery_full
                                : _batteryLevel > 40
                                ? Icons.battery_std
                                : _batteryLevel > 15
                                ? Icons.battery_alert
                                : Icons.battery_alert,
                            color: _batteryLevel > 50
                                ? Colors.green
                                : _batteryLevel > 20
                                ? Colors.orange
                                : Colors.red,
                            size: 18,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '$_batteryLevel%',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.5),
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 48),

                      // Title
                      Text(
                        _title,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      if (_isSettingUp) ...[
                        const SizedBox(height: 4),
                        Text(
                          _firstPin == null
                              ? 'Enter a 6-digit PIN'
                              : 'Re-enter to confirm',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.4),
                            fontSize: 13,
                          ),
                        ),
                      ],
                      const SizedBox(height: 20),

                      // PIN dots
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(6, (i) {
                          return Container(
                            width: 20,
                            height: 20,
                            margin: const EdgeInsets.symmetric(horizontal: 6),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.6),
                                width: 1.5,
                              ),
                              color: i < pinLength
                                  ? Colors.white
                                  : Colors.transparent,
                            ),
                          );
                        }),
                      ),
                      const SizedBox(height: 12),

                      // Status message
                      if (_statusMessage.isNotEmpty) ...[
                        Text(
                          _statusMessage,
                          style: TextStyle(
                            color:
                                _statusMessage.contains('Incorrect') ||
                                    _statusMessage.contains('not match')
                                ? Colors.red.shade300
                                : Colors.white70,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],

                      // Loading indicator
                      if (_loading)
                        const Padding(
                          padding: EdgeInsets.only(bottom: 8),
                          child: SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white54,
                            ),
                          ),
                        ),

                      const SizedBox(height: 24),

                      // PIN Keypad
                      _buildKeypad(),

                      const SizedBox(height: 24),

                      // Reset PIN option (only when not in setup mode)
                      if (!_isSettingUp)
                        TextButton(
                          onPressed: () async {
                            await LockPinService.clearPin();
                            if (!mounted) return;
                            setState(() {
                              _isSettingUp = true;
                              _firstPin = null;
                              _title = 'Create Lock PIN';
                              _statusMessage = 'PIN cleared. Enter a new PIN.';
                              _pinController.clear();
                            });
                          },
                          child: Text(
                            'Reset Lock PIN',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.3),
                              fontSize: 12,
                            ),
                          ),
                        ),

                      const SizedBox(height: 8),

                      // Power options toggle
                      if (!_showPowerOptions)
                        TextButton.icon(
                          onPressed: () =>
                              setState(() => _showPowerOptions = true),
                          icon: Icon(
                            Icons.power_settings_new,
                            color: Colors.white.withValues(alpha: 0.4),
                          ),
                          label: Text(
                            'Power Options',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.4),
                            ),
                          ),
                        )
                      else
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            // Reboot button
                            OutlinedButton.icon(
                              onPressed: _confirmReboot,
                              icon: const Icon(
                                Icons.restart_alt,
                                color: Colors.white70,
                              ),
                              label: const Text(
                                'Reboot',
                                style: TextStyle(color: Colors.white70),
                              ),
                              style: OutlinedButton.styleFrom(
                                side: const BorderSide(color: Colors.white30),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 10,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            // Power Off button
                            OutlinedButton.icon(
                              onPressed: _confirmPowerOff,
                              icon: const Icon(
                                Icons.power_settings_new,
                                color: Colors.orangeAccent,
                              ),
                              label: const Text(
                                'Power Off',
                                style: TextStyle(color: Colors.orangeAccent),
                              ),
                              style: OutlinedButton.styleFrom(
                                side: BorderSide(
                                  color: Colors.orangeAccent.withValues(
                                    alpha: 0.5,
                                  ),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 10,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            // Hide
                            IconButton(
                              onPressed: () =>
                                  setState(() => _showPowerOptions = false),
                              icon: const Icon(
                                Icons.close,
                                color: Colors.white38,
                              ),
                              tooltip: 'Hide power options',
                            ),
                          ],
                        ),

                      const SizedBox(height: 24),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildKeypad() {
    const keys = [
      ['1', '2', '3'],
      ['4', '5', '6'],
      ['7', '8', '9'],
      ['', '0', '⌫'],
    ];

    return Column(
      children: keys.map((row) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: row.map((key) {
              if (key.isEmpty) {
                return const SizedBox(width: 72, height: 56);
              }
              return Container(
                width: 72,
                height: 56,
                margin: const EdgeInsets.symmetric(horizontal: 6),
                child: Material(
                  color: Colors.white.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => _onKeyTap(key),
                    child: Center(
                      child: key == '⌫'
                          ? const Icon(
                              Icons.backspace_outlined,
                              color: Colors.white70,
                              size: 24,
                            )
                          : Text(
                              key,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 26,
                                fontWeight: FontWeight.w400,
                              ),
                            ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        );
      }).toList(),
    );
  }

  static String _weekday(int wd) {
    return ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][wd - 1];
  }

  static String _monthShort(int m) {
    return [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ][m - 1];
  }
}
