import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../../providers/auth_provider.dart';
import '../../providers/notification_provider.dart';

class ManageBookingsScreen extends StatefulWidget {
  const ManageBookingsScreen({super.key});

  @override
  State<ManageBookingsScreen> createState() => _ManageBookingsScreenState();
}

class _ManageBookingsScreenState extends State<ManageBookingsScreen> {
  final bookingsRef = FirebaseFirestore.instance.collection('bookings');

  DateTime? _fromDate;
  DateTime? _toDate;
  String _statusFilter = 'all';
  String _queryText = '';
  final DateFormat _dateFmt = DateFormat.yMMMd();
  bool _isExporting = false;

  Future<void> _pickFromDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _fromDate ?? DateTime.now().subtract(const Duration(days: 30)),
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 365 * 5)),
    );
    if (picked != null) setState(() => _fromDate = picked);
  }

  Future<void> _pickToDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _toDate ?? DateTime.now().add(const Duration(days: 30)),
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 365 * 5)),
    );
    if (picked != null) setState(() => _toDate = picked);
  }

  bool _passesFilters(Map<String, dynamic> data) {
    try {
      final checkIn = DateTime.parse(data['checkIn']);
      final checkOut = DateTime.parse(data['checkOut']);

      if (_fromDate != null && checkOut.isBefore(_fromDate!)) return false;
      if (_toDate != null && checkIn.isAfter(_toDate!)) return false;

      if (_statusFilter != 'all' && (data['status'] ?? '') != _statusFilter) return false;

      if (_queryText.isNotEmpty) {
        final q = _queryText.toLowerCase();
        final userId = (data['userId'] ?? '').toString().toLowerCase();
        if (!userId.contains(q)) return false;
      }

      return true;
    } catch (_) {
      return true;
    }
  }

  bool _hasConflict(Map<String, dynamic> target, List<QueryDocumentSnapshot> allDocs) {
    try {
      final roomId = target['roomId'];
      final tIn = DateTime.parse(target['checkIn']);
      final tOut = DateTime.parse(target['checkOut']);
      for (var doc in allDocs) {
        final d = doc.data() as Map<String, dynamic>;
        if (doc.id == target['id']) continue;
        if (d['roomId'] != roomId) continue;
        if ((d['status'] ?? '') != 'confirmed') continue;
        final oIn = DateTime.parse(d['checkIn']);
        final oOut = DateTime.parse(d['checkOut']);
        final overlap = tIn.isBefore(oOut) && tOut.isAfter(oIn);
        if (overlap) return true;
      }
    } catch (_) {}
    return false;
  }

  Future<void> _updateBookingDoc(String id, Map<String, dynamic> changes) async {
    final notificationProvider =
        Provider.of<NotificationProvider>(context, listen: false);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await bookingsRef.doc(id).update(changes);
      try {
        final bookingDoc = await bookingsRef.doc(id).get();
        final bookingData = bookingDoc.data();
        if (bookingData != null) {
          await notificationProvider.sendNotificationToUser(
            userId: bookingData['userId'] ?? '',
            title: 'Booking Updated',
            body: 'Your booking status is now ${changes['status'] ?? 'updated'}.',
          );
        }
      } catch (e) {
        debugPrint('Booking update notification failed: $e');
      }
      messenger.showSnackBar(const SnackBar(content: Text('Booking updated')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Update failed: $e')));
    }
  }

  Future<void> _cancelBooking(String id) async {
    final notificationProvider =
        Provider.of<NotificationProvider>(context, listen: false);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await bookingsRef.doc(id).update({'status': 'cancelled'});
      try {
        final bookingDoc = await bookingsRef.doc(id).get();
        final bookingData = bookingDoc.data();
        if (bookingData != null) {
          await notificationProvider.sendNotificationToUser(
            userId: bookingData['userId'] ?? '',
            title: 'Booking Cancelled',
            body: 'Your booking has been cancelled.',
          );
        }
      } catch (e) {
        debugPrint('Booking cancel notification failed: $e');
      }
      messenger.showSnackBar(const SnackBar(content: Text('Booking cancelled')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Cancel failed: $e')));
    }
  }

  Future<String> _exportBookingsToCsv(List<Map<String, dynamic>> bookings) async {
    final headers = ['id', 'userId', 'roomId', 'checkIn', 'checkOut', 'guests', 'totalPrice', 'status', 'paymentId'];
    final csvRows = <List<String>>[headers];
    for (var b in bookings) {
      csvRows.add([
        b['id'] ?? '',
        b['userId'] ?? '',
        b['roomId'] ?? '',
        b['checkIn'] ?? '',
        b['checkOut'] ?? '',
        (b['guests'] ?? '').toString(),
        (b['totalPrice'] ?? '').toString(),
        b['status'] ?? '',
        b['paymentId'] ?? '',
      ]);
    }
    final buffer = StringBuffer();
    for (var row in csvRows) {
      buffer.writeln(row.map((c) => '"${c.toString().replaceAll('"', '""')}"').join(','));
    }
    return buffer.toString();
  }

  Future<void> _triggerPreStayReminders() async {
    await Future.delayed(const Duration(seconds: 1));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Pre-stay reminders triggered (placeholder)')),
    );
  }

  Future<void> _exportCsv() async {
    setState(() => _isExporting = true);
    try {
      final snapshot = await bookingsRef.get();
      final docs = snapshot.docs.map((d) => d.data()).where(_passesFilters).toList();
      final csv = await _exportBookingsToCsv(docs);
      if (!mounted) return;
      setState(() => _isExporting = false);
      await showDialog(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('CSV Export (preview)'),
          content: SingleChildScrollView(
            child: Text(csv.substring(0, csv.length.clamp(0, 2000))),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Close'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isExporting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Export failed: $e')),
      );
    }
  }

  Future<void> _computeRevenue() async {
    final snapshot = await bookingsRef.get();
    final docs = snapshot.docs.map((d) => d.data()).where(_passesFilters).toList();
    double revenue = 0;
    for (var b in docs) {
      revenue += ((b['totalPrice'] ?? 0) as num).toDouble();
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Total revenue (filtered): KES ${revenue.toStringAsFixed(2)}')),
    );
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
        title: const Text('Manage Bookings'),
        actions: [
          IconButton(
            tooltip: 'Export visible bookings to CSV',
            icon: _isExporting
                ? const CircularProgressIndicator(color: Colors.white, strokeWidth: 2)
                : const Icon(Icons.download),
            onPressed: _isExporting ? null : _exportCsv,
          ),
          PopupMenuButton<String>(
            onSelected: (v) async {
              if (v == 'trigger_reminders') {
                await _triggerPreStayReminders();
              } else if (v == 'revenue_report') {
                await _computeRevenue();
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'trigger_reminders', child: Text('Trigger pre-stay reminders')),
              const PopupMenuItem(value: 'revenue_report', child: Text('Compute filtered revenue')),
            ],
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) => Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.search),
                        hintText: 'Search userId',
                      ),
                      onChanged: (v) => setState(() => _queryText = v.trim()),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    onPressed: _pickFromDate,
                    icon: const Icon(Icons.date_range),
                    label: Text(_fromDate == null ? 'From' : _dateFmt.format(_fromDate!)),
                  ),
                  const SizedBox(width: 6),
                  ElevatedButton.icon(
                    onPressed: _pickToDate,
                    icon: const Icon(Icons.date_range_outlined),
                    label: Text(_toDate == null ? 'To' : _dateFmt.format(_toDate!)),
                  ),
                ],
              ),
            ),
            SizedBox(
              height: 48,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  _statusChoice('all', 'All'),
                  _statusChoice('pending', 'Pending'),
                  _statusChoice('confirmed', 'Confirmed'),
                  _statusChoice('completed', 'Completed'),
                  _statusChoice('cancelled', 'Cancelled'),
                ],
              ),
            ),
            Expanded(
              child: StreamBuilder<QuerySnapshot>(
                stream: bookingsRef.orderBy('checkIn', descending: true).snapshots(),
                builder: (context, snapshot) {
                  if (snapshot.hasError) return Center(child: Text('Error: ${snapshot.error}'));
                  if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());

                  final docs = snapshot.data!.docs;

                  final visibleDocs = docs
                      .where((d) => _passesFilters(d.data() as Map<String, dynamic>))
                      .toList();

                  if (visibleDocs.isEmpty) {
                    return const Center(child: Text('No bookings found for selected filters.'));
                  }

                  return ListView.separated(
                    padding: const EdgeInsets.all(12),
                    itemBuilder: (context, index) {
                      final doc = visibleDocs[index];
                      final data = doc.data() as Map<String, dynamic>;
                      data['id'] = doc.id;
                      final hasConflict = _hasConflict(data, docs);

                      return _BookingCard(
                        data: data,
                        conflict: hasConflict,
                        onUpdate: (changes) => _updateBookingDoc(doc.id, changes),
                        onCancel: () => _cancelBooking(doc.id),
                      );
                    },
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemCount: visibleDocs.length,
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _statusChoice(String key, String label) {
    final selected = _statusFilter == key;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => setState(() => _statusFilter = key),
      ),
    );
  }
}

