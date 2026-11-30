import 'package:flutter/material.dart';
import 'package:hospital/models/doctor.dart';
import 'package:hospital/services/healthnova_api.dart';
import 'package:hospital/widgets/common.dart';

/// Every doctor registered in HealthNova, with search, a speciality filter
/// and sorting. Opens a doctor's profile, where the patient can book.
class DoctorListScreen extends StatefulWidget {
  const DoctorListScreen({super.key, this.initialSearch = ''});

  /// Search text carried over from the Home screen's search box or a
  /// category card.
  final String initialSearch;

  @override
  State<DoctorListScreen> createState() => _DoctorListScreenState();
}

class _DoctorListScreenState extends State<DoctorListScreen> {
  static const _sortOptions = [
    'Experience',
    'Fee (Low to High)',
    'Name',
  ];

  final searchController = TextEditingController();
  late Future<List<Doctor>> _doctors;
  String selectedSpecialty = 'All';
  String sortBy = 'Experience';

  @override
  void initState() {
    super.initState();
    searchController.text = widget.initialSearch;
    searchController.addListener(() => setState(() {}));
    _doctors = HealthNovaApi.doctors();
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (!mounted) return;
    final next = HealthNovaApi.doctors();
    setState(() {
      _doctors = next;
    });
    try {
      await next;
    } catch (_) {
      // Shown by the FutureBuilder
    }
  }

  List<Doctor> _filter(List<Doctor> all) {
    final query = searchController.text.trim().toLowerCase();
    final result = all.where((doctor) {
      final matchesSearch = query.isEmpty ||
          doctor.name.toLowerCase().contains(query) ||
          doctor.specialization.toLowerCase().contains(query) ||
          doctor.hospital.toLowerCase().contains(query);
      final matchesSpecialty =
          selectedSpecialty == 'All' || doctor.specialization == selectedSpecialty;
      return matchesSearch && matchesSpecialty;
    }).toList();

    switch (sortBy) {
      case 'Fee (Low to High)':
        result.sort((a, b) => a.fee.compareTo(b.fee));
        break;
      case 'Name':
        result.sort((a, b) => a.displayName.compareTo(b.displayName));
        break;
      default:
        result.sort((a, b) => b.experience.compareTo(a.experience));
    }
    return result;
  }

