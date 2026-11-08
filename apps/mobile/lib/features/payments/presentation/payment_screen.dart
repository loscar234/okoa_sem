import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/layout/responsive_layout.dart';
import '../../../shared/theme/app_colors.dart';
import '../../../shared/theme/app_spacing.dart';
import '../domain/entities/payment_transaction.dart';
import 'payment_controller.dart';

class PaymentScreen extends ConsumerStatefulWidget {
  final String occurrenceId;
  const PaymentScreen({super.key, required this.occurrenceId});
  @override
  ConsumerState<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends ConsumerState<PaymentScreen>
    with WidgetsBindingObserver {
  final _phoneController = TextEditingController(text: '0712345678');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => ref
          .read(paymentControllerProvider.notifier)
          .recover(widget.occurrenceId),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(paymentControllerProvider.notifier).refreshStatus();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _initiate() async {
    final rawPhone = _phoneController.text.trim().replaceAll(RegExp(r'[\s\-]'), '');
    if (!RegExp(r'^(\+?254|0)?[17]\d{8}$').hasMatch(rawPhone)) {
      _showMessage('Enter a valid Kenyan mobile number such as 0712345678 or 254712345678.');
      return;
    }
    await ref
        .read(paymentControllerProvider.notifier)
        .initiate(occurrenceId: widget.occurrenceId, phoneNumber: rawPhone);
  }

  Future<void> _partial() async {
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
    );
    if (time == null || !mounted) {
      return;
    }
    final now = DateTime.now();
    await ref
        .read(paymentControllerProvider.notifier)
        .consumePartial(
          DateTime(now.year, now.month, now.day, time.hour, time.minute),
        );
  }

  void _showMessage(String message) => ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(SnackBar(content: Text(message)));

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(paymentControllerProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Resolve Schedule')),
      body: ResponsiveLayout(
        padding: AppSpacing.paddingLg,
        child: ListView(
          children: [
            const Text(
              'Paid schedule resolution',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: AppSpacing.sm),
            const Text(
              'A confirmed M-Pesa payment creates one entitlement. Choose how to use it only after payment is confirmed.',
            ),
            const SizedBox(height: AppSpacing.lg),
            _buildState(state),
          ],
        ),
      ),
    );
  }

  Widget _buildState(PaymentState state) => switch (state) {
    PaymentIdle() => _phoneForm(),
    PaymentBusy() => const Center(
      child: Padding(
        padding: EdgeInsets.all(32),
        child: CircularProgressIndicator(),
      ),
    ),
    PaymentPending(:final transaction) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _statusCard(
          'M-Pesa request sent',
          'Enter your PIN on ${transaction.phoneNumber} to authorize KES 20. We will detect your payment automatically.',
          icon: Icons.phonelink_ring_outlined,
          iconColor: Theme.of(context).colorScheme.primary,
        ),
        const SizedBox(height: AppSpacing.md),
        const Center(
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
            child: CircularProgressIndicator(strokeWidth: 2.5),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        OutlinedButton(
          onPressed: () =>
              ref.read(paymentControllerProvider.notifier).reset(),
          child: const Text('Cancel / Change Number'),
        ),
      ],
    ),
    PaymentStillChecking(:final transaction) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _statusCard(
          'Still confirming payment...',
          'If you completed the PIN prompt on ${transaction.phoneNumber}, Safaricom may still be confirming. Tap "Check Again" below to verify the outcome.',
          icon: Icons.hourglass_top_outlined,
          iconColor: Colors.orange,
        ),
        const SizedBox(height: AppSpacing.md),
        FilledButton.icon(
          onPressed: () =>
              ref.read(paymentControllerProvider.notifier).refreshStatus(),
          icon: const Icon(Icons.refresh),
          label: const Text('Check Again'),
        ),
        const SizedBox(height: AppSpacing.sm),
        OutlinedButton(
          onPressed: () =>
              ref.read(paymentControllerProvider.notifier).reset(),
          child: const Text('Cancel / Try Another Method'),
        ),
      ],
    ),
    PaymentUncertain(:final transaction) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _statusCard(
          'Payment status uncertain',
          transaction.resultDescription ??
              'We could not confirm dispatch. Reconcile this transaction before retrying.',
          icon: Icons.help_outline,
          iconColor: Colors.amber,
        ),
        const SizedBox(height: AppSpacing.md),
        FilledButton.icon(
          onPressed: () =>
              ref.read(paymentControllerProvider.notifier).refreshStatus(),
          icon: const Icon(Icons.refresh),
          label: const Text('Check Again'),
        ),
        const SizedBox(height: AppSpacing.sm),
        OutlinedButton(
          onPressed: () =>
              ref.read(paymentControllerProvider.notifier).reset(),
          child: const Text('Cancel'),
        ),
      ],
    ),
    PaymentPaidAvailable(:final transaction) => _resolutionActions(transaction),
    PaymentConsumed() => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _statusCard(
          'Resolved',
          'The paid entitlement was consumed successfully.',
          icon: Icons.check_circle_outline,
          iconColor: AppColors.success,
        ),
        const SizedBox(height: AppSpacing.md),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Done'),
        ),
      ],
    ),
    PaymentFailed(:final message) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _statusCard(
          'Payment not completed',
          message,
          icon: Icons.error_outline,
          iconColor: Theme.of(context).colorScheme.error,
        ),
        const SizedBox(height: AppSpacing.md),
        FilledButton.icon(
          onPressed: () =>
              ref.read(paymentControllerProvider.notifier).reset(),
          icon: const Icon(Icons.replay),
          label: const Text('Try Again'),
        ),
      ],
    ),
  };

  Widget _phoneForm() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TextField(
        controller: _phoneController,
        keyboardType: TextInputType.phone,
        decoration: const InputDecoration(
          labelText: 'M-Pesa phone number',
          hintText: '0712345678 or 254712345678',
          prefixIcon: Icon(Icons.phone_android),
          border: OutlineInputBorder(),
        ),
      ),
      const SizedBox(height: AppSpacing.md),
      FilledButton(
        onPressed: _initiate,
        child: const Text('Request M-Pesa payment — KES 20'),
      ),
    ],
  );

  Widget _statusCard(
    String title,
    String message, {
    IconData? icon,
    Color? iconColor,
  }) => Card(
    child: Padding(
      padding: AppSpacing.paddingMd,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (icon != null) ...[
                Icon(icon, color: iconColor, size: 24),
                const SizedBox(width: AppSpacing.sm),
              ],
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(message),
        ],
      ),
    ),
  );

  Widget _resolutionActions(PaymentTransaction transaction) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _statusCard(
        'Payment confirmed',
        'KES ${transaction.amount.toStringAsFixed(0)} is available for this occurrence.${transaction.receiptNumber != null ? " Receipt: ${transaction.receiptNumber}" : ""}',
        icon: Icons.check_circle_rounded,
        iconColor: AppColors.success,
      ),
      const SizedBox(height: AppSpacing.md),
      FilledButton(
        onPressed: () =>
            ref.read(paymentControllerProvider.notifier).consumeFull(),
        child: const Text('Full override (Cancel Task)'),
      ),
      const SizedBox(height: AppSpacing.sm),
      OutlinedButton(
        onPressed: _partial,
        child: const Text('Partial reschedule'),
      ),
    ],
  );
}
