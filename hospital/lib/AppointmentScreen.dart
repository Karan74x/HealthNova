import 'package:flutter/material.dart';
import 'package:hospital/DoctorListScreen.dart';
import 'package:hospital/models/appointment.dart';
import 'package:hospital/services/healthnova_api.dart';
import 'package:hospital/widgets/common.dart';

/// The patient's own appointments in three tabs: upcoming, past and
/// declined. Pending requests can be cancelled here.
class AppointmentScreen extends StatefulWidget {
  const AppointmentScreen({super.key});

  @override
  State<AppointmentScreen> createState() => _AppointmentScreenState();
}

class _AppointmentScreenState extends State<AppointmentScreen> {
  static const _tabs = ['Upcoming', 'Past', 'Declined'];

  late Future<List<Appointment>> _appointments;
  String selectedTab = 'Upcoming';
  String? _cancellingId;

  @override
  void initState() {
    super.initState();
    _appointments = HealthNovaApi.myAppointments();
  }

  Future<void> _load() async {
    if (!mounted) return;
    final next = HealthNovaApi.myAppointments();
    setState(() {
      _appointments = next;
    });
    try {
      await next;
    } catch (_) {
      // Shown by the FutureBuilder
    }
  }

  List<Appointment> _inTab(List<Appointment> all, String tab) {
    final List<Appointment> result;
    switch (tab) {
      case 'Upcoming':
        result = all.where((a) => a.isUpcoming).toList()
          ..sort((a, b) => a.date!.compareTo(b.date!));
        break;
      case 'Declined':
        result = all.where((a) => a.status == 'Rejected').toList();
        break;
      default:
        result = all.where((a) => !a.isUpcoming && a.status != 'Rejected').toList();
    }
    return result;
  }

