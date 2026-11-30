import 'package:flutter/material.dart';
import 'package:hospital/DoctorListScreen.dart';
import 'package:hospital/Login_screen.dart';
import 'package:hospital/models/appointment.dart';
import 'package:hospital/models/doctor.dart';
import 'package:hospital/services/healthnova_api.dart';
import 'package:hospital/services/session.dart';
import 'package:hospital/widgets/common.dart';

/// Tab indexes in bottom_screen, so Home can switch tabs.
const int doctorsTab = 1;
const int appointmentsTab = 2;
const int reportsTab = 3;
const int profileTab = 4;

class _HomeData {
  const _HomeData(this.doctors, this.appointments);

  final List<Doctor> doctors;
  final List<Appointment> appointments;
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.onOpenTab});

  final void Function(int index) onOpenTab;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final searchController = TextEditingController();
  late Future<_HomeData> _data;

  @override
  void initState() {
    super.initState();
    _data = _fetch();
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  Future<_HomeData> _fetch() async {
    // Both requests run at once; Future.wait rethrows the first failure
    final doctors = HealthNovaApi.doctors();
    final appointments = HealthNovaApi.myAppointments();
    await Future.wait<Object>([doctors, appointments]);
    return _HomeData(await doctors, await appointments);
  }

  Future<void> _refresh() async {
    if (!mounted) return;
    final next = _fetch();
    setState(() {
      _data = next;
    });
    try {
      await next;
    } catch (_) {
      // Shown by the FutureBuilder
    }
  }

  void _openDoctors(String search) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => DoctorListScreen(initialSearch: search.trim()),
      ),
    );
  }

  Future<void> _openDoctor(Doctor doctor) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => DoctorProfileScreen(doctor: doctor)),
    );
    // A booking may have been made
    if (mounted) _refresh();
  }

  String get _initials {
    final source = Session.displayName.trim();
    if (source.isEmpty) return '?';
    final parts = source.split(RegExp(r'\s+'));
    if (parts.length > 1) return (parts[0][0] + parts[1][0]).toUpperCase();
    return source[0].toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('HealthNova'),
        titleSpacing: 0,
        actions: [
          IconButton(
            tooltip: 'My appointments',
            onPressed: () => widget.onOpenTab(appointmentsTab),
            icon: const Icon(Icons.event_note_outlined),
          ),
          const SizedBox(width: 4),
        ],
      ),
      drawer: _buildDrawer(context),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: FutureBuilder<_HomeData>(
          future: _data,
          builder: (context, snapshot) {
            final data = snapshot.data;
            return ListView(
              padding: const EdgeInsets.only(top: 20, bottom: 32),
              children: [
                _buildGreetingHeader(),
                const SizedBox(height: 20),
                _buildSearchBar(),
                const SizedBox(height: 16),
                _buildBannerCarousel(),
                const SizedBox(height: 24),
                if (snapshot.connectionState != ConnectionState.done)
                  const Padding(
                    padding: EdgeInsets.only(top: 40),
                    child: LoadingView(),
                  )
                else if (snapshot.hasError)
                  ErrorView(message: errorText(snapshot.error!), onRetry: _refresh)
                else ...[
                  _buildUpcomingSection(data!.appointments),
                  const SizedBox(height: 24),
                  _buildCategoriesSection(data.doctors),
                  const SizedBox(height: 24),
                  _buildAllDoctorsSection(data.doctors),
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  // ==================== DRAWER ====================
  Widget _buildDrawer(BuildContext context) {
    return Drawer(
      shape: const RoundedRectangleBorder(),
      child: SafeArea(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            _buildDrawerHeader(),
            const SizedBox(height: 8),
            _buildDrawerMenuItem(
              icon: Icons.home_outlined,
              title: 'Home',
              onTap: () => Navigator.pop(context),
            ),
            _buildDrawerMenuItem(
              icon: Icons.group_outlined,
              title: 'Find a doctor',
              onTap: () => _switchTab(doctorsTab),
            ),
            FutureBuilder<_HomeData>(
              future: _data,
              builder: (context, snapshot) {
                final upcoming = snapshot.data?.appointments
                        .where((appointment) => appointment.isUpcoming)
                        .length ??
                    0;
                return _buildDrawerMenuItem(
                  icon: Icons.calendar_month_outlined,
                  title: 'My appointments',
                  badge: upcoming > 0 ? '$upcoming upcoming' : null,
                  onTap: () => _switchTab(appointmentsTab),
                );
              },
            ),
            _buildDrawerMenuItem(
              icon: Icons.monitor_heart_outlined,
              title: 'Health reports',
              onTap: () => _switchTab(reportsTab),
            ),
            _buildDrawerMenuItem(
              icon: Icons.person_outline,
              title: 'My profile',
              onTap: () => _switchTab(profileTab),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Divider(indent: 16, endIndent: 16),
            ),
            _buildDrawerMenuItem(
              icon: Icons.logout,
              title: 'Log out',
              onTap: _showLogoutDialog,
            ),
            const SizedBox(height: 24),
            _buildDrawerFooter(),
          ],
        ),
      ),
    );
  }

  void _switchTab(int index) {
    Navigator.pop(context);
    widget.onOpenTab(index);
  }

  Widget _buildDrawerHeader() {
    return Container(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.hairline)),
      ),
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 20),
      child: Row(
        children: [
          InitialsAvatar(initials: _initials, radius: 24),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(Session.displayName, style: AppText.cardTitle),
                const SizedBox(height: 4),
                Text(Session.email, style: AppText.meta),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDrawerMenuItem({
    required IconData icon,
    required String title,
    String? badge,
    required VoidCallback onTap,
  }) {
    return ListTile(
      minTileHeight: 48,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      horizontalTitleGap: 12,
      leading: Icon(icon, color: AppColors.inkSecondary, size: 20),
      title: Text(title, style: AppText.body.copyWith(fontSize: 15)),
      trailing: badge != null ? Text(badge, style: AppText.meta) : null,
      onTap: onTap,
    );
  }

  Widget _buildDrawerFooter() {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: 16),
      child: Text('HealthNova  v1.0.0', style: AppText.meta),
    );
  }

  Future<void> _showLogoutDialog() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Log out?'),
        content: const Text('You will need your email and password to sign in again.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.negative),
            child: const Text('Log out'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    await Session.clear();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  // ==================== HEADER ====================
  // Today's date and whose file this is, instead of a greeting.
  Widget _buildGreetingHeader() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(formatDate(DateTime.now()), style: AppText.meta),
                const SizedBox(height: 4),
                Text(Session.displayName, style: AppText.pageTitle),
              ],
            ),
          ),
          InitialsAvatar(initials: _initials, radius: 20),
        ],
      ),
    );
  }

  // ==================== SEARCH BAR ====================
  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: TextField(
        controller: searchController,
        textInputAction: TextInputAction.search,
        onSubmitted: _openDoctors,
        decoration: InputDecoration(
          hintText: 'Search doctors, specialities, hospitals',
          prefixIcon: const Icon(Icons.search, size: 20),
          suffixIcon: IconButton(
            tooltip: 'Search',
            icon: const Icon(Icons.arrow_forward, size: 20),
            onPressed: () => _openDoctors(searchController.text),
          ),
          contentPadding: const EdgeInsets.symmetric(vertical: 12),
        ),
      ),
    );
  }

  // ==================== QUICK ACTIONS ====================
  // The two things a patient comes here to do, as two quiet rows.
  Widget _buildBannerCarousel() {
    final banners = [
      (
        title: 'Book a specialist',
        text: 'Request a time with a HealthNova doctor',
        icon: Icons.medical_services_outlined,
        tab: doctorsTab,
      ),
      (
        title: 'Check your health risk',
        text: 'Six checks, from diabetes to stroke',
        icon: Icons.monitor_heart_outlined,
        tab: reportsTab,
      ),
    ];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: AppCard(
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            for (var i = 0; i < banners.length; i++) ...[
              if (i > 0) const Divider(indent: 52),
              InkWell(
                onTap: () => widget.onOpenTab(banners[i].tab),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Row(
                    children: [
                      Icon(banners[i].icon, size: 20, color: AppColors.inkSecondary),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(banners[i].title, style: AppText.cardTitle),
                            const SizedBox(height: 2),
                            Text(banners[i].text, style: AppText.secondary),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right, size: 20, color: AppColors.inkMuted),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ==================== UPCOMING APPOINTMENT ====================
  Widget _buildUpcomingSection(List<Appointment> appointments) {
    final upcoming = appointments
        .where((appointment) => appointment.isUpcoming)
        .toList()
      ..sort((a, b) => a.date!.compareTo(b.date!));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: 'Next appointment',
          actionLabel: 'See all',
          onAction: () => widget.onOpenTab(appointmentsTab),
        ),
        const SizedBox(height: 4),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: upcoming.isEmpty
              ? AppCard(
                  child: Row(
                    children: [
                      const Icon(Icons.event_available_outlined, size: 20),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('No upcoming appointments', style: AppText.cardTitle),
                            SizedBox(height: 2),
                            Text('Pick a doctor to request a time', style: AppText.secondary),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: () => widget.onOpenTab(doctorsTab),
                        child: const Text('Book'),
                      ),
                    ],
                  ),
                )
              : _NextAppointmentCard(
                  appointment: upcoming.first,
                  onTap: () => widget.onOpenTab(appointmentsTab),
                ),
        ),
      ],
    );
  }

  // ==================== SPECIALITIES ====================
  Widget _buildCategoriesSection(List<Doctor> doctors) {
    final categories = doctors
        .map((doctor) => doctor.specialization)
        .where((specialization) => specialization.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
    if (categories.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: 'Specialities',
          actionLabel: 'See all',
          onAction: () => widget.onOpenTab(doctorsTab),
        ),
        const SizedBox(height: 4),
        SizedBox(
          height: 72,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: categories.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final count = doctors
                  .where((doctor) => doctor.specialization == categories[index])
                  .length;
              return _buildCategoryCard(
                title: categories[index],
                subtitle: count == 1 ? '1 doctor' : '$count doctors',
                onTap: () => _openDoctors(categories[index]),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildCategoryCard({
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return SizedBox(
      width: 148,
      child: AppCard(
        onTap: onTap,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.body.copyWith(fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 4),
            Text(subtitle, style: AppText.meta),
          ],
        ),
      ),
    );
  }

  // ==================== DOCTORS ====================
  Widget _buildAllDoctorsSection(List<Doctor> doctors) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: 'Doctors',
          actionLabel: 'See all',
          onAction: () => widget.onOpenTab(doctorsTab),
        ),
        const SizedBox(height: 4),
        if (doctors.isEmpty)
          const EmptyView(
            icon: Icons.person_search_outlined,
            message: 'No doctors have been added yet',
          )
        else
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              children: [
                for (final doctor in doctors.take(3))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _buildDoctorCard(doctor),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildDoctorCard(Doctor doctor) {
    return AppCard(
      onTap: () => _openDoctor(doctor),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InitialsAvatar(initials: doctor.initials, radius: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(doctor.displayName, style: AppText.cardTitle),
                const SizedBox(height: 2),
                Text(doctor.specialization, style: AppText.secondary),
                const SizedBox(height: 8),
                Text(
                  '${doctor.experience} yrs  ·  ${doctor.hospital}',
                  overflow: TextOverflow.ellipsis,
                  style: AppText.meta,
                ),
                const SizedBox(height: 4),
                Text(
                  doctor.availability.isEmpty ? doctor.feeLabel : doctor.availability,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.meta,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton(
            onPressed: () => _openDoctor(doctor),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 36),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
            ),
            child: const Text('Book'),
          ),
        ],
      ),
    );
  }
}

