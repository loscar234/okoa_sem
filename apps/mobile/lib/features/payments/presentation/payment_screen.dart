import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/layout/responsive_layout.dart';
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
  final _phoneController = TextEditingController();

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
    final phone = _phoneController.text.trim();
    if (!RegExp(r'^\+?2547\d{8}$')
        .hasMatch(phone.replaceAll(RegExp(r'\s+'), ''))) {
      _showMessage('Enter a Kenyan mobile number such as 254712345678.');
      return;
    }
    await ref
        .read(paymentControllerProvider.notifier)
        .initiate(occurrenceId: widget.occurrenceId, phoneNumber: phone);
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
    PaymentPending(:final transaction) => _statusCard(
      'M-Pesa request sent',
      'Enter your PIN on ${transaction.phoneNumber}. We will verify the result automatically.',
    ),
    PaymentStillChecking() => Column(
      children: [
        _statusCard(
          'Still checking',
          'The payment has not been confirmed yet. You can refresh later; another charge will not be started.',
        ),
        _refreshButton(),
      ],
    ),
    PaymentUncertain(:final transaction) => Column(
      children: [
        _statusCard(
          'Payment needs reconciliation',
          transaction.resultDescription ?? 'We could not confirm dispatch. Refresh later before trying again.',
        ),
        _refreshButton(),
      ],
    ),
    PaymentPaidAvailable(:final transaction) => _resolutionActions(transaction),
    PaymentConsumed() => _statusCard(
      'Resolved',
      'The paid entitlement was consumed successfully.',
    ),
    PaymentFailed(:final message) => Column(
      children: [_statusCard('Payment not completed', message), _phoneForm()],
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
          hintText: '254712345678',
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

  Widget _statusCard(String title, String message) => Card(
    child: Padding(
      padding: AppSpacing.paddingMd,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(message),
        ],
      ),
    ),
  );

  Widget _refreshButton() => OutlinedButton.icon(
    onPressed: () =>
        ref.read(paymentControllerProvider.notifier).refreshStatus(),
    icon: const Icon(Icons.refresh),
    label: const Text('Refresh payment status'),
  );

  Widget _resolutionActions(PaymentTransaction transaction) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _statusCard(
        'Payment confirmed',
        'KES ${transaction.amount.toStringAsFixed(0)} is available for this occurrence.',
      ),
      const SizedBox(height: AppSpacing.md),
      FilledButton(
        onPressed: () =>
            ref.read(paymentControllerProvider.notifier).consumeFull(),
        child: const Text('Full override'),
      ),
      const SizedBox(height: AppSpacing.sm),
      OutlinedButton(
        onPressed: _partial,
        child: const Text('Partial reschedule'),
      ),
    ],
  );
}
