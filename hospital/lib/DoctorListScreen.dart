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
      backgroundColor: Colors.blue[50],
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: canGoBack
            ? IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(
                  Icons.chevron_left_sharp,
                  size: 30,
                  color: Colors.white,
                ),
              )
            : null,
        title: const Text('Find Doctors'),
        centerTitle: true,
        backgroundColor: Colors.blue[400],
        titleTextStyle: const TextStyle(color: Colors.white, fontSize: 24),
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
              padding: const EdgeInsets.only(bottom: 20),
              children: [
                const SizedBox(height: 15),
                // Search Bar
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8.0),
                  child: TextFormField(
                    controller: searchController,
                    style: const TextStyle(color: Colors.black),
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: Colors.white,
                      hintText: 'Search by name, speciality or hospital',
                      hintStyle: TextStyle(color: Colors.grey[600]),
                      prefixIcon: const Icon(Icons.search, color: Colors.blue),
                      suffixIcon: searchController.text.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Clear search',
                              icon: const Icon(Icons.close),
                              onPressed: searchController.clear,
                            ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(15),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // Filter Section
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 8.0),
                  child: Row(
                    children: [
                      _buildFilterChip(
                        'Speciality',
                        specialties,
                        selectedSpecialty,
                        (value) => setState(() => selectedSpecialty = value),
                      ),
                      const SizedBox(width: 8),
                      _buildFilterChip(
                        'Sort',
                        _sortOptions,
                        sortBy,
                        (value) => setState(() => sortBy = value),
                      ),
                      if (selectedSpecialty != 'All' ||
                          searchController.text.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        ActionChip(
                          avatar: const Icon(Icons.filter_alt_off, size: 18),
                          label: const Text('Clear filters'),
                          onPressed: () {
                            searchController.clear();
                            setState(() => selectedSpecialty = 'All');
                          },
                        ),
                      ],
                    ],
                  ),
                ),

                const SizedBox(height: 12),

                // Results count
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12.0),
                  child: Text(
                    doctors.length == 1
                        ? 'Found 1 doctor'
                        : 'Found ${doctors.length} doctors',
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey[700],
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                const SizedBox(height: 8),

                if (doctors.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(40.0),
                    child: Column(
                      children: [
                        Icon(Icons.search_off, size: 60, color: Colors.grey[400]),
                        const SizedBox(height: 16),
                        Text(
                          'No doctors found',
                          style: TextStyle(fontSize: 18, color: Colors.grey[700]),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          all.isEmpty
                              ? 'No doctors have been added yet'
                              : 'Try adjusting your search or filters',
                          style: TextStyle(fontSize: 14, color: Colors.grey[500]),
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

  Widget _buildFilterChip(
    String label,
    List<String> options,
    String selectedValue,
    ValueChanged<String> onSelected,
  ) {
    return PopupMenuButton<String>(
      onSelected: onSelected,
      itemBuilder: (context) {
        return options.map((choice) {
          return PopupMenuItem<String>(
            value: choice,
            child: Row(
              children: [
                if (choice == selectedValue)
                  const Icon(Icons.check, color: Colors.blue, size: 20),
                if (choice == selectedValue) const SizedBox(width: 8),
                Text(choice),
              ],
            ),
          );
        }).toList();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.grey[400]!),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
            ),
            const SizedBox(width: 5),
            Text(
              selectedValue,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: Colors.blue[700],
              ),
            ),
            const SizedBox(width: 4),
            const Icon(Icons.arrow_drop_down, size: 18),
          ],
        ),
      ),
    );
  }

  Widget _buildDoctorCard(Doctor doctor) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 6),
      child: Card(
        elevation: 4,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        child: InkWell(
          borderRadius: BorderRadius.circular(15),
          onTap: () => _openDoctor(doctor),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                Row(
                  children: [
                    InitialsAvatar(initials: doctor.initials, radius: 36),
                    const SizedBox(width: 15),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            doctor.displayName,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            doctor.specialization,
                            style: TextStyle(fontSize: 14, color: Colors.grey[600]),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Icon(Icons.work, color: Colors.blue[600], size: 18),
                              const SizedBox(width: 4),
                              Text(
                                '${doctor.experience} yrs',
                                style: const TextStyle(fontSize: 14),
                              ),
                              const SizedBox(width: 12),
                              Icon(Icons.local_hospital,
                                  color: Colors.red[400], size: 18),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  doctor.hospital,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 13),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                const Divider(height: 1),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Available',
                            style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            doctor.availability.isEmpty
                                ? 'Ask at booking'
                                : doctor.availability,
                            style: TextStyle(
                              fontSize: 13,
                              color: Colors.green[700],
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          'Fee',
                          style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          doctor.feeLabel,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: Colors.blue,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(width: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.blue[400],
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Text(
                        'Book',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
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
        backgroundColor: Colors.blue[400],
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('Doctor Profile', style: TextStyle(color: Colors.white)),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            // Header
            Container(
              width: double.infinity,
              color: Colors.blue[50],
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  InitialsAvatar(initials: doctor.initials, radius: 50),
                  const SizedBox(height: 16),
                  Text(
                    doctor.displayName,
                    style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    doctor.specialization,
                    style: TextStyle(fontSize: 16, color: Colors.grey[700]),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      _buildInfoBadge(
                        Icons.work,
                        '${doctor.experience} yrs',
                        Colors.blue,
                      ),
                      _buildInfoBadge(
                        Icons.currency_rupee,
                        doctor.fee > 0 ? '${doctor.fee.round()}' : 'Fee not set',
                        Colors.green,
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Details
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildDetailSection(
                    'Qualifications',
                    doctor.qualification.isEmpty ? '—' : doctor.qualification,
                    Icons.school,
                  ),
                  const SizedBox(height: 20),
                  _buildDetailSection(
                    'Hospital',
                    doctor.hospital.isEmpty ? '—' : doctor.hospital,
                    Icons.location_on,
                  ),
                  const SizedBox(height: 20),
                  _buildDetailSection(
                    'Email',
                    doctor.email.isEmpty ? '—' : doctor.email,
                    Icons.email,
                  ),
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.green[50],
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.green[300]!),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.schedule, color: Colors.green),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            doctor.availability.isEmpty
                                ? 'Availability not set — the doctor confirms your slot'
                                : 'Available ${doctor.availability}',
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.green[800],
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 30),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.blue[400],
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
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
                      child: const Text(
                        'Book Appointment',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoBadge(IconData icon, String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(width: 6),
          Text(
            text,
            style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 14),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailSection(String title, String content, IconData icon) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, color: Colors.blue[600], size: 20),
            const SizedBox(width: 8),
            Text(
              title,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(content, style: TextStyle(fontSize: 14, color: Colors.grey[700])),
      ],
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
          icon: Icon(Icons.check_circle, color: Colors.green[700], size: 48),
          title: const Text('Appointment requested'),
          content: Text(
            'Your request with ${widget.doctor.displayName} on '
            '${formatDate(date)} at $time has been sent. You can follow its '
            'status in My Appointments.',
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
      child: Text(
        text,
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.bold,
          color: Colors.grey[800],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final doctor = widget.doctor;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.blue[400],
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('Book Appointment', style: TextStyle(color: Colors.white)),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Doctor summary
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.blue[50],
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.blue[200]!),
              ),
              child: Row(
                children: [
                  InitialsAvatar(initials: doctor.initials, radius: 28),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          doctor.displayName,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          '${doctor.specialization} · ${doctor.hospital}',
                          style: TextStyle(fontSize: 13, color: Colors.grey[600]),
                        ),
                        if (doctor.availability.isNotEmpty)
                          Text(
                            'Available ${doctor.availability}',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.green[700],
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            _label('Reason for Visit'),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: _reasons.map((reason) {
                final selected = selectedReason == reason;
                return ChoiceChip(
                  label: Text(reason),
                  selected: selected,
                  onSelected: (on) =>
                      setState(() => selectedReason = on ? reason : null),
                  selectedColor: Colors.blue[400],
                  backgroundColor: Colors.grey[200],
                  showCheckmark: false,
                  labelStyle: TextStyle(
                    color: selected ? Colors.white : Colors.black,
                    fontWeight: FontWeight.w500,
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 24),

            _label('Select Date'),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.blue,
                side: BorderSide(color: Colors.blue[300]!),
              ),
              icon: const Icon(Icons.calendar_today),
              label: Text(
                selectedDate == null ? 'Select a date' : formatDate(selectedDate),
              ),
              onPressed: _pickDate,
            ),
            const SizedBox(height: 20),

            _label('Select Time'),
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
                    selectedColor: Colors.blue[400],
                    showCheckmark: false,
                    labelStyle: TextStyle(
                      color: selectedTime == slot ? Colors.white : null,
                      fontSize: 12,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 20),

            _label('Additional Notes (Optional)'),
            TextFormField(
              controller: notesController,
              maxLines: 3,
              maxLength: 150,
              decoration: InputDecoration(
                hintText: 'Any specific concerns or medical history...',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                filled: true,
                fillColor: Colors.grey[50],
              ),
            ),
            const SizedBox(height: 16),

            // Fee
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.orange[50],
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.orange[200]!),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Consultation Fee',
                          style: TextStyle(fontSize: 14, color: Colors.grey[600]),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          doctor.feeLabel,
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Colors.orange[800],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Expanded(
                    child: Text(
                      'Payment is not handled in the app.',
                      textAlign: TextAlign.end,
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green[600],
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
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
                    : const Text(
                        'Request Appointment',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  side: BorderSide(color: Colors.grey[400]!),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel', style: TextStyle(fontSize: 16)),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'The doctor confirms the request. Until then it shows as Pending, '
              'and you can cancel it from My Appointments.',
              style: TextStyle(fontSize: 12, color: Colors.grey[600]),
            ),
          ],
        ),
      ),
    );
  }
}