  Future<void> _cancel(Appointment appointment) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Cancel Appointment'),
        content: Text(
          'Cancel your request with ${appointment.doctor?.displayName ?? 'the doctor'} on '
          '${formatDate(appointment.date)} at ${appointment.time}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('No, Keep it'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Yes, Cancel', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _cancellingId = appointment.id);
    try {
      await HealthNovaApi.cancelAppointment(appointment.id);
      if (!mounted) return;
      showMessage(context, 'Appointment request cancelled.');
      await _load();
    } catch (error) {
      if (!mounted) return;
      showMessage(context, errorText(error), error: true);
    } finally {
      if (mounted) setState(() => _cancellingId = null);
    }
  }

  Future<void> _bookAgain(Appointment appointment) async {
    final doctor = appointment.doctor;
    if (doctor == null) return;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => DoctorProfileScreen(doctor: doctor)),
    );
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.blue[50],
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: Colors.blue[400],
        title: const Text('My Appointments', style: TextStyle(color: Colors.white)),
        centerTitle: true,
        elevation: 0,
      ),
      body: FutureBuilder<List<Appointment>>(
        future: _appointments,
        builder: (context, snapshot) {
          final all = snapshot.data ?? const <Appointment>[];
          return Column(
            children: [
              // Tab navigation
              Container(
                color: Colors.blue[400],
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 10),
                child: Row(
                  children: [
                    for (final tab in _tabs)
                      _buildTabButton(tab, _inTab(all, tab).length),
                  ],
                ),
              ),
              Expanded(child: _buildBody(snapshot)),
            ],
          );
        },
      ),
    );
  }

  Widget _buildBody(AsyncSnapshot<List<Appointment>> snapshot) {
    if (snapshot.connectionState != ConnectionState.done) {
      return const LoadingView();
    }
    if (snapshot.hasError) {
      return ErrorView(message: errorText(snapshot.error!), onRetry: _load);
    }
    final appointments = _inTab(snapshot.data!, selectedTab);
    return RefreshIndicator(
      onRefresh: _load,
      child: appointments.isEmpty
          ? ListView(children: [_buildEmptyState()])
          : ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: appointments.length,
              itemBuilder: (context, index) =>
                  _buildAppointmentCard(appointments[index]),
            ),
    );
  }

  Widget _buildTabButton(String tab, int count) {
    final isSelected = selectedTab == tab;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => selectedTab = tab),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: isSelected ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Center(
            child: Text(
              count > 0 ? '$tab ($count)' : tab,
              style: TextStyle(
                color: isSelected ? Colors.blue[700] : Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    final icon = selectedTab == 'Upcoming'
        ? Icons.calendar_today
        : selectedTab == 'Past'
            ? Icons.history
            : Icons.cancel;
    final text = selectedTab == 'Upcoming'
        ? 'No upcoming appointments'
        : selectedTab == 'Past'
            ? 'No past appointments'
            : 'No declined requests';
    return Padding(
      padding: const EdgeInsets.only(top: 80),
      child: Column(
        children: [
          Icon(icon, size: 80, color: Colors.grey[300]),
          const SizedBox(height: 20),
          Text(
            text,
            style: TextStyle(
              fontSize: 18,
              color: Colors.grey[600],
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Book an appointment from the Doctors tab',
            style: TextStyle(fontSize: 14, color: Colors.grey[500]),
          ),
        ],
      ),
    );
  }

  IconData _statusIcon(String status) {
    switch (status) {
      case 'Approved':
        return Icons.event_available;
      case 'Completed':
        return Icons.check_circle;
      case 'Rejected':
        return Icons.cancel;
      default:
        return Icons.schedule;
    }
  }

  String _statusText(Appointment appointment) {
    switch (appointment.status) {
      case 'Approved':
        return 'Confirmed by the doctor';
      case 'Completed':
        return 'Visit completed';
      case 'Rejected':
        return 'Declined by the doctor';
      default:
        return appointment.isUpcoming
            ? 'Waiting for the doctor to confirm'
            : 'Not confirmed before the date';
    }
  }

  Widget _buildAppointmentCard(Appointment appointment) {
    final color = statusColor(appointment.status);
    final doctor = appointment.doctor;
    final cancelling = _cancellingId == appointment.id;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => AppointmentDetailScreen(appointment: appointment),
          ),
        ),
        child: Column(
          children: [
            // Header with status
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.1),
                border: Border(
                  bottom: BorderSide(color: color.withValues(alpha: 0.3)),
                ),
              ),
              child: Row(
                children: [
                  Icon(_statusIcon(appointment.status), color: color, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _statusText(appointment),
                      style: TextStyle(
                        color: color,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  StatusChip(label: appointment.status, color: color),
                ],
              ),
            ),

            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  Row(
                    children: [
                      InitialsAvatar(initials: doctor?.initials ?? 'DR', radius: 32),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              doctor?.displayName ?? 'Doctor',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              doctor?.specialization ?? '',
                              style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Icon(Icons.calendar_today,
                                    size: 14, color: Colors.blue[600]),
                                const SizedBox(width: 4),
                                Text(
                                  formatDate(appointment.date),
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.blue[700],
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Icon(Icons.access_time,
                                    size: 14, color: Colors.blue[600]),
                                const SizedBox(width: 4),
                                Text(
                                  appointment.time,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.blue[700],
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Divider(height: 1),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Hospital',
                                style: TextStyle(fontSize: 12, color: Colors.grey[600])),
                            const SizedBox(height: 4),
                            Text(
                              doctor?.hospital ?? '—',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text('Fee',
                              style: TextStyle(fontSize: 12, color: Colors.grey[600])),
                          const SizedBox(height: 4),
                          Text(
                            doctor?.feeLabel ?? '—',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: Colors.blue[700],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  if (appointment.reason.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Reason: ${appointment.reason}',
                        style: TextStyle(fontSize: 13, color: Colors.grey[800]),
                      ),
                    ),
                  ],
                  if (appointment.isPending && appointment.isUpcoming) ...[
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: cancelling ? null : () => _cancel(appointment),
                        icon: cancelling
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.close),
                        label: const Text('Cancel Request'),
                        style: OutlinedButton.styleFrom(foregroundColor: Colors.red),
                      ),
                    ),
                  ],
                  if (appointment.status == 'Completed' && doctor != null) ...[
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: () => _bookAgain(appointment),
                        icon: const Icon(Icons.add),
                        label: const Text('Book Again'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blue,
                          foregroundColor: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Everything about one appointment.
class AppointmentDetailScreen extends StatelessWidget {
  const AppointmentDetailScreen({super.key, required this.appointment});

  final Appointment appointment;

  @override
  Widget build(BuildContext context) {
    final doctor = appointment.doctor;
    final color = statusColor(appointment.status);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.blue[400],
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('Appointment Details', style: TextStyle(color: Colors.white)),
        centerTitle: true,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: color.withValues(alpha: 0.4)),
            ),
            child: Row(
              children: [
                Icon(Icons.info_outline, color: color),
                const SizedBox(width: 12),
                Text(
                  'Status: ${appointment.status}',
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          _section('Doctor', [
            _row('Name', doctor?.displayName ?? '—'),
            _row('Speciality', doctor?.specialization ?? '—'),
            _row('Hospital', doctor?.hospital ?? '—'),
            _row('Fee', doctor?.feeLabel ?? '—'),
          ]),
          const SizedBox(height: 16),
          _section('Appointment', [
            _row('Date', formatDate(appointment.date)),
            _row('Time', appointment.time),
            _row('Reason', appointment.reason.isEmpty ? '—' : appointment.reason),
          ]),
        ],
      ),
    );
  }

  Widget _section(String title, List<Widget> rows) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            ...rows,
          ],
        ),
      ),
    );
  }

  Widget _row(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(label, style: TextStyle(color: Colors.grey[600])),
          ),
          Expanded(
            child: Text(value, style: const TextStyle(fontWeight: FontWeight.w500)),
          ),
        ],
      ),
    );
  }
}