/// The next visit, set like an entry on the clinic's ward board: the day on
/// an ink-blue tab, the time in tabular figures, then who and where.
class _NextAppointmentCard extends StatelessWidget {
  const _NextAppointmentCard({required this.appointment, required this.onTap});

  final Appointment appointment;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final doctor = appointment.doctor;
    final date = appointment.date;
    const onAccent = TextStyle(
      fontSize: 13,
      height: 1.3,
      color: Color(0xCCFFFFFF),
    );

    return AppCard(
      onTap: onTap,
      padding: EdgeInsets.zero,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: 76,
              color: AppColors.accent,
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(weekdayShort(date), style: onAccent),
                  const SizedBox(height: 2),
                  Text(
                    date == null ? '—' : '${date.day}',
                    style: const TextStyle(
                      fontSize: 28,
                      height: 1.1,
                      fontWeight: FontWeight.w500,
                      color: Colors.white,
                      fontFeatures: tabularFigures,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(monthShort(date), style: onAccent),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            appointment.time,
                            style: AppText.figure.copyWith(fontSize: 20, height: 1.2),
                          ),
                        ),
                        StatusChip(
                          label: appointment.status,
                          color: statusColor(appointment.status),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(doctor?.displayName ?? 'Doctor', style: AppText.cardTitle),
                    const SizedBox(height: 2),
                    Text(
                      [
                        doctor?.specialization ?? '',
                        doctor?.hospital ?? '',
                      ].where((part) => part.isNotEmpty).join('  ·  '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.secondary,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