  Future<void> _openDoctor(Doctor doctor) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => DoctorProfileScreen(doctor: doctor)),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Opened from Home there is a page to go back to; as a tab there is not.
    final canGoBack = Navigator.canPop(context);

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: canGoBack
            ? IconButton(
                tooltip: 'Back',
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.arrow_back),
              )
            : null,
        title: const Text('Find a doctor'),
      ),
      body: FutureBuilder<List<Doctor>>(
        future: _doctors,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const LoadingView();
          }
          if (snapshot.hasError) {
            return ErrorView(message: errorText(snapshot.error!), onRetry: _load);
          }
          final all = snapshot.data!;
          final doctors = _filter(all);
          final specialties = [
            'All',
            ...(all
                .map((doctor) => doctor.specialization)
                .where((specialization) => specialization.isNotEmpty)
                .toSet()
                .toList()
              ..sort()),
          ];

          return RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              padding: const EdgeInsets.only(top: 16, bottom: 32),
              children: [
                // Search Bar
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: TextFormField(
                    controller: searchController,
                    decoration: InputDecoration(
                      hintText: 'Name, speciality or hospital',
                      prefixIcon: const Icon(Icons.search, size: 20),
                      contentPadding: const EdgeInsets.symmetric(vertical: 12),
                      suffixIcon: searchController.text.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Clear search',
                              icon: const Icon(Icons.close, size: 20),
                              onPressed: searchController.clear,
                            ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // Filter Section
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      FilterMenu(
                        label: 'Speciality',
                        options: specialties,
                        selected: selectedSpecialty,
                        onSelected: (value) => setState(() => selectedSpecialty = value),
                      ),
                      const SizedBox(width: 8),
                      FilterMenu(
                        label: 'Sort',
                        options: _sortOptions,
                        selected: sortBy,
                        onSelected: (value) => setState(() => sortBy = value),
                      ),
                      if (selectedSpecialty != 'All' ||
                          searchController.text.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        TextButton(
                          onPressed: () {
                            searchController.clear();
                            setState(() => selectedSpecialty = 'All');
                          },
                          child: const Text('Clear filters'),
                        ),
                      ],
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // Results count
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text(
                    doctors.length == 1 ? '1 doctor' : '${doctors.length} doctors',
                    style: AppText.meta,
                  ),
                ),
                const SizedBox(height: 8),

                if (doctors.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
                    child: Column(
                      children: [
                        const Icon(Icons.search_off, size: 32, color: AppColors.inkMuted),
                        const SizedBox(height: 12),
                        const Text('No doctors found', style: AppText.cardTitle),
                        const SizedBox(height: 4),
                        Text(
                          all.isEmpty
                              ? 'No doctors have been added yet'
                              : 'Try another name or clear the filters',
                          textAlign: TextAlign.center,
                          style: AppText.secondary,
                        ),
                      ],
                    ),
                  )
                else
                  for (final doctor in doctors) _buildDoctorCard(doctor),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildDoctorCard(Doctor doctor) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: AppCard(
        onTap: () => _openDoctor(doctor),
        child: Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                InitialsAvatar(initials: doctor.initials, radius: 24),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(doctor.displayName, style: AppText.cardTitle),
                      const SizedBox(height: 2),
                      Text(doctor.specialization, style: AppText.secondary),
                      const SizedBox(height: 4),
                      Text(
                        '${doctor.experience} yrs  ·  ${doctor.hospital}',
                        overflow: TextOverflow.ellipsis,
                        style: AppText.meta,
                      ),
                    ],
                  ),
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
                      const Text('Available', style: AppText.meta),
                      const SizedBox(height: 2),
                      Text(
                        doctor.availability.isEmpty
                            ? 'Ask at booking'
                            : doctor.availability,
                        style: AppText.body.copyWith(fontFeatures: tabularFigures),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    const Text('Fee', style: AppText.meta),
                    const SizedBox(height: 2),
                    Text(doctor.feeLabel, style: AppText.figure.copyWith(fontSize: 14)),
                  ],
                ),
                const SizedBox(width: 16),
                Container(
                  height: 36,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: const Text(
                    'Book',
                    style: TextStyle(
                      color: AppColors.accent,
                      fontWeight: FontWeight.w500,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// A doctor's full profile, with the button to book.
class DoctorProfileScreen extends StatelessWidget {
  const DoctorProfileScreen({super.key, required this.doctor});

  final Doctor doctor;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('Doctor profile'),
        titleSpacing: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header
            Row(
              children: [
                InitialsAvatar(initials: doctor.initials, radius: 32),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(doctor.displayName, style: AppText.pageTitle),
                      const SizedBox(height: 4),
                      Text(
                        doctor.specialization,
                        style: AppText.body.copyWith(color: AppColors.inkSecondary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(child: _buildInfoBadge('Experience', '${doctor.experience} yrs')),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildInfoBadge(
                    'Consultation fee',
                    doctor.fee > 0 ? '₹${doctor.fee.round()}' : 'Fee not set',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Details
            AppCard(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Column(
                children: [
                  _buildDetailSection(
                    'Qualifications',
                    doctor.qualification.isEmpty ? '—' : doctor.qualification,
                    Icons.school_outlined,
                  ),
                  const Divider(),
                  _buildDetailSection(
                    'Hospital',
                    doctor.hospital.isEmpty ? '—' : doctor.hospital,
                    Icons.location_on_outlined,
                  ),
                  const Divider(),
                  _buildDetailSection(
                    'Email',
                    doctor.email.isEmpty ? '—' : doctor.email,
                    Icons.mail_outline,
                  ),
                  const Divider(),
                  _buildDetailSection(
                    'Hours',
                    doctor.availability.isEmpty
                        ? 'Not set, the doctor confirms your slot'
                        : doctor.availability,
                    Icons.schedule,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: () async {
                final booked = await Navigator.push<bool>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => BookAppointmentScreen(doctor: doctor),
                  ),
                );
                if (booked == true && context.mounted) {
                  Navigator.pop(context);
                }
              },
              child: const Text('Book Appointment'),
            ),
          ],
        ),
      ),
    );
  }

  /// A fact set large, like a figure on a chart.
  Widget _buildInfoBadge(String label, String value) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: AppText.meta),
          const SizedBox(height: 4),
          Text(value, style: AppText.figure.copyWith(fontSize: 20)),
        ],
      ),
    );
  }

  Widget _buildDetailSection(String title, String content, IconData icon) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppColors.inkMuted, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppText.meta),
                const SizedBox(height: 2),
                Text(content, style: AppText.body.copyWith(fontFeatures: tabularFigures)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The booking form. The request is sent to the backend and starts as
/// Pending until the doctor or an administrator approves it.
class BookAppointmentScreen extends StatefulWidget {
  const BookAppointmentScreen({super.key, required this.doctor});

  final Doctor doctor;

  @override
  State<BookAppointmentScreen> createState() => _BookAppointmentScreenState();
}

class _BookAppointmentScreenState extends State<BookAppointmentScreen> {
  /// Half-hour slots across a normal clinic day, offered when a doctor's hours
  /// could not be read. The doctor confirms the slot by approving the request.
  static const List<String> _defaultSlots = [
    '09:00 AM', '09:30 AM', '10:00 AM', '10:30 AM', '11:00 AM', '11:30 AM',
    '12:00 PM', '12:30 PM', '02:00 PM', '02:30 PM', '03:00 PM', '03:30 PM',
    '04:00 PM', '04:30 PM', '05:00 PM', '05:30 PM',
  ];

  static const List<String> _reasons = [
    'First Consultation',
    'Follow-up',
    'Checkup',
    'Test Results',
    'Other',
  ];

  final notesController = TextEditingController();
  DateTime? selectedDate;
  String? selectedTime;
  String? selectedReason;
  bool _booking = false;

  List<String> get _slots => widget.doctor.schedule?.slots ?? _defaultSlots;

  @override
  void dispose() {
    notesController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final schedule = widget.doctor.schedule;

    // The calendar must open on a day it lets the patient pick
    var nextOpenDay = DateTime(now.year, now.month, now.day + 1);
    while (schedule != null && !schedule.worksOn(nextOpenDay)) {
      nextOpenDay = DateTime(nextOpenDay.year, nextOpenDay.month, nextOpenDay.day + 1);
    }

    final picked = await showDatePicker(
      context: context,
      initialDate: selectedDate ?? nextOpenDay,
      firstDate: today,
      lastDate: today.add(const Duration(days: 90)),
      selectableDayPredicate: schedule?.worksOn,
      helpText: 'Choose appointment date',
    );
    if (!mounted) return;
    if (picked != null) {
      setState(() {
        selectedDate = picked;
        // A time chosen earlier may already be over on the new date
        final time = selectedTime;
        if (time != null && _slotPassed(time)) selectedTime = null;
      });
    }
  }

  /// Slots already over today cannot be booked.
  bool _slotPassed(String slot) {
    final date = selectedDate;
    if (date == null) return false;
    final now = DateTime.now();
    if (date.year != now.year || date.month != now.month || date.day != now.day) {
      return false;
    }
    final match = RegExp(r'^(\d{1,2}):(\d{2}) (AM|PM)$').firstMatch(slot);
    if (match == null) return false;
    var hour = int.parse(match.group(1)!) % 12;
    if (match.group(3) == 'PM') hour += 12;
    final minute = int.parse(match.group(2)!);
    return hour * 60 + minute <= now.hour * 60 + now.minute;
  }

  String get _reasonText {
    final notes = notesController.text.trim();
    final reason = selectedReason;
    if (reason == null) return notes;
    if (notes.isEmpty) return reason;
    return '$reason: $notes';
  }

  Future<void> _confirm() async {
    final date = selectedDate;
    final time = selectedTime;
    if (date == null || time == null) {
      showMessage(context, 'Please choose a date and a time.', error: true);
      return;
    }

    setState(() => _booking = true);
    try {
      await HealthNovaApi.bookAppointment(
        doctorId: widget.doctor.id,
        date: date,
        time: time,
        reason: _reasonText,
      );
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          icon: const Icon(Icons.check_circle_outline, color: AppColors.positive, size: 32),
          title: const Text('Appointment requested'),
          content: Text(
            'Your request with ${widget.doctor.displayName} on '
            '${formatDate(date)} at $time has been sent. You can follow its '
            'status in My appointments.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('OK'),
            ),
          ],
        ),
      );
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;
      showMessage(context, errorText(error), error: true);
      setState(() => _booking = false);
    }
  }

  Widget _label(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(text, style: AppText.body.copyWith(fontWeight: FontWeight.w500)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final doctor = widget.doctor;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('Book appointment'),
        titleSpacing: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Doctor summary
            AppCard(
              child: Row(
                children: [
                  InitialsAvatar(initials: doctor.initials, radius: 24),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(doctor.displayName, style: AppText.cardTitle),
                        const SizedBox(height: 2),
                        Text(
                          '${doctor.specialization}  ·  ${doctor.hospital}',
                          style: AppText.secondary,
                        ),
                        if (doctor.availability.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text('Available ${doctor.availability}', style: AppText.meta),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            _label('Reason for visit'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _reasons.map((reason) {
                final selected = selectedReason == reason;
                return ChoiceChip(
                  label: Text(reason),
                  selected: selected,
                  onSelected: (on) =>
                      setState(() => selectedReason = on ? reason : null),
                  showCheckmark: false,
                  side: BorderSide(
                    color: selected ? AppColors.accent : AppColors.border,
                  ),
                  labelStyle: TextStyle(
                    fontSize: 13,
                    color: selected ? Colors.white : AppColors.ink,
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 24),

            _label('Date'),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  alignment: Alignment.centerLeft,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                ),
                icon: const Icon(
                  Icons.calendar_today_outlined,
                  size: 18,
                  color: AppColors.inkMuted,
                ),
                label: Text(
                  selectedDate == null ? 'Select a date' : formatDate(selectedDate),
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w400,
                    fontFeatures: tabularFigures,
                    color: selectedDate == null ? AppColors.inkMuted : AppColors.ink,
                  ),
                ),
                onPressed: _pickDate,
              ),
            ),
            const SizedBox(height: 24),

            _label('Time'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final slot in _slots)
                  ChoiceChip(
                    label: Text(slot),
                    selected: selectedTime == slot,
                    onSelected: _slotPassed(slot)
                        ? null
                        : (on) => setState(() => selectedTime = on ? slot : null),
                    showCheckmark: false,
                    side: BorderSide(
                      color: selectedTime == slot ? AppColors.accent : AppColors.border,
                    ),
                    labelStyle: TextStyle(
                      fontSize: 13,
                      fontFeatures: tabularFigures,
                      color: selectedTime == slot
                          ? Colors.white
                          : _slotPassed(slot)
                              ? AppColors.inkMuted
                              : AppColors.ink,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 24),

            _label('Notes (optional)'),
            TextFormField(
              controller: notesController,
              maxLines: 3,
              maxLength: 150,
              decoration: const InputDecoration(
                hintText: 'Symptoms, medicines or history the doctor should know',
              ),
            ),
            const SizedBox(height: 16),

            // Fee
            AppCard(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Consultation fee', style: AppText.meta),
                        const SizedBox(height: 4),
                        Text(doctor.feeLabel, style: AppText.figure.copyWith(fontSize: 20)),
                      ],
                    ),
                  ),
                  const Expanded(
                    child: Text(
                      'Payment is not handled in the app',
                      textAlign: TextAlign.end,
                      style: AppText.meta,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _booking ? null : _confirm,
                child: _booking
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Request Appointment'),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'The doctor confirms the request. Until then it shows as Pending, '
              'and you can cancel it from My appointments.',
              style: AppText.meta,
            ),
          ],
        ),
      ),
    );
  }
}
