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
        title: const Text('Cancel this request?'),
        content: Text(
          'Cancel your request with ${appointment.doctor?.displayName ?? 'the doctor'} on '
          '${formatDate(appointment.date)} at ${appointment.time}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Keep it'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.negative),
            child: const Text('Cancel request'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _cancellingId = appointment.id);
    try {
      await HealthNovaApi.cancelAppointment(appointment.id);
      if (!mounted) return;
      showMessage(context, 'Request cancelled');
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
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('My appointments'),
        shape: const Border(),
      ),
      body: FutureBuilder<List<Appointment>>(
        future: _appointments,
        builder: (context, snapshot) {
          final all = snapshot.data ?? const <Appointment>[];
          return Column(
            children: [
              // Tab navigation
              Container(
                height: 44,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                decoration: const BoxDecoration(
                  color: AppColors.surface,
                  border: Border(bottom: BorderSide(color: AppColors.hairline)),
                ),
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
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
              itemCount: appointments.length,
              itemBuilder: (context, index) =>
                  _buildAppointmentCard(appointments[index]),
            ),
    );
  }

  Widget _buildTabButton(String tab, int count) {
    final isSelected = selectedTab == tab;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => selectedTab = tab),
        child: Container(
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: isSelected ? AppColors.accent : Colors.transparent,
                width: 2,
              ),
            ),
          ),
          child: Center(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: tab),
                  if (count > 0)
                    TextSpan(
                      text: '  $count',
                      style: TextStyle(
                        color: isSelected ? AppColors.accent : AppColors.inkMuted,
                      ),
                    ),
                ],
              ),
              style: TextStyle(
                color: isSelected ? AppColors.ink : AppColors.inkSecondary,
                fontWeight: isSelected ? FontWeight.w500 : FontWeight.w400,
                fontSize: 14,
                fontFeatures: tabularFigures,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    final icon = selectedTab == 'Upcoming'
        ? Icons.calendar_today_outlined
        : selectedTab == 'Past'
            ? Icons.history
            : Icons.event_busy_outlined;
    final text = selectedTab == 'Upcoming'
        ? 'No upcoming appointments'
        : selectedTab == 'Past'
            ? 'No past appointments'
            : 'No declined requests';
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 80, 24, 24),
      child: Column(
        children: [
          Icon(icon, size: 32, color: AppColors.inkMuted),
          const SizedBox(height: 12),
          Text(text, style: AppText.cardTitle),
          const SizedBox(height: 4),
          const Text(
            'Book an appointment from the Doctors tab',
            style: AppText.secondary,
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

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppCard(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => AppointmentDetailScreen(appointment: appointment),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // When, then the status, like a line on the ward board
            Row(
              children: [
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(text: appointment.time),
                        TextSpan(
                          text: '   ${formatDate(appointment.date)}',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w400,
                            color: AppColors.inkSecondary,
                          ),
                        ),
                      ],
                    ),
                    style: AppText.figure.copyWith(fontSize: 17),
                  ),
                ),
                StatusChip(label: appointment.status, color: color),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                InitialsAvatar(initials: doctor?.initials ?? 'DR', radius: 20),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(doctor?.displayName ?? 'Doctor', style: AppText.cardTitle),
                      const SizedBox(height: 2),
                      Text(doctor?.specialization ?? '', style: AppText.secondary),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(_statusIcon(appointment.status), color: color, size: 16),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(_statusText(appointment), style: AppText.secondary),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Divider(),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Hospital', style: AppText.meta),
                      const SizedBox(height: 2),
                      Text(doctor?.hospital ?? '—', style: AppText.body),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    const Text('Fee', style: AppText.meta),
                    const SizedBox(height: 2),
                    Text(
                      doctor?.feeLabel ?? '—',
                      style: AppText.figure.copyWith(fontSize: 14),
                    ),
                  ],
                ),
              ],
            ),
            if (appointment.reason.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text('Reason: ${appointment.reason}', style: AppText.secondary),
            ],
            if (appointment.isPending && appointment.isUpcoming) ...[
              const SizedBox(height: 16),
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
                      : const Icon(Icons.close, size: 18),
                  label: const Text('Cancel request'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.negative,
                    minimumSize: const Size(64, 44),
                  ),
                ),
              ),
            ],
            if (appointment.status == 'Completed' && doctor != null) ...[
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => _bookAgain(appointment),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Book again'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.accent,
                    minimumSize: const Size(64, 44),
                  ),
                ),
              ),
            ],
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
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('Appointment details'),
        titleSpacing: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                ),
                const SizedBox(width: 12),
                Text(
                  'Status: ${appointment.status}',
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.w500,
                    fontSize: 15,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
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
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: AppText.cardTitle),
          const SizedBox(height: 8),
          ...rows,
        ],
      ),
    );
  }

  Widget _row(String label, String value) => InfoRow(label: label, value: value);
}