class _BookingCard extends StatefulWidget {
  final Map<String, dynamic> data;
  final bool conflict;
  final Future<void> Function(Map<String, dynamic> changes) onUpdate;
  final Future<void> Function() onCancel;

  const _BookingCard({
    required this.data,
    required this.conflict,
    required this.onUpdate,
    required this.onCancel,
  });

  @override
  State<_BookingCard> createState() => _BookingCardState();
}

class _BookingCardState extends State<_BookingCard> {
  bool _expanded = false;
  bool _editing = false;
  late TextEditingController _guestCtrl;
  late DateTime _checkIn;
  late DateTime _checkOut;
  String _status = 'pending';

  final DateFormat _dateFmt = DateFormat.yMMMd();

  @override
  void initState() {
    super.initState();
    _guestCtrl = TextEditingController(text: (widget.data['guests'] ?? '').toString());
    try {
      _checkIn = DateTime.parse(widget.data['checkIn']);
      _checkOut = DateTime.parse(widget.data['checkOut']);
    } catch (e) {
      _checkIn = DateTime.now();
      _checkOut = DateTime.now().add(const Duration(days: 1));
    }
    _status = (widget.data['status'] ?? 'pending').toString();
  }

  @override
  void dispose() {
    _guestCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate({required bool isStart}) async {
    final initial = isStart ? _checkIn : _checkOut;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 365 * 3)),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (isStart) {
        _checkIn = picked;
      } else {
        _checkOut = picked;
      }
    });
  }

  Widget _statusChip(String status) {
    return Chip(
      label: Text(status.replaceAll('_', ' ').toUpperCase()),
      backgroundColor: _statusColor(status).withValues(alpha: 0.15),
      labelStyle: TextStyle(color: _statusColor(status)),
    );
  }

  Color _statusColor(String s) {
    switch (s) {
      case 'confirmed':
        return Colors.green;
      case 'pending':
        return Colors.orange;
      case 'completed':
        return Colors.blue;
      case 'cancelled':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.data;
    final status = (d['status'] ?? 'unknown').toString();
    final color = _statusColor(status);
    final userId = d['userId'] ?? 'Unknown';

    return Card(
      elevation: 3,
      child: Column(
        children: [
          ListTile(
            leading: CircleAvatar(
              backgroundColor: color.withValues(alpha: 0.2),
              child: Icon(Icons.book_online, color: color),
            ),
            title: Text('Booking ${d['id']?.toString().substring(0, 6) ?? '—'} • KES ${(d['totalPrice'] ?? 0).toString()}'),
            subtitle: Text('${_dateFmt.format(_checkIn)} → ${_dateFmt.format(_checkOut)}'),
            trailing: Wrap(
              spacing: 8,
              children: [
                if (widget.conflict)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.red.shade100,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text('CONFLICT', style: TextStyle(color: Colors.red)),
                  ),
                _statusChip(status),
                IconButton(
                  icon: Icon(_expanded ? Icons.expand_less : Icons.expand_more),
                  onPressed: () => setState(() => _expanded = !_expanded),
                ),
              ],
            ),
          ),
          if (_expanded)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ListTile(
                    leading: const Icon(Icons.person),
                    title: Text(userId),
                    subtitle: Text('Guests: ${_guestCtrl.text}'),
                  ),
                  ListTile(
                    leading: const Icon(Icons.payment),
                    title: Text('Payment: ${(d['paymentId'] ?? '') == '' ? 'N/A' : d['paymentId']}'),
                    subtitle: Text('Amount: KES ${(d['totalPrice'] ?? 0).toString()}'),
                  ),
                  const Divider(),
                  if (_editing) ...[
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            icon: const Icon(Icons.date_range),
                            label: Text('Check-in: ${_dateFmt.format(_checkIn)}'),
                            onPressed: () => _pickDate(isStart: true),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            icon: const Icon(Icons.date_range_outlined),
                            label: Text('Check-out: ${_dateFmt.format(_checkOut)}'),
                            onPressed: () => _pickDate(isStart: false),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _guestCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Guests'),
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      initialValue: _status,
                      items: const [
                        DropdownMenuItem(value: 'pending', child: Text('Pending')),
                        DropdownMenuItem(value: 'confirmed', child: Text('Confirmed')),
                        DropdownMenuItem(value: 'completed', child: Text('Completed')),
                        DropdownMenuItem(value: 'cancelled', child: Text('Cancelled')),
                      ],
                      onChanged: (v) => setState(() => _status = v ?? _status),
                      decoration: const InputDecoration(labelText: 'Status'),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        OutlinedButton(
                          onPressed: () => setState(() => _editing = false),
                          child: const Text('Cancel'),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton(
                          onPressed: () async {
                            final guests = int.tryParse(_guestCtrl.text) ??
                                ((d['guests'] as num?)?.toInt() ?? 1);
                            final changes = {
                              'guests': guests,
                              'checkIn': _checkIn.toIso8601String(),
                              'checkOut': _checkOut.toIso8601String(),
                              'status': _status,
                            };
                            await widget.onUpdate(changes);
                            if (!mounted) return;
                            setState(() => _editing = false);
                          },
                          child: const Text('Save'),
                        ),
                      ],
                    ),
                  ] else ...[
                    Row(
                      children: [
                        TextButton.icon(
                          onPressed: () => setState(() => _editing = true),
                          icon: const Icon(Icons.edit),
                          label: const Text('Modify'),
                        ),
                        const SizedBox(width: 8),
                        TextButton.icon(
                          onPressed: widget.onCancel,
                          icon: const Icon(Icons.cancel),
                          label: const Text('Cancel'),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}