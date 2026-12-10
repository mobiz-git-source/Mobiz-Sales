import 'package:flutter/material.dart';

/// Shown instead of a list that is empty: either nothing matches, or the list
/// could not be loaded (then with the reason and a Try again button), so an
/// empty screen never hides a failed call.
class LoadState extends StatelessWidget {
  final String? error;
  final String emptyText;
  final VoidCallback? onRetry;
  const LoadState({super.key, this.error, required this.emptyText, this.onRetry});

  static String reason(Object e) {
    final s = e.toString();
    if (s.contains('SocketException') || s.contains('ClientException') || s.contains('Failed host lookup')) {
      return 'No connection to the server. Check the internet on the phone.';
    }
    if (s.contains('TimeoutException')) return 'The server did not answer in time.';
    if (s.contains('401') || s.contains('403')) return 'Your login has expired. Please log in again.';
    return 'Could not load. Please try again.';
  }

  @override
  Widget build(BuildContext context) {
    final failed = error != null;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(failed ? Icons.cloud_off_rounded : Icons.inventory_2_outlined,
                size: 44, color: failed ? const Color(0xFFB45309) : const Color(0xFF94A3B8)),
            const SizedBox(height: 12),
            Text(failed ? error! : emptyText,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 15, color: Color(0xFF334155), height: 1.4)),
            if (failed && onRetry != null) ...[
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Try again'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
