import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../models/payment_model.dart';
import '../../providers/payment_provider.dart';
import '../../providers/auth_provider.dart';

class PaymentDashboardScreen extends StatefulWidget {
  const PaymentDashboardScreen({super.key});

  @override
  State<PaymentDashboardScreen> createState() => _PaymentDashboardScreenState();
}

class _PaymentDashboardScreenState extends State<PaymentDashboardScreen> {
  String _filterStatus = 'all';
  DateTimeRange? _dateRange;
  final TextEditingController _searchController = TextEditingController();
  List<PaymentModel> _payments = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadPayments();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadPayments() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final payments =
          await Provider.of<PaymentProvider>(context, listen: false).getAdminPayments();
      if (!mounted) return;
      setState(() {
        _payments = payments;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _selectDateRange() async {
    final DateTimeRange? picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      initialDateRange: _dateRange ??
          DateTimeRange(
            start: DateTime.now().subtract(const Duration(days: 30)),
            end: DateTime.now(),
          ),
    );
    if (picked != null) setState(() => _dateRange = picked);
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    if (!authProvider.isAdmin) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.pushReplacementNamed(context, '/home');
      });
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Payment Transactions'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadPayments,
            tooltip: 'Refresh',
          ),
          IconButton(
            icon: const Icon(Icons.filter_alt),
            onPressed: _showFilterDialog,
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) => Column(
          children: [
            Padding(
              padding: EdgeInsets.all(constraints.maxWidth > 600 ? 24 : 8),
              child: TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  labelText: 'Search payments',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.clear),
                    onPressed: () {
                      _searchController.clear();
                      setState(() {});
                    },
                  ),
                ),
                onChanged: (value) => setState(() {}),
              ),
            ),
            Expanded(child: _buildPaymentList()),
          ],
        ),
      ),
    );
  }

  Widget _buildPaymentList() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(child: Text(_error!));
    }

    var filteredPayments = _payments;

    if (_filterStatus != 'all') {
      filteredPayments = filteredPayments.where((p) => p.status == _filterStatus).toList();
    }

    if (_dateRange != null) {
      filteredPayments = filteredPayments
          .where((p) =>
              p.createdAt.isAfter(_dateRange!.start) &&
              p.createdAt.isBefore(_dateRange!.end))
          .toList();
    }

    if (_searchController.text.isNotEmpty) {
      final searchTerm = _searchController.text.toLowerCase();
      filteredPayments = filteredPayments
          .where((p) =>
              p.bookingId.toLowerCase().contains(searchTerm) ||
              p.userId.toLowerCase().contains(searchTerm) ||
              p.reference.toLowerCase().contains(searchTerm))
          .toList();
    }

    if (filteredPayments.isEmpty) {
      return const Center(child: Text('No matching payments found'));
    }

    return ListView.builder(
      itemCount: filteredPayments.length,
      itemBuilder: (context, index) {
        final payment = filteredPayments[index];
        return Card(
          margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: ListTile(
            title: Text(
              '${payment.currency} ${payment.amount.toStringAsFixed(2)}',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Booking: ${payment.bookingId}'),
                Text('Method: ${payment.paymentMethod}'),
                Text(
                  DateFormat('MMM dd, yyyy - HH:mm').format(payment.createdAt),
                  style: const TextStyle(fontSize: 12),
                ),
              ],
            ),
            trailing: Chip(
              label: Text(
                payment.status.toUpperCase(),
                style: const TextStyle(fontSize: 12),
              ),
              backgroundColor: _getStatusColor(payment.status),
            ),
            onTap: () => _showPaymentDetails(payment),
          ),
        );
      },
    );
  }

  Color? _getStatusColor(String status) {
    switch (status) {
      case 'successful':
        return Colors.green[100];
      case 'failed':
        return Colors.red[100];
      case 'pending':
        return Colors.amber[100];
      default:
        return Colors.grey[100];
    }
  }

  void _showPaymentDetails(PaymentModel payment) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Payment Details - ${payment.id}'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildDetailRow('Amount', '${payment.currency} ${payment.amount.toStringAsFixed(2)}'),
              _buildDetailRow('Booking ID', payment.bookingId),
              _buildDetailRow('User ID', payment.userId),
              _buildDetailRow('Payment Method', payment.paymentMethod),
              _buildDetailRow('Status', payment.status.toUpperCase()),
              _buildDetailRow('Server verified', payment.serverVerified ? 'Yes' : 'No'),
              _buildDetailRow('Reference', payment.reference.isNotEmpty ? payment.reference : payment.gatewayReference),
              _buildDetailRow('Created', DateFormat.yMMMd().add_jm().format(payment.createdAt)),
              if (payment.completedAt != null)
                _buildDetailRow('Completed', DateFormat.yMMMd().add_jm().format(payment.completedAt!)),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('CLOSE')),
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 120, child: Text('$label:', style: const TextStyle(fontWeight: FontWeight.bold))),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }

  Future<void> _showFilterDialog() async {
    await showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Filter Payments'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              initialValue: _filterStatus,
              items: const [
                DropdownMenuItem(value: 'all', child: Text('All Statuses')),
                DropdownMenuItem(value: 'successful', child: Text('Successful')),
                DropdownMenuItem(value: 'failed', child: Text('Failed')),
                DropdownMenuItem(value: 'pending', child: Text('Pending')),
              ],
              onChanged: (value) => setState(() => _filterStatus = value ?? 'all'),
              decoration: const InputDecoration(labelText: 'Status'),
            ),
            const SizedBox(height: 16),
            InkWell(
              onTap: _selectDateRange,
              child: InputDecorator(
                decoration: const InputDecoration(labelText: 'Date Range'),
                child: Text(
                  _dateRange == null
                      ? 'Select date range'
                      : '${DateFormat.yMd().format(_dateRange!.start)} - ${DateFormat.yMd().format(_dateRange!.end)}',
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              setState(() {
                _filterStatus = 'all';
                _dateRange = null;
              });
              Navigator.pop(dialogContext);
            },
            child: const Text('RESET'),
          ),
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('APPLY')),
        ],
      ),
    );
  }
}